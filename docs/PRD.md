# PRD — SWARA (*Switch for All Product Era*)

> **Versi:** 1.0 (MVP UAS Pengembangan Aplikasi Mobile — Undiksha)  
> **Tanggal:** 13 Desember 2026 | **Target Rilis APK:** 19 Desember 2026  
> **Platform:** Mobile Android (Flutter) | **Backend:** Supabase (Auth, PostgreSQL, Storage, Realtime)

---

## 1. Ringkasan & Permasalahan
**SWARA** (*"Smarter switch, better life"*) adalah aplikasi mobile platform **barter digital, tukar tambah, dan jual-beli preloved lokal** bagi Gen Z (usia 15–25 tahun). SWARA menyelesaikan tiga masalah nyata di ekosistem barang bekas:
1. **Aset menganggur (*idle assets*)** akibat budaya FoMO dan konsumsi impulsif.
2. **Ketimpangan informasi (*Market for Lemons*)** karena kondisi barang bekas sering tidak jujur atau tidak terstandar.
3. **Risiko penipuan transaksi & mahalnya logistik** saat menukar barang jarak jauh maupun lokal.

---

## 2. Pengguna & Peran
| Peran | Hak Akses & Tanggung Jawab |
|---|---|
| **Pengguna Umum (Serba Bisa)** | Satu akun otomatis dapat menjual, membeli, barter, dan tukar tambah. Wajib **Verifikasi Identitas (KYC)**. Pengguna usia **< 17 tahun** menggunakan Kartu Pelajar/KIA dengan batas maksimal estimasi transaksi **Rp 500.000**; usia **≥ 17 tahun** menggunakan KTP tanpa batas tersebut. |
| **Admin / Moderator (Admin Escrow)** | Memverifikasi pengajuan KYC, memoderasi barang yang melanggar ketentuan kategori, serta bertindak sebagai **pihak ketiga pemutus sengketa Escrow**. |

---

## 3. Ruang Lingkup Versi 1 (MVP)
- **Masuk V1 (*In Scope*):** Autentikasi & KYC (<17 vs ≥17), Profil & Halaman About Tim (NIM & Nama), Unggah Barang + Upload Foto (Kamera/Galeri), **Validation Survey berbeda per kategori** (Fashion, Elektronik Ringan, Perlengkapan Rumah Tangga, Hobi), Klasifikasi otomatis **Ekspedisi + Escrow** vs **Lokal/COD tanpa Escrow**, Eksplorasi dengan **filter biasa & Peta GPS**, Privasi data pribadi publik, **Barter / Tukar Tambah / Jual-Beli**, Penguncian **`reserved`** + penawaran ganda, Pembayaran Digital **simulasi** (QRIS, OVO, Transfer) + **Escrow**, **Chat & Telepon simulasi**, **Notifikasi** (chat & perubahan status), serta **Panel Admin Escrow** (KYC, moderasi, sengketa).
- **Di Luar V1 (*Out of Scope*):** Smart Matching otomatis, Rating & Ulasan, Follower/Following, Promo/Voucher, dan tampilan Web/Desktop.

---

## 4. User Stories Utama & Kriteria Keberhasilan
| ID | User Story | Acceptance Criteria |
|---|---|---|
| **US-01** | Sebagai pengguna baru, saya ingin mendaftar, login, dan melakukan KYC sesuai usia (<17 / ≥17 tahun), agar akun saya terpercaya untuk bertransaksi. | Form validasi berjalan; akun tersimpan di Supabase Auth + `profiles`; user <17 otomatis terdeteksi & dibatasi nilai transaksi ≤ Rp 500.000; halaman About menampilkan Nama & NIM 5 anggota. |
| **US-02** | Sebagai pemilik barang, saya ingin mengunggah barang dengan foto kamera/galeri, estimasi nilai manual, lokasi GPS, dan **Validation Survey khusus kategori**, agar calon penukar melihat kondisi jujur barang saya. | Foto terunggah ke Supabase Storage; pertanyaan survey berubah otomatis sesuai 4 kategori; metode logistik (`ekspedisi` vs `cod`) terhitung otomatis dari kategori/berat; draft tersimpan lokal. |
| **US-03** | Sebagai pencari barang, saya ingin mencari, memfilter (kategori, mode, harga, lokasi), dan melihat sebaran barang di **Peta**, agar mudah menemukan barang terdekat tanpa melanggar privasi pemilik. | Filter & peta (`flutter_map`) menampilkan barang berstatus `available`; data pribadi (TTL, alamat lengkap, no. HP/email) disembunyikan dan hanya tampil kota/kecamatan + estimasi jarak. |
| **US-04** | Sebagai pembarter/pembeli, saya ingin mengajukan Beli, Barter, atau Tukar Tambah (termasuk mengajukan 1 barang saya ke beberapa target), agar peluang cocok lebih tinggi. | Peringatan muncul jika selisih estimasi barter >20%; satu barang bisa diajukan ke >1 target; saat 1 penawaran disetujui, barang langsung `reserved`, penawaran ganda lain otomatis batal + kirim notifikasi. |
| **US-05** | Sebagai peserta transaksi ekspedisi, saya ingin menyetor pembayaran/jaminan **Escrow** via QRIS/OVO/Transfer (simulasi) dan memantau status hingga selesai, agar transaksi aman. | Barter menahan jaminan kedua pihak; Tukar Tambah menahan jaminan kedua pihak + selisih nilai; transaksi **COD** melewati Escrow; tenggat *auto-cancel* (2×24 jam) & *auto-complete* (3×24 jam) tercatat dan dapat diuji. |
| **US-06** | Sebagai pengguna yang bernegosiasi, saya ingin berdiskusi lewat **Chat & Telepon (simulasi)** serta menerima **Notifikasi**, agar koordinasi transaksi lancar. | Chat tersimpan real-time di Supabase; kartu konteks penawaran tampil di chat; layar simulasi telepon berfungsi; notifikasi muncul saat pesan baru atau status penawaran/escrow/`reserved` berubah. |
| **US-07** | Sebagai penerima barang bermasalah, saya ingin mengajukan **Komplain/Sengketa** jika barang tidak sesuai Validation Survey, agar pencairan dana Escrow ditahan. | Tombol Ajukan Sengketa mengubah status transaksi ke `disputed`, menahan pencairan Escrow, dan menampilkan bukti keluhan ke Admin Escrow. |
| **US-08** | Sebagai Admin Escrow, saya ingin memverifikasi KYC, memoderasi barang terlarang, dan memutus sengketa Escrow, agar keamanan platform terjaga. | Role `admin` dapat membuka Panel Admin, menyetujui/menolak KYC, menonaktifkan listing melanggar, dan memutus sengketa (`refund` atau `release_escrow`). |

