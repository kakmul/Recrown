# Listing App Store: Recrown (US)

Teks di dalam kotak tinggal disalin ke App Store Connect. Bahasa listing: English (U.S.).
Disusun 22 Desember 2026 dari fitur yang ada di kode versi 1.0, lalu disesuaikan untuk app tanpa 3D (branch `without-3d`).
Nama, subtitle, keywords, promo text dan deskripsi yang dipakai ada di `listing-en-US-v2.md`.

## Nama (maks. 30 karakter)

```text name
Recrown: Hair Loss Tracker
```

## Subtitle (maks. 30 karakter)

```text subtitle
Hairline Photos & Hair Scanner
```

Cadangan untuk dites nanti:

```text subtitle-alt
Scalp Scan & Progress Photos
```

## Keywords (maks. 100 byte)

```text keywords
balding,minoxidil,finasteride,receding,thinning,regrowth,scalp,growth,crown,bald,routine,progress
```

Kata yang sudah ada di nama dan subtitle (hair, loss, tracker, hairline, photos, scanner) sengaja tidak diulang.
`norwood` dan `density` tidak dipakai: app tidak memakai skala Norwood dan tidak mengukur kepadatan rambut.

## Promotional text (maks. 170 karakter)

```text promo
Five guided photos of your head and a slider between then and now. Set your baseline today and compare every new scan against it.
```

## Description (maks. 4000 karakter)

```text description
Is your hair changing, or does it just look that way today? The mirror can't tell you. A dated record can.

Recrown guides you through five photos of your head, dates them, and lines up every new scan with your first one, so you can look back and see for yourself.

SCAN
Take five guided photos: front, both sides, top and back. Recrown checks the light and focus of each one and tells you when a photo is worth retaking.

COMPARE THEN AND NOW
Pick any two scans, choose a view, and drag the divider from one photo to the other. Your photos are shown the way you took them.

KEEP UP YOUR ROUTINE
Tick off what you use each day, from minoxidil and finasteride to supplements, medicated shampoo and microneedling. A color-coded calendar shows your full days, your missed days and your streak.

STAY ON SCHEDULE
Hair changes slowly, so Recrown spaces your scans out: every 2 weeks, every month or every 3 months. Turn on reminders to hear from us the day your next scan is due.

MADE FOR YOU IF
• Your hairline or temples seem to be moving back
• Your crown is thinning or your part is getting wider
• You're starting a treatment and want a clear "before"
• You want dated photos to show your dermatologist

YOUR DATA
There's no account to create. Your scans, name, answers and routine log are stored on your iPhone. Once you take a scan, a copy is kept in Recrown's own cloud storage. The photos of your first scan are also sent to OpenAI, which draws your AI portraits. Later scans are never sent to OpenAI. With Plus, you can delete a later scan on its own, or all your data at once, inside the app: from your iPhone and from the cloud storage. Deleting the app doesn't remove the cloud copy.

RECROWN PLUS
Recrown is free to download and your first scan is included. A Recrown Plus subscription is needed to go on from there: the routine log, new scans and comparisons. Choose yearly or monthly. The yearly plan starts with a 7-day free trial for new subscribers.

Payment is charged to your Apple Account when you confirm the purchase, or when the free trial ends. Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period. You can manage or cancel yours in your App Store account settings.

PLEASE NOTE
Recrown keeps a photo record. It doesn't measure hair density, and it doesn't diagnose or treat any condition. Talk to a doctor about hair loss and before you start, change or stop a treatment.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://recrown-five.vercel.app/privacy
```

## Screenshot (1320 × 2868, PNG tanpa transparansi)

**Yang dipakai adalah set kedua, `en-US-v2/` dan `en-US-v2-medium/`** (1206 × 2622, ukuran yang diwajibkan App Store Connect). Judulnya ada di `research/halaman-website.md`, dan gambarnya dibuat dengan `screenshots/compose.mjs`.

Tabel di bawah adalah set pertama, `en-US/`. Isinya masih dari versi 3D dan tidak untuk diunggah lagi: `compose.mjs` hanya memakainya sebagai bahan.

| File | Judul | Teks kecil |
|---|---|---|
| `01-3d-model.png` | See your hair in 3D | Turn it, zoom in, look closer |
| `02-compare.png` | Then and now, one slide apart | Compare any two scans |
| `03-five-photos.png` | Five photos. Every angle. | Front, sides, top and back |
| `04-routine.png` | Your routine, day by day | See your full days and streaks |
| `05-progress.png` | Every scan, in order | From your baseline to today |
| `06-schedule.png` | Scan on your schedule | Every 2 weeks, 1 month or 3 months |
| `07-no-account.png` | No account needed | Your record is stored on your iPhone |

