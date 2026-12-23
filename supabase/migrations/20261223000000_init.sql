-- Recrown cloud schema.
-- Run once in the Supabase SQL editor, or with `supabase db push`.
--
-- The app has no sign-up page. Once someone has agreed to it, their copy of the app signs in
-- anonymously (Authentication > Sign In / Providers > "Allow anonymous sign-ins" has to be on) and
-- every row belongs to that anonymous user, locked to it with row level security.
--
-- The phone stays the working copy: the app only writes here, and deletes what the person deletes.
-- The pictures themselves are not in Supabase. They are in the private Cloudflare R2 bucket behind
-- the Worker in cloudflare/photo-worker, under "<user id>/<scan id>/<file>". That Worker asks
-- photo_gate, below, who a request comes from and whether they may send or remove something now.
--
-- Every key starts with the person. A phone that lost its sign-in comes back as a new person once
-- its owner has agreed again, with the same scans under the same ids: those are then theirs, next
-- to what the earlier sign-in left behind.
--
-- Answers are kept as the app's own raw values ("from25to34", "minoxidil"), as text: a new answer in
-- a later version of the app then needs no change here. Their titles are in the app
-- (Recrown/Models/UserProfile.swift).

-- updated_at ----------------------------------------------------------------------------------

create function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

revoke execute on function public.touch_updated_at() from public, anon, authenticated;

-- Devices: one row per copy of the app --------------------------------------------------------

