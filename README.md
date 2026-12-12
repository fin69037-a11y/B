# V-Panel Website (Netlify)

Isi: landing page, halaman admin dengan editor Lua, dan endpoint loadstring.

| URL | Fungsi |
|---|---|
| `/` | Halaman utama + tombol salin loadstring |
| `/raw` (juga `/script.lua`) | Isi Lua terbaru. Ini yang dipanggil loadstring |
| `/admin/` | Editor Lua (pakai password) |

Loadstring: `loadstring(game:HttpGet("https://NAMA-SITUS.netlify.app/raw"))()`
URL-nya tetap. Yang berubah isinya, begitu kamu menekan "Simpan & terbitkan".

## Deploy
1. Upload folder ini ke repo GitHub (tanpa `node_modules`).
2. Netlify > Add new site > Import from Git > pilih repo. Build command kosong, biarkan deteksi otomatis.
3. **Wajib:** Site configuration > Environment variables > tambah `ADMIN_PASSWORD` (isi password panjang). Lalu Deploy ulang.
4. Buka `https://NAMA-SITUS.netlify.app/admin/`, masuk, edit, simpan.

Atau pakai CLI: `npm i -g netlify-cli && npm install && netlify deploy --prod`.

## Catatan
- Script bawaan ada di `default.lua`. Kalau kamu ganti file itu, jalankan `npm run gen` (otomatis juga saat install).
- Tombol "Reset ke bawaan" mengembalikan ke `default.lua`. Versi lama tersimpan di Riwayat (30 terakhir).
- Isi `/raw` bisa dibaca siapa saja yang tahu URL-nya. Jangan taruh rahasia di dalam script.
