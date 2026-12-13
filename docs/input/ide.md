# Ide Proyek: SWARA (*Switch for All Product Era*)

> **Dokumen Input Tahap 1 — Alur AIDLC (Worksheet 11b)**  
> **Platform Target:** Aplikasi Mobile Flutter (Android)  
> **Tagline:** *"Smarter switch, better life"*

---

## 1. Latar Belakang & Permasalahan Nyata
Generasi Z (usia 15–25 tahun), termasuk mahasiswa dan masyarakat muda di sekitar kampus, sering mengalami budaya **FoMO (*Fear of Missing Out*)** dan **konsumsi impulsif**. Akibatnya, banyak barang layak pakai (pakaian, elektronik ringan, perlengkapan kos/rumah tangga, hingga barang hobi) menumpuk menjadi aset menganggur (*idle assets*).

Di sisi lain, ekosistem jual-beli dan barter barang bekas (*preloved*) saat ini masih memiliki tiga hambatan besar:
1. **Ketimpangan Informasi (*Market for Lemons*):** Deskripsi barang sering tidak transparan dan tidak terstandar, sehingga pembeli/pembarter takut mendapat barang cacat tersembunyi.
2. **Risiko Penipuan Transaksi Jarak Jauh:** Barter maupun tukar tambah antar-individu rawan gagal kirim atau wanprestasi karena tidak ada penjamin pihak ketiga.
3. **Kurangnya Efisiensi Logistik Lokal:** Barang berukuran besar/berat mahal jika dikirim ekspedisi, padahal sering kali ada pengguna lain di kota/radius terdekat yang bisa bertransaksi langsung (COD).

---

## 2. Pengguna Sasaran & Peran Sistem
Aplikasi SWARA melayani **2 peran utama**:

1. **Pengguna Umum (1 peran serba bisa)**
   - Target utama: Gen Z (15–25 tahun) / mahasiswa & masyarakat umum.
   - Satu akun otomatis dapat mengunggah barang ke etalase sekaligus bertindak sebagai **penjual**, **pembeli**, **pembarter**, maupun pelaku **tukar tambah**.
   - **Verifikasi Identitas (KYC) & Batasan Usia < 17 Tahun:** Seluruh pengguna wajib melalui verifikasi identitas (KYC). Pengguna berusia di bawah 17 tahun dikenakan batasan khusus (misalnya jenis identitas pelajar/KIA dan pembatasan nominal/jenis transaksi demi keamanan).
2. **Admin / Moderator (Admin Escrow)**
   - Memverifikasi pengajuan KYC pengguna dan memoderasi unggahan barang yang melanggar ketentuan kategori.
   - Berperan sebagai **pihak ketiga penengah dan pemutus sengketa (Admin Escrow)** apabila terjadi komplain ketidaksesuaian barang dengan *Validation Survey*.

---

## 3. Gambaran Solusi Utuh
**SWARA** menyediakan platform mobile **ekonomi sirkular lokal** untuk **Barter**, **Tukar Tambah**, dan **Jual-Beli Preloved** dalam 4 kategori barang yang diperbolehkan (**Fashion**, **Elektronik Ringan**, **Perlengkapan Rumah Tangga**, dan **Hobi** — mengecualikan makanan/barang mudah rusak serta aset berlegalitas tinggi seperti kendaraan bermotor).

Alur penyelesaian masalah dari awal hingga akhir:
1. **Autentikasi & Verifikasi (KYC):** Pengguna mendaftar/masuk dan melengkapi verifikasi identitas; data pribadi sensitif (TTL, alamat jalan lengkap, nomor HP/email) disembunyikan dari tampilan publik.
2. **Unggah Barang + *Validation Survey*:** Pemilik mengunggah foto barang (Kamera/Galeri), memilih kategori, mengisi estimasi nilai secara manual, menandai lokasi (GPS/Peta), serta mengisi form **Validation Survey yang berbeda untuk tiap kategori**. Sistem menentukan secara otomatis metode logistik (**Ekspedisi + Escrow** untuk barang kecil–menengah, atau **Lokal/COD tanpa Escrow** untuk barang besar–berat berdasarkan kategori/berat).
3. **Eksplorasi, Filter & Peta Lokal:** Pengguna mencari barang melalui **filter biasa** (kategori, mode transaksi, rentang estimasi harga, dan lokasi/peta) tanpa menampilkan data pribadi pemilik (hanya kota/kecamatan & estimasi jarak).
4. **Negosiasi (Chat & Telepon) + Pengajuan Transaksi:** Pengguna dapat berdiskusi lewat chat/telepon dan mengajukan **Beli**, **Barter**, atau **Tukar Tambah**.
   - Satu barang milik pengguna boleh diajukan ke beberapa target berbeda secara bersamaan.
   - Begitu **salah satu penawaran disetujui**, barang langsung berstatus **`reserved` (terkunci)**, penawaran ganda lainnya otomatis dibatalkan, dan pihak terkait menerima **notifikasi** bahwa barang telah *reserved*.