- Layarnya asli dari app di simulator, dengan data contoh.
- Foto di dalamnya adalah render dari kepala contoh (`Head.usdz`, sekarang hanya ada di commit `4fc7163`), bukan foto orang. Gambar 1, 2 dan 5 diberi tulisan "Example".
- Di gambar 2 dan 5, scan terbaru sengaja dibuat lebih tipis. Menampilkan rambut yang tumbuh kembali akan menjanjikan hasil yang tidak diberikan app.
- Sebelum dipakai, pastikan kamu punya hak memakai wajah itu.

## Subscription

| Field | Yearly | Monthly |
|---|---|---|
| Product ID | `com.recrown.app.plus.yearly` | `com.recrown.app.plus.monthly` |
| Display name | Recrown Plus Yearly | Recrown Plus Monthly |
| Description | Scan on your schedule and compare every scan. | Scan on your schedule and compare every scan. |
| Harga di `Recrown.storekit` | $39.99, trial 7 hari | $9.99, tanpa trial |

Nama grup: Recrown Plus. Deskripsi lama ("Unlimited 3D scans, comparisons and trends.") diganti karena scan mengikuti jadwal dan tidak ada fitur tren.

## Info app

| Field | Isi |
|---|---|
| Kategori utama | Health & Fitness |
| Kategori kedua | Lifestyle |
| Copyright | 2026 [NAMA PEMILIK AKUN DEVELOPER] |
| Support URL | https://recrown-five.vercel.app/support |
| Privacy Policy URL | https://recrown-five.vercel.app/privacy |
| Marketing URL | Boleh kosong |
| What's New | Tidak ada untuk versi pertama |
| Regulated medical device | Harus dideklarasikan untuk kategori Health & Fitness. Usulan: bukan alat medis, karena app tidak mendiagnosis atau mengobati. Keputusan akhirnya di kamu. |

**App Privacy** (berlaku sejak app menyimpan salinan di cloud, 23 Desember 2026): semua jenis di bawah ini dijawab "collected", tujuan "App Functionality", "linked to the user" (terikat ke pengenal acak milik tiap salinan app), dan tidak untuk tracking. Daftarnya sama dengan `Recrown/PrivacyInfo.xcprivacy`.

| Jenis data di App Store Connect | Isinya di Recrown |
|---|---|
| Photos or Videos | Foto setiap scan dan potret AI, disimpan di Cloudflare R2. Lima foto scan pertama juga dikirim ke OpenAI. |
| Name | Nama depan yang diketik di onboarding. |
| Health | Jawaban onboarding tentang rambut dan kesehatan: kerontokan, riwayat keluarga, perawatan dan obat, stres. |
| Other User Content | Jawaban lain, jadwal scan dan catatan rutinitas harian. |
| User ID | Pengenal acak dari sign-in anonim Supabase. |
| Product Interaction | Sudah selesai onboarding atau belum, sudah melihat halaman rating atau belum. |
| Other Diagnostic Data | Model iPhone, versi iOS, versi app, zona waktu. |

Kode tidak berisi analytics atau iklan. Jawaban ini belum diisi di App Store Connect.

**Age rating:** jawab apa adanya. App menyebut obat dan perawatan rambut, jadi bagian informasi medis atau perawatan jangan diisi "None".

## Catatan untuk App Review

```text review-notes
Recrown is a photo tracker for people who want to follow changes in their hair. There is no login.

HOW TO TEST
1. Open the app, tap through the welcome and name screens, and start the scan.
2. The scan needs five photos: front, left side, right side, top and back. You can take them with the camera or tap "Library" to choose existing photos.
3. Answer the onboarding questions.
4. After the scan summary, the app shows the Recrown Plus offer. The tabs (Home, Progress, Routine, Profile) open once a subscription is active, so please subscribe with a sandbox account.
5. The next scan opens when it is due (2 weeks, 1 month or 3 months after the last one, as chosen in Profile). This is intended.

PHOTOS AND DATA
The photos are stored on the device, and the light and focus check runs there. The app asks for permission before the first photo is taken: the text above the "Start scan" button says what is stored and where, and what is sent to OpenAI and why, links to the privacy policy, and says that tapping the button means agreeing. It covers two things:
1. A copy in our own storage. Once that scan is saved, the app keeps a copy of the user's photos, first name, onboarding answers (they include answers about hair loss, family history, treatments and stress), routine log and basic device details (model, iOS and app version, time zone) in our own cloud storage: the rows in a Supabase database, the pictures in a private Cloudflare R2 bucket. There is no login. The app signs in anonymously with a random identifier that it keeps in the keychain, and no other user or copy of the app can read or change it. We run the service and have access to it. The app only writes this copy. It does not read it back.
2. OpenAI. When the first scan is finished, its five photos are sent, through our own server, to OpenAI, which draws a clear picture of each view and an illustration of the user with fuller hair. Later scans are never sent to OpenAI.
If the user taps "Not now", or leaves the camera before the scan is saved, nothing is stored in the cloud and nothing is sent.
The illustration appears on the offer screen as "Month 6" under the words "Illustration only, not a real result." It is not a prediction.

DELETING DATA
Profile > "Delete all my data" removes everything from the device and, as long as the device still holds the anonymous identifier, from our cloud storage, including that identifier. If the identifier was lost (for example on a new iPhone without the old keychain), the app says so in Profile and the privacy policy explains how to have that copy removed by email. A single later scan can be deleted from its own page. Profile opens once a subscription is active. Without one, the privacy policy explains how to have the cloud copy removed by email.

HEALTH
The app does not measure hair density and does not diagnose or treat any condition. The routine is a log of what the user ticks off. Under it, the Routine tab has a care guide: general information on washing and on common hair loss treatments, taken from US product labels and the American Academy of Dermatology, with a link to the source on each page. What it lists is chosen by the user's onboarding answers, not by the scans. It says which treatments need a prescription, and every page tells the user to talk to a doctor or pharmacist before starting, changing or stopping a treatment.

SUBSCRIPTIONS
Recrown Plus is offered yearly (7-day free trial) and monthly. "Restore purchases" is on the offer screen and in Profile.
```

