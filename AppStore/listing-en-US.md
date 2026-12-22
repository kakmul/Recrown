# Listing App Store: Recrown (US)

Teks di dalam kotak tinggal disalin ke App Store Connect. Bahasa listing: English (U.S.).
Disusun 22 Desember 2026 dari fitur yang ada di kode versi 1.0.

## Nama (maks. 30 karakter)

```text name
Recrown: Hair Loss Tracker
```

## Subtitle (maks. 30 karakter)

```text subtitle
Hairline Photos & 3D Scanner
```

Cadangan untuk dites nanti:

```text subtitle-alt
Scalp Scan & Progress Photos
```

## Keywords (maks. 100 byte)

```text keywords
balding,minoxidil,finasteride,receding,thinning,regrowth,scalp,growth,crown,bald,routine,progress
```

Kata yang sudah ada di nama dan subtitle (hair, loss, tracker, hairline, photos, 3d, scanner) sengaja tidak diulang.
`norwood` dan `density` tidak dipakai: app tidak memakai skala Norwood dan tidak mengukur kepadatan rambut.

## Promotional text (maks. 170 karakter)

```text promo
Five guided photos, a 3D model of your head and a slider between then and now. Set your baseline today and compare every new scan against it.
```

## Description (maks. 4000 karakter)

```text description
Is your hair changing, or does it just look that way today? The mirror can't tell you. A dated record can.

Recrown guides you through five photos of your head, builds a 3D model from them, and lines up every new scan with your first one, so you can look back and see for yourself.

SCAN
Take five guided photos: front, both sides, top and back. Recrown checks the light and focus of each one and tells you when a photo is worth retaking.

SEE IT IN 3D
Get a 3D model of your head that you can turn and zoom.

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

ABOUT THE 3D MODEL
The model is built from portraits that AI draws from your photos, so details can differ from how you really look. Use it to look around, and use your own photos to compare.

YOUR DATA
There's no account to create. Your scans, plan and routine log are stored on your iPhone, and you can delete them at any time. To build your 3D model, your photos are sent to OpenAI, and the portraits drawn from them are sent to Tripo.

RECROWN PLUS
Recrown is free to download and your first scan is included. A Recrown Plus subscription is needed to go on from there: the routine log, new scans and comparisons. Choose yearly or monthly. The yearly plan starts with a 7-day free trial for new subscribers.

Payment is charged to your Apple Account when you confirm the purchase, or when the free trial ends. Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period. You can manage or cancel yours in your App Store account settings.

PLEASE NOTE
Recrown keeps a photo record. It doesn't measure hair density, and it doesn't diagnose or treat any condition. Talk to a doctor about hair loss and before you start, change or stop a treatment.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://recrown-five.vercel.app/privacy
```

## Screenshot (1320 × 2868, PNG tanpa transparansi)

Gambar jadi ada di `AppStore/screenshots/en-US/`, urut sesuai nomor. Salinan 1206 × 2622 untuk layar sedang, ukuran yang diwajibkan App Store Connect, ada di `AppStore/screenshots/en-US-medium/`.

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
- Foto di dalamnya adalah render dari kepala 3D contoh milik app (`Head.usdz`), bukan foto orang. Gambar 1, 2 dan 5 diberi tulisan "Example".
- Di gambar 2 dan 5, scan terbaru sengaja dibuat lebih tipis. Menampilkan rambut yang tumbuh kembali akan menjanjikan hasil yang tidak diberikan app.
- Sebelum dipakai, pastikan kamu punya hak memakai wajah di `Head.usdz`.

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

**App Privacy:** isi "Photos or Videos", tujuan "App Functionality", karena foto dikirim ke OpenAI dan Tripo. Kode tidak berisi analytics atau iklan, dan jawaban onboarding tidak dikirim ke mana pun. Status "linked to user" bergantung pada kebijakan penyimpanan OpenAI dan Tripo, jadi cek dulu sebelum menjawab.

**Age rating:** jawab apa adanya. App menyebut obat dan perawatan rambut, jadi bagian informasi medis atau perawatan jangan diisi "None".

## Catatan untuk App Review

```text review-notes
Recrown is a photo tracker for people who want to follow changes in their hair. There is no login.

HOW TO TEST
1. Open the app, tap through the welcome and name screens, and start the scan.
2. The scan needs five photos: front, left side, right side, top and back. You can take them with the camera or tap "Library" to choose existing photos.
3. Answer the onboarding questions. The 3D model builds in the background and usually takes about two minutes. Please keep the app open while it builds.
4. After the scan summary, the app shows the Recrown Plus offer. The tabs (Home, Progress, Routine, Profile) open once a subscription is active, so please subscribe with a sandbox account.
5. The next scan opens when it is due (2 weeks, 1 month or 3 months after the last one, as chosen in Profile). This is intended.

THIRD-PARTY AI
The five photos are sent to OpenAI, which draws four portraits from them. The portraits are sent to Tripo, which builds the 3D model. The app says this before the first photo is taken.

HEALTH
The app does not measure hair density and does not diagnose or treat any condition. The routine is a log of what the user ticks off. It gives no treatment advice.

SUBSCRIPTIONS
Recrown Plus is offered yearly (7-day free trial) and monthly. "Restore purchases" is on the offer screen and in Profile.
```

## Yang harus beres sebelum submit

1. **Teks paywall dan onboarding sudah cocok dengan app** (22 Desember 2026): tidak ada lagi janji kepadatan rambut, tren per zona, atau scan tanpa batas. Gambar "Month 1" dan "Month 6" di paywall masih memperlihatkan rambut lebih lebat, dengan tulisan "Illustration only, not a real result."
2. **Belum ada persetujuan untuk mengirim foto ke AI pihak ketiga.** Pedoman Apple 5.1.2(i) meminta izin yang jelas. Sekarang app hanya menampilkan teks sebelum foto pertama, lalu foto terkirim otomatis setelah scan. Setelah tombol persetujuan ada, perbarui bagian "THIRD-PARTY AI" di atas.
3. **Privacy policy sudah terbit** di https://recrown-five.vercel.app/privacy dan terbuka dari dalam app (`AppLinks.privacy`). URL-nya belum diisi di App Store Connect.
4. **Halaman support sudah terbit** di https://recrown-five.vercel.app/support. URL-nya belum diisi di App Store Connect.
5. **API key OpenAI dan Tripo ikut di dalam app rilis**, jadi siapa pun yang mengunduh app bisa mengambilnya.
6. **Produk subscription belum dibuat di App Store Connect.** App-nya sendiri sudah ada sejak 22 Desember 2026 (Apple ID `6850541370`, bundle ID `com.recrown.app`, SKU `recrown-ios`). Yang sudah terisi: nama, subtitle, kategori, promo text, deskripsi, keywords dan screenshot. Yang belum: support URL, privacy policy URL, copyright, catatan review, kontak review, age rating, App Privacy, harga dan build. Baris privacy policy belum ikut di deskripsi yang diunggah. URL-nya sekarang ada, jadi tinggal ditambahkan.
7. **Hak atas wajah di `Head.usdz` belum dipastikan.** Kepala itu tampil di app dan di screenshot.
8. **Merek dagang "Recrown" belum dicek.**