5. **Escrow, Pembayaran Digital & Penyelesaian:**
   - Untuk transaksi via ekspedisi: pembayaran/jaminan digital (**QRIS, OVO, Transfer**) masuk ke **Escrow**. Pada **Barter**, kedua pihak menyetor dana jaminan; pada **Tukar Tambah**, kedua pihak menyetor dana jaminan ditambah selisih nilai dari pihak yang nilai barangnya lebih rendah.
   - Untuk transaksi **COD (barang besar/berat)**: transaksi melewati (*bypass*) sistem Escrow dan diselesaikan secara langsung dengan inspeksi fisik.
   - Sistem memberlakukan **batas waktu otomatis** (*auto-cancel* bila tidak diproses/dikirim, dan *auto-complete* bila tidak ada konfirmasi/komplain hingga tenggat).
   - Jika barang tidak sesuai *Validation Survey*, penerima dapat mengajukan **Komplain/Sengketa** yang menahan pencairan Escrow hingga diputuskan oleh **Admin Escrow**.
6. **Notifikasi Real-Time / Status:** Pengguna menerima notifikasi setiap ada pesan chat baru maupun perubahan status penawaran, *reserved*, escrow, pengiriman, dan sengketa.

---

## 4. Ruang Lingkup & Batasan Versi 1 (MVP UAS)

### Masuk dalam Versi 1 (Wajib Ada)
- **Platform:** Khusus **Mobile** (Flutter Android).
- **Peran & Keamanan:** User Umum (serba bisa), Admin/Moderator (Admin Escrow), Verifikasi Identitas (KYC) + batasan khusus usia < 17 tahun, serta penyembunyian data pribadi publik.
- **Mode Transaksi:** Barter, Tukar Tambah, dan Jual-Beli Preloved.
- **Unggah & Validasi:** Upload Gambar Produk (Kamera/Galeri), input estimasi nilai manual, **Validation Survey berbeda per kategori**, dan klasifikasi logistik otomatis (Ekspedisi vs COD berdasarkan kategori/berat).
- **Pencarian & Lokasi:** Peta + GPS dan **filter biasa** (kategori, mode, harga, lokasi).
- **Transaksi & Perlindungan:** Escrow (termasuk aturan jaminan ganda pada barter/tukar tambah & *bypass* untuk COD), Pembayaran Digital (QRIS, OVO, Transfer), penguncian barang (`reserved`) dengan dukungan penawaran ganda, *auto-cancel*, *auto-complete*, dan resolusi sengketa oleh Admin Escrow.
- **Komunikasi & Notifikasi:** Chat, Telepon, serta Notifikasi (chat baru & perubahan status transaksi).
- **Ketentuan Wajib UAS:** Halaman **About** memuat Nama & NIM seluruh anggota kelompok, validasi form, serta penanganan kondisi *loading*, *empty*, dan *error*.

### Ditunda / Di Luar Versi 1 (*Out of Scope*)
- **Smart Matching** berbasis AI/wishlist otomatis (V1 menggunakan filter biasa & peta).
- **Rating & Ulasan** pengguna.
- **Follower / Following** (fitur jejaring sosial).
- **Promo / Voucher**.
- Tampilan **Web / Desktop**.

---

## 5. Keputusan Teknis & Tim yang Disepakati
1. **Tim Pengembang (5 Orang):**
   - **I Kadek Santa Buana Gotama** (`2415051019`, `@SanDVloper`) — Ketua / Project Manager
   - **I Ketut Guntur Putra Dangin** (`[Lengkapi NIM]`, `@[Lengkapi GitHub]`) — Anggota
   - **I Gede Adiwidya Utama** (`[Lengkapi NIM]`, `@[Lengkapi GitHub]`) — Anggota
   - **Ni Kadek Intan Lestari** (`[Lengkapi NIM]`, `@[Lengkapi GitHub]`) — Anggota
   - **Putu Indra Mahardika** (`[Lengkapi NIM]`, `@[Lengkapi GitHub]`) — Anggota
2. **Backend & Penyimpanan Data:** **Supabase** (Auth, PostgreSQL + RLS, Storage Foto, Realtime) + penyimpanan lokal (`SharedPreferences` untuk preferensi & draft form).
3. **Batas Simulasi V1:** Pembayaran **QRIS / OVO / Transfer**, **Escrow**, dan fitur **Telepon** menggunakan mode **simulasi/sandbox** yang terintegrasi penuh dengan alur status database Supabase.
4. **Angka Aturan Bisnis V1:**
   - **KYC & Batasan < 17 Tahun:** Usia ≥ 17 tahun menggunakan KTP; usia < 17 tahun menggunakan Kartu Pelajar/KIA dengan batas maksimal estimasi nilai transaksi **Rp 500.000**.
   - **Peringatan ketimpangan nilai barter:** muncul bila selisih estimasi nilai barang > **20%**.
   - **Batas waktu otomatis:** *auto-cancel* **2×24 jam** bila tidak diproses/dikirim, *auto-complete* **3×24 jam** bila tidak ada konfirmasi/komplain setelah barang diterima.
