import SwiftUI

/// The dashboard: where the person stands today. The newest scan with the wait
/// until the next one, today's routine and how far along the journey is. Everything on
/// it comes from what is on this phone: the scans, the plan and what was ticked off.
struct HomeView: View {
    let profile: UserProfile

    @Environment(Store.self) private var store
    @Environment(MainModel.self) private var main
    @Environment(RoutineStore.self) private var routine
    @State private var appeared = false
    /// The scan whose page is open.
    @State private var opened: Scan?
    /// The day the routine shows, as picked in the header.
    @State private var day = Calendar.current.startOfDay(for: .now)

    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    /// What there is to tick off, day by day.
    private var plan: RoutinePlan { RoutinePlan(profile: profile) }

    private var schedule: ScanSchedule? {
        main.latest.map { ScanSchedule(cadence: profile.cadence ?? .monthly, lastScan: $0.date) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .reveal(appeared, delay: 0)

                if !profile.activeTreatments.isEmpty {
                    WeekDatePicker(day: $day, log: routine.log, plan: plan)
                        .padding(.top, 16)
                        .reveal(appeared, delay: 0.04)
                }

                hero
                    .padding(.top, 16)
                    .reveal(appeared, delay: 0.12)

                if !profile.activeTreatments.isEmpty {
                    TreatmentHeatmapCard(
                        log: routine.log,
                        plan: plan,
                        start: routine.log.firstDay() ?? .now,
                        selected: day
                    ) { picked in
                        day = picked
                    }
                    .padding(.top, 12)
                    .reveal(appeared, delay: 0.16)
                }

                todaySection
                    .padding(.top, 26)
                    .reveal(appeared, delay: 0.22)

                if let baseline = main.baseline {
                    journeySection(Journey(start: baseline.date, span: profile.trackingSpan))
                        .padding(.top, 26)
                        .reveal(appeared, delay: 0.28)
                }

                focusZonesSection
                    .padding(.top, 26)
                    .reveal(appeared, delay: 0.34)

                if !store.isPlus {
                    plusCard
                        .padding(.top, 26)
                        .reveal(appeared, delay: 0.4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .tabPage()
        .onAppear {
            appeared = true
            // Coming back to the tab shows today, also when it was left open overnight.
            day = Calendar.current.startOfDay(for: .now)
        }
        .fullScreenCover(item: $opened) { scan in
            ScanDetailView(scan: scan, profile: profile)
                .environment(main)
        }
    }

    // MARK: - Header

    /// The app's mark and name, and the routine's streak on the right.
    private var header: some View {
        let plan = plan
        return HStack(alignment: .center, spacing: 10) {
            HStack(spacing: 10) {
                LogoMark(color: Theme.gold)
                    .frame(width: 32, height: 32)
                Text("Recrown")
                    .font(.serif(.title))
                    .foregroundStyle(Theme.ink)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if store.isPlus {
                PlusBadge()
            }

            Spacer(minLength: 0)

            if !plan.isEmpty {
                let streak = routine.log.streak(plan: plan)
                Button {
                    main.showsStreak = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(streak > 0 ? Theme.gold : Theme.inkTertiary)
                        Text("\(streak)")
                            .font(.system(.body, design: .rounded, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .contentTransition(.numericText())
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(Theme.ink.opacity(0.06), in: Capsule())
                }
                .buttonStyle(PressScaleStyle())
                .animation(.snappy(duration: 0.22), value: streak)
                .accessibilityLabel(streak == 1 ? "1-day streak" : "\(streak)-day streak")
                .accessibilityHint("Shows your streak")
            }
        }
    }

    // MARK: - Hero

    @ViewBuilder
    private var hero: some View {
        if let latest = main.latest {
            let isDrawn = PortraitStudio.shared.picture(latest.cover, of: latest) != nil
            // Small on purpose: the dashboard is for where things stand, and the scan's
            // own page has the photos at full size.
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    Button {
                        opened = latest
                    } label: {
                        ScanPictureView(scan: latest, angle: latest.cover, store: main.store, maxPixel: 560, cornerRadius: 18)
                            .frame(width: 117, height: 156)
                    }
                    .buttonStyle(PressScaleStyle())
                    .accessibilityHint("Opens this scan")

                    VStack(alignment: .leading, spacing: 0) {
                        Button {
                            opened = latest
                        } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                HStack(alignment: .firstTextBaseline) {
                                    Eyebrow(main.scans.count == 1 ? "Your baseline" : "Latest scan")
                                    Spacer(minLength: 4)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Theme.inkTertiary)
                                        .accessibilityHidden(true)
                                }
                                Text(latest.date.formatted(date: .abbreviated, time: .omitted))
                                    .font(.serif(.title3))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .padding(.top, 6)
                                Text("\(main.title(of: latest)) · \(isDrawn ? "drawn by AI" : "\(latest.photos.count) photos")")
                                    .font(.footnote)
                                    .foregroundStyle(Theme.inkSecondary)
                                    .padding(.top, 2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint("Opens this scan")

                        Spacer(minLength: 10)

                        PortraitStrip(scan: latest, store: main.store, spacing: 5, cornerRadius: 7)
                    }
                    .frame(height: 156)
                }
                // One scan per rhythm: until the next is due, the wait stands where the
                // New scan button will be.
                let waits = main.mustWait(cadence: profile.cadence)
                if let schedule, !waits {
                    dueNote(schedule)
                }
                HStack(spacing: 10) {
                    if let schedule, waits {
                        nextScanPill(schedule)
                    } else {
                        Button {
                            main.startScan(isPlus: store.isPlus, cadence: profile.cadence)
                        } label: {
                            Label("New scan", systemImage: "camera.viewfinder")
                        }
                        .buttonStyle(CompactButtonStyle(isProminent: true))
                    }
                    Button {
                        main.tab = .progress
                    } label: {
                        Label("Compare", systemImage: "rectangle.split.2x1")
                    }
                    .buttonStyle(CompactButtonStyle())
                    .frame(maxWidth: waits ? 132 : .infinity)
                }
            }
            .stageCard(padding: 16)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HeadPicture(look: .turned, bleed: 80)
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 0) {
                    Eyebrow("Get started")
                    Text("Take your baseline scan")
                        .font(.serif(.title3))
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 8)
                    Text("Five guided photos set the reference every later scan is compared against.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                    Button("Start baseline scan") {
                        main.startScan(isPlus: store.isPlus, cadence: profile.cadence)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 16)
                }
            }
            .stageCard()
        }
    }

    // MARK: - Next scan

    /// A line over the buttons once the next scan is due.
    private func dueNote(_ schedule: ScanSchedule) -> some View {
        let days = schedule.daysUntilDue()
        return Label(
            days == 0
                ? "Your next scan is due today."
                : "Your next scan was due \(schedule.due.formatted(.dateTime.month(.abbreviated).day())).",
            systemImage: "camera.viewfinder"
        )
        .font(.system(.footnote, weight: .medium))
        .foregroundStyle(Theme.gold)
    }

    /// Where the New scan button is once a scan is due: how long until then. Not a
    /// button, since the scanner stays shut until the day comes.
    private func nextScanPill(_ schedule: ScanSchedule) -> some View {
        let days = schedule.daysUntilDue()
        let due = schedule.due.formatted(.dateTime.month(.abbreviated).day())
        return HStack(spacing: 10) {
            ZStack {
                ProgressRing(value: schedule.elapsed(), lineWidth: 3, color: Theme.gold, track: Theme.ink.opacity(0.16))
                Image(systemName: "hourglass")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.gold)
            }
            .frame(width: 32, height: 32)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text("Next scan · \(schedule.cadence.title)")
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                Text("\(DayDistance.phrase(days)) · \(due)")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.ink)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(Theme.ink.opacity(0.06), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Next scan \(DayDistance.phrase(days).lowercased()), \(schedule.due.formatted(date: .long, time: .omitted))")
        .accessibilityHint("The scanner opens again on that day")
    }

    // MARK: - Today

    private var todaySection: some View {
        let plan = plan
        let done = routine.log.done(on: day)
        // The list of the picked day: a wash that isn't an everyday thing is on it only on
        // the days it is due.
        let rows = plan.items(on: day, log: routine.log)
        let wash = WashPlan(profile: profile)
        let count = rows.filter(done.contains).count
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: isToday ? "Today" : day.formatted(.dateTime.weekday(.wide)), icon: "checklist", link: "Routine") {
                main.tab = .routine
            }
            if rows.isEmpty {
                Button {
                    main.tab = .routine
                } label: {
                    HStack(spacing: 14) {
                        SymbolBadge(symbol: "leaf", size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(profile.activeTreatments.isEmpty ? "No routine yet" : "Nothing to tick off daily")
                                .font(.system(.body, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            Text(profile.activeTreatments.isEmpty
                                ? "Add what you use, or see where people usually start."
                                : "Log your treatments on the days you do them.")
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.inkTertiary)
                            .accessibilityHidden(true)
                    }
                    .card(padding: 16)
                }
                .buttonStyle(PressScaleStyle())
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Text(day.formatted(.dateTime.weekday(.wide).month().day()))
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Text("\(count) of \(rows.count) done")
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(count == rows.count ? Theme.brand : Theme.inkSecondary)
                            .contentTransition(.numericText())
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 10)

                    ForEach(rows) { treatment in
                        RowDivider(inset: 16)
                        RoutineRow(
                            treatment: treatment,
                            isDone: done.contains(treatment),
                            detail: treatment == .wash ? wash.detail(on: day, log: routine.log) : nil
                        ) {
                            main.toggle(treatment, on: day, in: routine, plan: plan)
                        }
                    }
                }
                .card(padding: 0)
                .animation(.snappy(duration: 0.22), value: count)
                .sensoryFeedback(.selection, trigger: count)
            }
        }
    }

    // MARK: - Journey

    private func journeySection(_ journey: Journey) -> some View {
        let day = journey.day()
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Your journey", icon: "flag.checkered")
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Day \(day)")
                        .font(.serif(.title))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    if let goal = profile.goal {
                        Text(goal.title)
                            .font(.system(.footnote, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                            .multilineTextAlignment(.trailing)
                    }
                }
                if let progress = journey.progress(), let end = journey.end, let span = profile.trackingSpan {
                    ProgressBar(value: progress)
                        .padding(.top, 14)
                    HStack {
                        Text("Since \(journey.start.formatted(date: .abbreviated, time: .omitted))")
                        Spacer()
                        Text("\(span.title) · \(end.formatted(date: .abbreviated, time: .omitted))")
                    }
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
                    .padding(.top, 8)
                } else {
                    Text("Tracking since \(journey.start.formatted(date: .abbreviated, time: .omitted)), for as long as it takes.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                }
            }
            .card(padding: 18)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Focus zones

    private var focusZonesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Focus zones", icon: "scope", link: "Edit") {
                main.tab = .profile
            }
            HStack(spacing: 14) {
                ScalpMapView(
                    selected: profile.focusZones,
                    showsLabels: false,
                    zoneFill: Theme.surfaceAlt,
                    gapColor: Theme.surface
                )
                .frame(width: 104)

                VStack(alignment: .leading, spacing: 10) {
                    if profile.tracksWholeScalp {
                        Text("Your whole scalp")
                            .font(.system(.body, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text("Every zone is tracked evenly.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSecondary)
                    } else {
                        ForEach(ScalpZone.allCases.filter { profile.zones.contains($0) }) { zone in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(Theme.brand)
                                    .frame(width: 6, height: 6)
                                Text(zone.title)
                                    .font(.system(.subheadline, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .card(padding: 16)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Plus

    private var plusCard: some View {
        Button {
            main.showsPaywall = true
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    LogoMark(color: Theme.gold)
                        .frame(width: 28, height: 28)
                    Text("Recrown Plus")
                        .font(.serif(.title3))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.inkTertiary)
                        .accessibilityHidden(true)
                }
                Text("Scan on your rhythm and compare every scan against your baseline.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            .padding(20)
            .background {
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Theme.gold.opacity(0.08), Theme.gold.opacity(0.02)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .strokeBorder(Theme.gold.opacity(0.25), lineWidth: 1)
            }
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Shared rows

/// The person's initial on a round evergreen backing.
struct Avatar: View {
    let name: String
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.selectedFill)
            Circle()
                .strokeBorder(Theme.brand.opacity(0.25), lineWidth: 1)
            if let initial = name.first {
                Text(String(initial).uppercased())
                    .font(.system(size: size * 0.42, weight: .semibold, design: .serif))
                    .foregroundStyle(Theme.brand)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(Theme.brand)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A treatment with a circle to tick it off.
struct RoutineRow: View {
    let treatment: Treatment
    let isDone: Bool
    /// Stands in for the treatment's own second line, for one that changes by the day.
    var detail: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                SymbolBadge(symbol: treatment.symbol)
                VStack(alignment: .leading, spacing: 1) {
                    Text(treatment.shortTitle)
                        .font(.system(.body, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .strikethrough(isDone, color: Theme.inkTertiary)
                    if let subtitle = detail ?? treatment.subtitle {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CheckCircle(isOn: isDone)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isDone ? "Done" : "Not done")
        .accessibilityAddTraits(.isButton)
    }
}

#if DEBUG
#Preview {
    HomeView(profile: .sample)
        .environment(Store(mock: .ready))
        .environment(MainModel())
        .environment(RoutineStore(defaults: nil))
}
#endif