create table public.devices (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  -- What the app remembers besides the profile.
  onboarded boolean not null default false,
  seen_rating boolean not null default false,
  -- Agreed that the first scan's photos go to OpenAI, to draw the AI portraits.
  portraits_agreed boolean not null default false,
  -- When they agreed to their photos and details being kept here. Nothing is sent before that.
  storage_agreed_at timestamptz,
  -- "iPhone17,2"
  model text check (char_length(model) <= 40),
  os_version text check (char_length(os_version) <= 20),
  app_version text check (char_length(app_version) <= 20),
  app_build text check (char_length(app_build) <= 20),
  -- The scan times and routine days below are read in this time zone.
  time_zone text check (char_length(time_zone) <= 64),
  -- True for a build run from Xcode: test data.
  debug_build boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger devices_touch_updated_at before update on public.devices
  for each row execute function public.touch_updated_at();

-- Profiles: the onboarding answers and the plan -----------------------------------------------

create table public.profiles (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  name text not null default '' check (char_length(name) <= 80),
  gender text check (char_length(gender) <= 40),
  age text check (char_length(age) <= 40),
  concerns text[] not null default '{}' check (cardinality(concerns) <= 20 and char_length(array_to_string(concerns, ',')) <= 600),
  zones text[] not null default '{}' check (cardinality(zones) <= 20 and char_length(array_to_string(zones, ',')) <= 600),
  -- True when they couldn't say where: the whole scalp is tracked.
  zones_unsure boolean not null default false,
  duration text check (char_length(duration) <= 40),
  family_history text check (char_length(family_history) <= 40),
  -- The routine: which treatments they use. What was done each day is in routine_days.
  treatments text[] not null default '{}' check (cardinality(treatments) <= 20 and char_length(array_to_string(treatments, ',')) <= 600),
  goal text check (char_length(goal) <= 40),
  -- Empty means monthly, as in the app.
  cadence text check (char_length(cadence) <= 40),
  reminders_enabled boolean not null default false,
  hair_type text check (char_length(hair_type) <= 40),
  hair_length text check (char_length(hair_length) <= 40),
  shedding text check (char_length(shedding) <= 40),
  scalp_feel text[] not null default '{}' check (cardinality(scalp_feel) <= 20 and char_length(array_to_string(scalp_feel, ',')) <= 600),
  wash_rhythm text check (char_length(wash_rhythm) <= 40),
  styling text[] not null default '{}' check (cardinality(styling) <= 20 and char_length(array_to_string(styling, ',')) <= 600),
  stress text check (char_length(stress) <= 40),
  check_habit text check (char_length(check_habit) <= 40),
  mindshare text check (char_length(mindshare) <= 40),
  tracking_span text check (char_length(tracking_span) <= 40),
  -- When the onboarding was begun on the phone.
  started_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger profiles_touch_updated_at before update on public.profiles
  for each row execute function public.touch_updated_at();

-- Scans: one row per sitting ------------------------------------------------------------------

create table public.scans (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- Made on the phone, where the scan is saved first.
  id uuid not null,
  -- The baseline is the earliest one. "Baseline" and "Scan 3" are places in this order, not stored.
  taken_at timestamptz not null,
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index scans_user_taken_at_idx on public.scans (user_id, taken_at);

-- Scan photos: the views of a scan ------------------------------------------------------------

create table public.scan_photos (
  user_id uuid not null default auth.uid(),
  scan_id uuid not null,
  angle text not null check (angle in ('front', 'left', 'right', 'top', 'back')),
  -- What the app measured on the phone, 0 to 1. Empty when the photo couldn't be measured.
  highlights double precision,
  clipped double precision,
  sharpness double precision,
  width integer check (width > 0),
  height integer check (height > 0),
  bytes integer not null check (bytes > 0),
  -- Where the JPEG is in the R2 bucket.
  path text generated always as (user_id::text || '/' || scan_id::text || '/' || angle || '.jpg') stored,
  created_at timestamptz not null default now(),
  primary key (user_id, scan_id, angle),
  -- A photo hangs on a scan of the same person, and goes with it.
  foreign key (user_id, scan_id) references public.scans (user_id, id) on delete cascade
);

-- Portraits: the pictures AI drew of the first scan --------------------------------------------

create table public.portraits (
  user_id uuid not null default auth.uid(),
  scan_id uuid not null,
  -- "clear" is the front, "fuller" the illustration with fuller hair, the rest the other views.
  look text not null check (look in ('clear', 'fuller', 'clearLeft', 'clearRight', 'clearTop', 'clearBack')),
  bytes integer not null check (bytes > 0),
  -- Where the WebP is in the R2 bucket.
  path text generated always as (user_id::text || '/' || scan_id::text || '/ai-portrait-' || look || '.webp') stored,
  created_at timestamptz not null default now(),
  primary key (user_id, scan_id, look),
  foreign key (user_id, scan_id) references public.scans (user_id, id) on delete cascade
);

-- Routine: what was ticked off on each day ----------------------------------------------------

create table public.routine_days (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- The day on the person's own calendar, not a moment in time.
  day date not null,
  treatments text[] not null default '{}' check (cardinality(treatments) between 1 and 20 and char_length(array_to_string(treatments, ',')) <= 600),
  updated_at timestamptz not null default now(),
  primary key (user_id, day)
);

create trigger routine_days_touch_updated_at before update on public.routine_days
  for each row execute function public.touch_updated_at();

-- A ceiling on rows per person ----------------------------------------------------------------
-- Anyone with the app can write their own rows, so one copy can't be allowed to fill the database.
-- The other tables can't grow on their own: one row per person, or a fixed few per scan.

create function public.keep_within_limit()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  have integer;
begin
  -- A row that is saved again is not counted twice.
  if tg_table_name = 'scans' then
    select count(*) into have from public.scans where user_id = new.user_id and id <> new.id;
  else
    select count(*) into have from public.routine_days where user_id = new.user_id and day <> new.day;
  end if;
  if have >= tg_argv[0]::integer then
    raise exception 'One person can keep at most % rows in %', tg_argv[0], tg_table_name
      using errcode = 'check_violation';
  end if;
  return new;
end;
$$;

revoke execute on function public.keep_within_limit() from public, anon, authenticated;

-- Twenty years of scans every two weeks.
create trigger scans_keep_within_limit before insert on public.scans
  for each row execute function public.keep_within_limit(520);

-- Twenty years of days.
create trigger routine_days_keep_within_limit before insert on public.routine_days
  for each row execute function public.keep_within_limit(7305);

-- How much the pictures Worker lets through ---------------------------------------------------
-- Anyone with the app can send pictures, so there is a ceiling on what one person sends and
-- removes in a day, and on what everyone sends together. It is counted here rather than in the
-- bucket, where a count can be written only about once a second.
--
-- Anyone with a sign-in can also call photo_gate themselves, without sending a picture. So the
-- ceiling for everyone is not one that a few sign-ins can use up: each person's first pictures
-- of a day don't draw on it, and what they draw on is only what a person sends beyond those.

create table public.photo_days (
  user_id uuid not null references auth.users (id) on delete cascade,
  -- By the clock of the database, which runs on UTC.
  day date not null,
  saved integer not null default 0,
  removed integer not null default 0,
  primary key (user_id, day)
);

create table public.photo_totals (
  day date primary key,
  -- Every picture let through that day.
  saved integer not null default 0,
  -- Those among them that were beyond their sender's first ones.
  shared integer not null default 0
);

-- The Worker calls this with the person's own sign-in token, before it touches the bucket.
-- `doing` is 'put' for saving one picture and 'delete' for removing a scan's pictures or all of
-- them. It answers with who it is and whether to go ahead, and counts it if so. Nothing comes back
-- for someone who has been deleted, whose token still runs for up to an hour.
create function public.photo_gate(doing text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  -- A first scan is 11 pictures and a later one 5. A phone that comes back as a new person sends
  -- everything again: 300 a day is 60 scans.
  most_saved constant integer := 300;
  most_removed constant integer := 200;
  -- This many a day are a person's own, whatever everyone else sent: a first scan and a few more.
  always_saved constant integer := 30;
  -- What people send beyond those, everyone together. Twenty-three sign-ins can use this up, and
  -- then only what is sent in bulk waits for the next day.
  most_shared constant integer := 6000;
  -- Every picture, everyone together: at the 6 MB a picture may be, 120 GB in a day at the very
  -- worst. Using it up takes 667 sign-ins. Raise these as the app grows: what doesn't fit today
  -- is sent on a later day.
  most_saved_by_everyone constant integer := 20000;
  me uuid := auth.uid();
  today date := (now() at time zone 'utc')::date;
  so_far integer;
  beyond integer;
  counted integer;
begin
  if me is null or not exists (select 1 from auth.users where id = me) then
    return null;
  end if;

  if doing = 'put' then
    -- From here one person's calls go one at a time.
    insert into public.photo_days (user_id, day) values (me, today)
      on conflict (user_id, day) do nothing;
    select saved into so_far from public.photo_days where user_id = me and day = today for update;
    if so_far < most_saved then
      beyond := case when so_far < always_saved then 0 else 1 end;
      insert into public.photo_totals as everyone (day, saved, shared) values (today, 1, beyond)
        on conflict (day) do update set saved = everyone.saved + 1, shared = everyone.shared + beyond
          where everyone.saved < most_saved_by_everyone and (beyond = 0 or everyone.shared < most_shared)
        returning everyone.saved into counted;
      -- Counted for the person only when it was let through: trying again costs them nothing.
      if counted is not null then
        update public.photo_days set saved = saved + 1 where user_id = me and day = today;
      end if;
    end if;
  elsif doing = 'delete' then
    insert into public.photo_days as mine (user_id, day, removed) values (me, today, 1)
      on conflict (user_id, day) do update set removed = mine.removed + 1 where mine.removed < most_removed
      returning mine.removed into counted;
  else
    raise exception 'photo_gate takes put or delete, not %', doing using errcode = 'invalid_parameter_value';
  end if;

  -- Earlier days say nothing any more.
  delete from public.photo_days where user_id = me and day < today;
  return jsonb_build_object('person', me, 'allowed', counted is not null);
end;
$$;

revoke execute on function public.photo_gate(text) from public, anon;
grant execute on function public.photo_gate(text) to authenticated;

-- Delete everything ("Delete all my data" in the app) ------------------------------------------

create function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in';
  end if;
  -- Cascades to every table above, the day's counts included, and to what the sign-in service
  -- keeps of the person's sessions. The app removes the pictures from R2 first.
  delete from auth.users where id = me;
  -- The sign-in service's log names the person and the address they signed in from, and
  -- nothing removes it with them. Where that log can't be reached, the person still goes.
  begin
    delete from auth.audit_log_entries where payload ->> 'actor_id' = me::text;
  exception when insufficient_privilege or undefined_table or undefined_column then
    null;
  end;
end;
$$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- Row level security -------------------------------------------------------------------------

alter table public.devices enable row level security;
alter table public.profiles enable row level security;
alter table public.scans enable row level security;
alter table public.scan_photos enable row level security;
alter table public.portraits enable row level security;
alter table public.routine_days enable row level security;
-- No policy for these two: only photo_gate reaches them.
alter table public.photo_days enable row level security;
alter table public.photo_totals enable row level security;

create policy devices_select_own on public.devices
  for select to authenticated using (user_id = (select auth.uid()));
create policy devices_insert_own on public.devices
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy devices_update_own on public.devices
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy profiles_select_own on public.profiles
  for select to authenticated using (user_id = (select auth.uid()));
create policy profiles_insert_own on public.profiles
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy scans_select_own on public.scans
  for select to authenticated using (user_id = (select auth.uid()));
create policy scans_insert_own on public.scans
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy scans_update_own on public.scans
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy scans_delete_own on public.scans
  for delete to authenticated using (user_id = (select auth.uid()));

create policy scan_photos_select_own on public.scan_photos
  for select to authenticated using (user_id = (select auth.uid()));
create policy scan_photos_insert_own on public.scan_photos
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy scan_photos_update_own on public.scan_photos
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy scan_photos_delete_own on public.scan_photos
  for delete to authenticated using (user_id = (select auth.uid()));

create policy portraits_select_own on public.portraits
  for select to authenticated using (user_id = (select auth.uid()));
create policy portraits_insert_own on public.portraits
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy portraits_update_own on public.portraits
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy portraits_delete_own on public.portraits
  for delete to authenticated using (user_id = (select auth.uid()));

create policy routine_days_select_own on public.routine_days
  for select to authenticated using (user_id = (select auth.uid()));
create policy routine_days_insert_own on public.routine_days
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy routine_days_update_own on public.routine_days
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy routine_days_delete_own on public.routine_days
  for delete to authenticated using (user_id = (select auth.uid()));

-- Who may do what ----------------------------------------------------------------------------
-- This project hands every new table to the API roles in full. Take all of that back, and give
-- the signed-in app only what it uses. A copy that hasn't signed in gets nothing.

revoke all on table
  public.devices, public.profiles, public.scans, public.scan_photos, public.portraits, public.routine_days,
  public.photo_days, public.photo_totals
  from anon, authenticated;

grant usage on schema public to authenticated;
grant select, insert, update on public.devices to authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select, insert, update, delete on public.scans to authenticated;
grant select, insert, update, delete on public.scan_photos to authenticated;
grant select, insert, update, delete on public.portraits to authenticated;
grant select, insert, update, delete on public.routine_days to authenticated;

-- What each table is, for whoever opens it in the dashboard -----------------------------------

comment on table public.devices is 'One row per copy of the app: what it has agreed to, and which phone and app version wrote it.';
comment on table public.profiles is 'The onboarding answers and the plan of one person.';
comment on table public.scans is 'One row per scan. Its pictures are in the R2 bucket, described in scan_photos and portraits.';
comment on table public.scan_photos is 'The five views of a scan: what the app measured, and where the JPEG is in the R2 bucket.';
comment on table public.portraits is 'The pictures AI drew of a first scan, and where each WebP is in the R2 bucket.';
comment on table public.routine_days is 'The routine log: which treatments were ticked off on which day.';
comment on table public.photo_days is 'How many pictures a person sent and removed today. Written by photo_gate only.';
comment on table public.photo_totals is 'How many pictures everyone sent on a day. Written by photo_gate only.';

-- The API reads the tables and functions it serves from a list it keeps. Have it read that again.
notify pgrst, 'reload schema';