## Yang harus beres sebelum submit

1. **Teks paywall dan onboarding sudah cocok dengan app** (22 Desember 2026): tidak ada lagi janji kepadatan rambut, tren per zona, atau scan tanpa batas. Gambar "Month 1" dan "Month 6" di paywall masih memperlihatkan rambut lebih lebat, dengan tulisan "Illustration only, not a real result."
2. ~~Belum ada persetujuan untuk mengirim foto ke AI pihak ketiga.~~ Beres, dengan catatan: persetujuannya berupa tulisan di atas tombol "Start scan" yang menyebut OpenAI, bukan pertanyaan tersendiri. Apple meminta izin yang eksplisit, jadi reviewer masih bisa meminta langkah terpisah. Sejak 23 Desember 2026 tulisan yang sama juga menjadi persetujuan untuk salinan di cloud (foto, nama, jawaban tentang rambut dan kesehatan, catatan rutinitas, detail iPhone).
3. **Privacy policy sudah terbit** di https://recrown-five.vercel.app/privacy dan terbuka dari dalam app (`AppLinks.privacy`). URL-nya belum diisi di App Store Connect.
4. **Halaman support sudah terbit** di https://recrown-five.vercel.app/support. URL-nya belum diisi di App Store Connect.
5. **Server untuk potret AI harus di-deploy dulu.** Build rilis tidak membawa API key; permintaannya lewat `web/app/api/portraits`, dan versi yang tayang belum mengenal potret baru.
6. **Produk subscription belum dibuat di App Store Connect.** App-nya sendiri sudah ada sejak 22 Desember 2026 (Apple ID `6850541370`, bundle ID `com.recrown.app`, SKU `recrown-ios`). Yang sudah terisi: nama, subtitle, kategori, promo text, deskripsi, keywords dan screenshot. Yang belum: support URL, privacy policy URL, copyright, catatan review, kontak review, age rating, App Privacy, harga dan build. Baris privacy policy belum ikut di deskripsi yang diunggah. URL-nya sekarang ada, jadi tinggal ditambahkan.
7. **Hak atas wajah di gambar contoh belum dipastikan.** Kepala itu tampil di app, di website dan di screenshot.
8. **Screenshot 07 belum cocok dengan app yang menyimpan salinan di cloud.** Teksnya "Your record is stored on your iPhone" (`AppStore/screenshots/compose.mjs`) dan gambarnya diambil sebelum ada salinan cloud. Ganti teksnya, ambil ulang halaman Profile, lalu unggah ulang sebelum build dengan cloud dikirim untuk review.
9. **Hapus data tanpa Recrown Plus masih lewat email.** Halaman Profile baru terbuka setelah berlangganan, jadi orang tanpa Plus tidak punya tombol hapus di dalam app untuk salinan cloud-nya. Reviewer bisa mempersoalkan ini.
10. **Website belum di-deploy ulang.** Halaman privacy dan support di repo sudah menjelaskan salinan cloud; versi yang tayang belum.
11. **Tujuan salinan cloud belum ditulis di mana pun.** Kalimat di atas "Start scan" dan halaman privacy menyebut apa yang disimpan dan di mana, tapi belum untuk apa. Pemilik app yang menentukan tujuannya, lalu kalimatnya ditambahkan di `Recrown/Portrait/PortraitNote.swift` dan di bagian "cloud" halaman privacy.
12. **"Allow anonymous sign-ins" harus menyala di project Supabase `recrownapp`** (Authentication > Sign In / Providers). Tanpa itu app tidak bisa sign in, dan tidak ada yang tersalin.
13. **Build yang dikirim harus punya tiga nilai `CLOUD_` di `Config/Recrown.xcconfig`.** Kalau salah satunya kosong, build itu tidak menyimpan salinan sama sekali, padahal website dan listing bilang ada. Tes `testThisBuildKnowsWhereItsCloudIs` menjaga ini.
8. **Merek dagang "Recrown" belum dicek.**