---

## 5. Daftar Screen Fungsional (Minimal 5 Screen — Total 10 Screen Aktif)
1. **Login & Register Screen** — Autentikasi akun + pilih tanggal lahir (deteksi usia <17).
2. **KYC Verification Screen** — Upload foto KTP (≥17) atau Kartu Pelajar/KIA (<17) + status verifikasi.
3. **Beranda / Explore Screen *(Golden Screen)*** — Feed 2 kolom, pencarian, filter kategori/mode/harga/lokasi.
4. **Peta Lokal Screen** — Peta sebaran barang terdekat berbasis GPS (`flutter_map` + OpenStreetMap).
5. **Detail Barang Screen** — Galeri foto, hasil *Validation Survey* per kategori, indikator Ekspedisi+Escrow / COD, dan aksi tawar/chat.
6. **Upload Barang + Validation Survey Screen** — Kamera/galeri, input estimasi nilai manual, GPS, form survey dinamis per kategori, klasifikasi otomatis Ekspedisi vs COD.
7. **Etalase & Transaksi Screen (Pengajuan, Pembayaran Simulasi & Escrow Tracker)** — Pengajuan Barter/Tukar Tambah/Beli, pembayaran simulasi QRIS/OVO/Transfer, status stepper Escrow/COD, komplain sengketa.
8. **Chat Room & Simulasi Telepon Screen** — Daftar chat, ruang chat real-time dengan kartu tawaran, dan tombol/layar simulasi telepon.
9. **Notifikasi Screen** — Daftar notifikasi chat, penawaran disetujui, pembatalan karena *reserved*, dan pembaruan Escrow.
10. **Profil, About Tim & Panel Admin Screen** — Profil user, status KYC, **Halaman About (Nama & NIM 5 anggota)**, serta akses **Panel Admin Escrow** khusus akun `admin`.

---

## 6. Aturan Bisnis & Penanganan Kondisi Wajib
- **Kategori Diperbolehkan:** Hanya `Fashion`, `Elektronik Ringan`, `Perlengkapan Rumah Tangga`, dan `Hobi` (makanan/mudah rusak & kendaraan bermotor dilarang).
- **Estimasi & Ketimpangan:** Estimasi nilai diinput manual pemilik; sistem menampilkan peringatan jika selisih nilai barter > **20%**.
- **Logistik Otomatis:** Barang berat > **5 kg** atau kategori/ukuran besar otomatis berstatus **`cod`** (*bypass* Escrow); selain itu otomatis **`ekspedisi`** (wajib Escrow).
- **Penguncian & Penawaran Ganda:** Penawaran disetujui → barang sumber & target terkunci `reserved` → penawaran lain yang melibatkan barang tersebut otomatis berubah ke `cancelled_reserved` + notifikasi terkirim.
- **Tenggat Otomatis:** *Auto-cancel* **2×24 jam** (tidak diproses/dikirim) dan *auto-complete* **3×24 jam** (tidak ada konfirmasi/komplain).
- **Kondisi UI Wajib:** Setiap screen aktif wajib memiliki validasi input serta state **Loading**, **Empty**, dan **Error** (dengan tombol *Coba Lagi*).
