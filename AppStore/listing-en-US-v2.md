# Listing App Store v2: Recrown (US)

Disusun 22 Desember 2026 dari riset keyword dan 216 review jelek kompetitor (`AppStore/research/`).
Menggantikan nama, subtitle, keywords, promo text dan deskripsi di `listing-en-US.md`. Bagian lain di file itu tetap berlaku.

Teks ini untuk app **tanpa 3D** (branch `without-3d`). Draf yang sudah diunggah ke App Store Connect masih versi 3D (lihat commit `4fc7163`). Ganti bersamaan dengan build tanpa 3D, jangan lebih dulu.

## Nama (maks. 30 karakter)

```text name
Recrown: Hair Loss Tracker
```

## Subtitle (maks. 30 karakter)

```text subtitle
Hair Growth Photos & Hair Scan
```

Pasangan cadangan, kalau nanti mau mengejar "hair growth tracker" di judul:

```text name-alt
Recrown: Hair Growth Tracker
```

```text subtitle-alt
Hair Loss Photos & Hair Scan
```

## Keywords (maks. 100 byte)

```text keywords
hairline,scanner,balding,minoxidil,progress,routine,journal,transplant,calendar,thinning,regrowth,ai
```

`ai` dipasang lagi karena app sekarang membuat potret AI dari scan pertama.

## Promotional text (maks. 170 karakter)

```text promo
Your first scan is included: five guided photos of your hair. No account to create, no friends to invite. See it first, then decide on Plus.
```

## Description (maks. 4000 karakter)

```text description
See your first hair scan before you decide on a subscription. Your first five guided photos are included, with no account to create and no friends to invite.

Recrown is a hair loss tracker that keeps a dated photo record of your hair. Scan it, keep up your routine, and compare now with then.

WHAT'S INCLUDED AND WHAT'S IN PLUS
• Included: your first scan, with all five photos
• Recrown Plus, a paid subscription: new scans, side-by-side comparisons, the routine log and the calendar

A GUIDED HAIR SCAN
Take five photos: front, both sides, top and back. Recrown checks the light and focus of each one. If a photo is worth retaking, it tells you which one and why. Retake it or use it anyway, it's your call.

HAIR GROWTH PHOTOS, THEN AND NOW
Pick any two scans, choose a view, and drag the divider from one photo to the other. Your progress photos are shown the way you took them.

YOUR PHOTOS, NOT A SCORE
Recrown doesn't rate your hair or put a number on it. You look at your own hairline, crown and part, side by side, and judge for yourself.

YOUR AI PORTRAIT
Your first scan comes with a clear portrait of you, drawn by AI from your photos. It's a picture, not a measurement: scans are always compared by your own photos.

A ROUTINE YOU SET YOURSELF
Choose what you use, from minoxidil and finasteride to supplements, medicated shampoo and microneedling, and tick it off each day. The hair calendar shows your full days, your missed days and your streak. Change your list whenever it changes.

SCANS ON A SCHEDULE
Hair changes slowly, so scans are spaced out: every 2 weeks, every month or every 3 months. You choose. The next scan opens when it's due, so Recrown isn't made for daily checks. Reminders are optional.

MADE FOR YOU IF
• Your hairline or temples seem to be moving back
• Your crown is thinning, your part is getting wider, or balding runs in your family
• You're starting a treatment and want a clear "before"
• You've had a hair transplant and want to follow it in photos
• You want a hair journal with dated photos to show your dermatologist

WHERE YOUR PHOTOS GO
No account and no ads. Your scans, name, answers and routine log are stored on your iPhone. Once you take a scan, a copy is kept in Recrown's own cloud storage. The light and focus check runs on the iPhone itself. The photos of your first scan are also sent to OpenAI, which draws your AI portraits. Later scans are never sent to OpenAI. With Plus, you can delete a later scan on its own, or all your data at once, inside the app: from your iPhone and from the cloud storage. Deleting the app doesn't remove the cloud copy.

RECROWN PLUS
Choose yearly or monthly. The yearly plan starts with a 7-day free trial for new subscribers.

Payment is charged to your Apple Account when you confirm the purchase, or when the free trial ends. Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period. You can manage or cancel yours in your App Store account settings.

PLEASE NOTE
Recrown keeps a photo record. It doesn't measure hair density, and it doesn't diagnose or treat any condition. Talk to a doctor about hair loss and before you start, change or stop a treatment.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://recrown-five.vercel.app/privacy
```

## Dari review jelek ke listing

| Keluhan di app lain | Jawaban di listing Recrown | Keyword yang ikut |
|---|---|---|
| Hasil dikunci bayar setelah scan | Scan pertama termasuk, dan isi Plus disebut di atas | hair scan |
| Mahal, tidak jelas harus bayar | Baris "What's included and what's in Plus" | hair loss tracker |
| Harus undang 3 teman | "No friends to invite" di kalimat pertama | |
| Tidak bisa login | "No account to create" | |
| Foto ditolak tanpa penjelasan | Diberi tahu foto mana dan kenapa, boleh tetap dipakai | hair scan |
| Hasil tidak akurat | "Your photos, not a score" | hairline, progress photos |
| Isi generik, rutinitas tidak bisa diubah | Rutinitas diatur sendiri | minoxidil, hair calendar |
| Batas jumlah scan | Jadwal scan dijelaskan apa adanya | |
| Foto tidak bisa dihapus | Cara menghapus dijelaskan | hair journal |

## Yang harus cocok dulu di app

1. ~~Paywall dan onboarding menjanjikan pengukuran kepadatan rambut.~~ Teksnya sudah disesuaikan pada 22 Desember 2026. Yang tersisa adalah gambar kepala "Month 1" dan "Month 6" di paywall, yang masih memperlihatkan rambut lebih lebat.
2. **Hapus scan hanya ada di balik Plus.** Pengguna gratis hanya bisa menghapus dengan menghapus app, dan scan pertama tidak bisa dihapus sendirian. Deskripsi sudah ditulis sesuai keadaan itu.
3. **App belum menyebut soal bayar sebelum foto pertama.** Listing sekarang sudah menyebutnya.
