# Keyword ke halaman website dan screenshot

Dibuat 22 Desember 2026. Keyword berasal dari `keywords-us.csv` (28 buah).

Keyword yang artinya sama digabung di satu halaman. Google menganggap banyak halaman yang isinya mirip sebagai spam, jadi satu halaman kuat lebih baik daripada tiga halaman tipis.

| Keyword | Guide | Free tool |
|---|---|---|
| hair loss tracker, hair loss, hair tracker | `/guides/hair-loss-tracker` | `/tools/hair-calendar` |
| hair growth tracker, hair growth, hair regrowth | `/guides/hair-growth-tracker` | `/tools/hair-growth-calculator` |
| progress photos, hair progress, before and after photo, hair photo tracker | `/guides/hair-progress-photos` | `/tools/before-and-after-hair-photos` |
| hairline, receding hairline | `/guides/receding-hairline` | `/tools/before-and-after-hair-photos` |
| thinning hair, balding, bald, scalp | `/guides/thinning-hair-crown` | `/tools/before-and-after-hair-photos` |
| minoxidil, finasteride | `/guides/minoxidil-results-timeline` | `/tools/minoxidil-timeline-calculator` |
| hair transplant | `/guides/hair-transplant-timeline` | `/tools/hair-transplant-timeline-calculator` |
| hair routine, hair journal | `/guides/hair-routine-journal` | `/tools/hair-routine-planner` |
| hair scan, hair scanner, 3d hair scan, hair ai, hair analysis | `/guides/hair-scanner` | `/tools/hair-photo-check` |
| alopecia, hair health | `/guides/alopecia-when-to-see-a-doctor` | `/tools/hair-calendar` |

## Screenshot App Store baru

File ada di `AppStore/screenshots/en-US-v2/` (1320 × 2868) dan `en-US-v2-medium/` (1206 × 2622). Dibuat ulang dengan `node compose.mjs` dari folder `AppStore/screenshots`.

| No | Judul | Keyword |
|---|---|---|
| 1 | Track hair loss, photo by photo | hair loss tracker, hair loss |
| 2 | Hair growth photos, then and now | hair growth, before and after |
| 3 | A guided hair scan, every angle | hair scan, hair scanner |
| 4 | Minoxidil routine and hair calendar | minoxidil, hair routine, hair calendar |
| 5 | Hairline and crown progress photos | hairline, progress photos |
| 6 | Your hair journal, on a schedule | hair journal |
| 7 | No account. No ads. No invites. | jawaban untuk keluhan di review pesaing |

## Sumber fakta medis

Label obat minoxidil 5% (DailyMed), American Academy of Dermatology, MedlinePlus, Cleveland Clinic dan Medical News Today. Angkanya dicek ke halaman aslinya pada 22 Desember 2026. Daftar tautannya ada di `web/components/learn/parts.tsx`, tanggal pengecekan di `web/lib/learn.ts`.

Belum pernah ditinjau dokter. Halamannya mengatakan itu dengan jujur.
