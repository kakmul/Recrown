# Landing page Recrown

Next.js (App Router), tanpa backend. Semua halaman dirender statis.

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

Isinya ditulis dari perilaku kode app per 22 Desember 2026: apa yang disimpan, apa yang dikirim, dan tombol hapus yang tersedia. Kalau app berubah (server sendiri, tombol persetujuan, layanan AI lain, analytics), teks di `app/(help)/` ikut diubah.

## Deploy ke Vercel

Tayang di https://recrown-five.vercel.app (proyek `recrown`, akun Vercel `kakmul1`). Belum tersambung ke GitHub, jadi push tidak men-deploy apa pun. Untuk menayangkan perubahan, jalankan dari folder `web`:

```bash
vercel deploy --prod --project recrown --scope kakmul1s-projects --global-config ~/.vercel-kakmul1
```

`~/.vercel-kakmul1` menyimpan login akun itu, terpisah dari login Vercel CLI yang biasa di Mac ini. Tidak ada environment variable yang perlu diisi.

Kalau nanti disambungkan ke GitHub, set **Root Directory** proyeknya ke `web`.

## Aset

- `public/models/head.glb` dibuat dari `Recrown/Resources/Head.usdz` (dikecilkan dan dikompres dengan gltf-transform).
- `public/scan/` adalah render dari kepala contoh yang sama, bukan foto orang. Scan lama memakai lapisan `HeadRegrowth.png`, jadi scan terbaru tampak lebih tipis. Itu disengaja: halaman ini tidak menjanjikan rambut tumbuh kembali.
- `public/app/` adalah potongan dari `AppStore/screenshots/en-US/`.
