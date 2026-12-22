# Landing page Recrown

Next.js (App Router). Semua halaman dirender statis.

> **Isi website ini untuk app tanpa 3D (branch `without-3d`). Jangan di-deploy sebelum build tanpa 3D menggantikan build TestFlight 1.0 (1).** Build itu masih versi 3D dan mengirim foto, jadi halaman privasi baru belum benar untuknya.
>
> App tanpa 3D memakai `app/api/portraits` untuk enam gambar potret AI (`clear`, `fuller`, `clearLeft`, `clearRight`, `clearTop`, `clearBack`), jadi **build rilisnya baru bisa membuat potret setelah versi ini di-deploy**. `app/api/tripo` dan tampilan `front`, `left`, `right`, `back` di `lib/relay/prompts.ts` hanya dipakai build 3D. Hapus itu, bersama kunci Tripo di Vercel, setelah build 3D tidak dipakai lagi. Kunci OpenAI tetap diperlukan.

```bash
npm install
npm run dev
```

## Yang paling sering diubah

Semuanya ada di `lib/site.ts`:

- `appStoreUrl`: masih `null`, jadi tombol unduh tampil sebagai "Coming soon". Isi dengan link App Store setelah app rilis.
- `contact.email`: tampil di `/privacy` dan `/support`. Selama kosong (`null`), kedua halaman itu menampilkan tanda draf, tidak masuk mesin pencari, dan tidak ditautkan dari footer.
- `contact.owner`: opsional. Selama `null`, nama pemilik tidak disebut. Kalau diisi, pakai nama yang sama seperti penjual di App Store.
- `privacyUpdated`: ganti setiap kali isi `/privacy` berubah.
- `prices`: samakan dengan harga di App Store Connect.

## Privacy dan Support

Isinya ditulis dari perilaku app tanpa 3D per 22 Desember 2026: foto disimpan di iPhone, dan lima foto scan pertama dikirim ke OpenAI begitu scan itu selesai, untuk potret AI. App menulisnya tepat di atas tombol Start scan. Kalau app berubah (server, layanan AI, analytics), teks di `app/(help)/` ikut diubah.

## Deploy ke Vercel

Tayang di https://recrown-five.vercel.app (proyek `recrown`, akun Vercel `kakmul1`). Belum tersambung ke GitHub, jadi push tidak men-deploy apa pun. Untuk menayangkan perubahan, jalankan dari folder `web`:

```bash
vercel deploy --prod --project recrown --scope kakmul1s-projects --global-config ~/.vercel-kakmul1
```

`~/.vercel-kakmul1` menyimpan login akun itu, terpisah dari login Vercel CLI yang biasa di Mac ini. Tidak ada environment variable yang perlu diisi.

Kalau nanti disambungkan ke GitHub, set **Root Directory** proyeknya ke `web`.

## Aset

- `public/models/head.glb` adalah kepala contoh di halaman depan, dibuat dari `Head.usdz` (dikecilkan dan dikompres dengan gltf-transform). File aslinya ada di commit `4fc7163`.
- `public/scan/` adalah render dari kepala contoh yang sama, bukan foto orang. Scan lama memakai lapisan `HeadRegrowth.png`, jadi scan terbaru tampak lebih tipis. Itu disengaja: halaman ini tidak menjanjikan rambut tumbuh kembali.
- `public/app/` adalah potongan dari `AppStore/screenshots/` (`scan.webp` dari `en-US-v2/`, lainnya dari `en-US/`).
