# TASKS.md — Pembagian Tugas & Breakdown Task SWARA (5 Anggota)

> **Target Deadline UAS:** Sabtu, 19 Desember 2026 (E-Learning Undiksha)  
> **Konvensi Branch:** `feat/TXX-<ringkasan>` | **Konvensi Commit:** `TXX: <ringkasan perubahan>`  
> **Wajib:** Setiap selesai 1 task, update status di file ini dan pastikan `docs/ai-log/<NIM_atau_Nama>.md` terisi.

---

## 1. Peta Kepemilikan Modul Vertikal (Siap Disalin ke Form 5 Worksheet)
Setiap anggota bertanggung jawab penuh atas alur **Screen → Provider → Repository/Supabase** pada modulnya masing-masing (untuk persiapan tes modifikasi tanpa AI — bobot 30%).

| No | Nama & NIM Mahasiswa | GitHub | Modul & Folder Utama | Task ID |
|---|---|---|---|---|
| 1 | **I Kadek Santa Buana Gotama** (`2415051019`) *(Ketua/PM)* | `@SanDVloper` | Core Theme/Widgets, Setup Supabase, Auth, KYC, Profil & About (`lib/core/`, `lib/features/auth_profile/`) | `T01`–`T05`, `T19`–`T20` |
| 2 | **I Ketut Guntur Putra Dangin** (`[Lengkapi NIM]*`) | `@[Lengkapi]` | Explore (Golden Screen), Filter Biasa, Peta GPS & Detail Barang (`lib/features/explore/`) | `T06`–`T08` |
| 3 | **I Gede Adiwidya Utama** (`[Lengkapi NIM]*`) | `@[Lengkapi]` | Upload Barang + Kamera/Storage, Validation Survey Dinamis per Kategori & Etalase (`lib/features/listing/`) | `T09`–`T11` |
| 4 | **Ni Kadek Intan Lestari** (`[Lengkapi NIM]`) | `@[Lengkapi]` | Pengajuan Barter/Tukar Tambah/Beli, Penguncian `reserved`, Simulasi QRIS/OVO/Escrow/COD & Panel Admin (`lib/features/transaction/`) | `T12`–`T15` |
| 5 | **Putu Indra Mahardika** (`[Lengkapi NIM]`) | `@[Lengkapi]` | Chat Realtime + Kartu Tawaran, Simulasi Telepon & Pusat Notifikasi (`lib/features/communication/`) | `T16`–`T18` |

> *Catatan PM: Pastikan NIM (termasuk cek NIM Guntur `2415051056` & Adiwidya `2415051001` dari esai sebelumnya) serta username GitHub ke-4 anggota segera dilengkapi di tabel ini sebelum finalisasi Form 5 PDF & Halaman About.*

---

## 2. Daftar Task Ber-ID (`T01` – `T20`)

### Fase 1: Fondasi & Core (PIC: Santa — Hari 1: 13–14 Des)
| ID | Task | PIC | File / Folder Utama | Acceptance Criteria | Status |
|---|---|---|---|---|---|
| **T01** | Inisialisasi repo Flutter, `.gitignore` (`.env`), `AGENTS.md`, & paket dokumen AIDLC (`ide.md`, `PRD.md`, `DESIGN_SYSTEM.md`, `ARCHITECTURE.md`, `TASKS.md`) | Santa | `AGENTS.md`, `docs/`, `.env.example` | Semua dokumen AIDLC lengkap, selaras, dan ter-push ke `main` tanpa secret bocor. | `DONE` |
| **T02** | Setup skema database SQL Supabase (6 tabel + `public_profiles` + RPC `accept_offer` + Storage buckets + RLS) | Santa | `supabase/schema.sql`, `lib/core/config/supabase_config.dart` | Semua tabel, bucket `item-photos` & `kyc-docs`, dan RLS aktif; koneksi via `.env` berjalan. | `DONE` |
| **T03** | Bangun `lib/core/theme/` (`AppColors`, `AppSpacing`, `AppTheme` `Outfit+Inter`) & shared widgets (`SwaraButton`, `SwaraCard`, `SwaraTextField`, `SwaraBadge`, `SwaraStateView`, `SwaraPressable`, `SwaraProductCard`) | Santa | `lib/core/theme/`, `lib/core/widgets/`, `lib/core/utils/` | Seluruh komponen sesuai `DESIGN_SYSTEM.md`, nol hardcode warna, micro-animation 120–280ms berjalan. | `TODO` |
| **T04** | Fitur Auth (Login, Register dengan TTL & deteksi usia `<17`) + `AuthProvider` & `AuthRepository` | Santa | `lib/features/auth_profile/` | Daftar/login/logout via Supabase Auth; validasi form berjalan; `is_under_17` tersimpan akurat. | `TODO` |
| **T05** | Fitur Verifikasi KYC (upload KTP / Kartu Pelajar sesuai usia), Profil User, & **Halaman About Tim (Nama & NIM 5 Anggota)** | Santa | `lib/features/auth_profile/screens/` | Upload dokumen KYC ke `kyc-docs`, status KYC tampil di profil, Halaman About menampilkan 5 anggota. | `TODO` |

### Fase 2: Pengembangan Paralel 4 Modul Fitur (Hari 2–4: 14–16 Des)

#### Modul Explore & Peta (PIC: Guntur)
| ID | Task | PIC | File / Folder Utama | Acceptance Criteria | Status |
|---|---|---|---|---|---|
| **T06** | Beranda / Explore Screen (*Golden Screen*) + Search & Filter Biasa (kategori, mode transaksi, rentang harga, lokasi) | Guntur | `lib/features/explore/` | Feed 2 kolom pakai `SwaraProductCard` (maks 4 info); state Loading/Empty/Error berjalan; hanya tampilkan barang `available`. | `TODO` |
| **T07** | Peta Lokasi Lokal berbasis GPS (`geolocator` + `flutter_map` OpenStreetMap) | Guntur | `lib/features/explore/screens/map_screen.dart` | Izin GPS ditangani rapi (termasuk fallback jika ditolak); marker barang tampil di peta dengan estimasi jarak. | `TODO` |
| **T08** | Detail Barang Screen (foto `Hero`, hasil *Validation Survey* per kategori, indikator Ekspedisi+Escrow / COD, privasi pemilik) | Guntur | `lib/features/explore/screens/item_detail_screen.dart` | Data pribadi pemilik (TTL, alamat jalan, no HP) tersembunyi; tombol aksi mengarah ke Ajukan Penawaran & Chat. | `TODO` |

#### Modul Listing & Validation Survey (PIC: Adiwidya)
| ID | Task | PIC | File / Folder Utama | Acceptance Criteria | Status |
|---|---|---|---|---|---|
| **T09** | Skema *Validation Survey* Dinamis per 4 Kategori (`fashion`, `elektronik`, `rumah_tangga`, `hobi`) + aturan otomatis Ekspedisi vs COD | Adiwidya | `lib/features/listing/models/survey_schema.dart` | Pertanyaan survey berubah sesuai kategori terpilih; berat >5 kg / bulky otomatis memilih `cod`. | `TODO` |
| **T10** | Upload Barang Screen (Kamera/Galeri → Supabase Storage, GPS lokasi, estimasi manual, form survey, & simpan draft lokal) | Adiwidya | `lib/features/listing/screens/upload_item_screen.dart` | Foto terunggah ke `item-photos`; validasi input & catatan minus wajib terisi; draft lokal tersimpan di `SharedPreferences`. | `TODO` |
| **T11** | Etalase Barang Saya Screen (daftar barang milik sendiri, edit, hapus, indikator status `available` / `reserved` / `completed`) | Adiwidya | `lib/features/listing/screens/my_items_screen.dart` | Pemilik hanya bisa ubah/hapus barang sendiri; barang berstatus `reserved` terkunci dari edit/hapus. | `TODO` |

#### Modul Transaksi, Escrow & Admin (PIC: Intan)
| ID | Task | PIC | File / Folder Utama | Acceptance Criteria | Status |
|---|---|---|---|---|---|
| **T12** | Form Pengajuan Beli / Barter / Tukar Tambah (dukung penawaran ganda, peringatan ketimpangan >20%, & blokir >Rp 500rb bagi user `<17`) | Intan | `lib/features/transaction/screens/create_offer_screen.dart` | Satu barang dapat diajukan ke >1 target; peringatan muncul jika selisih >20%; batas usia <17 tervalidasi. | `TODO` |
| **T13** | Mekanisme Persetujuan & Penguncian `reserved` (panggil RPC `accept_offer`, batalkan penawaran ganda lain + kirim notifikasi) | Intan | `lib/features/transaction/repositories/` | Saat 1 penawaran disetujui, kedua barang jadi `reserved` dan penawaran ganda lain otomatis `cancelled_reserved`. | `TODO` |
| **T14** | Simulasi Pembayaran Digital (QRIS/OVO/Transfer), Escrow Tracker (ganda + selisih tukar tambah, *bypass* COD), tenggat 2×24j / 3×24j & Ajukan Sengketa | Intan | `lib/features/transaction/screens/escrow_screen.dart` | COD melewati Escrow; Ekspedisi mencatat jaminan kedua pihak; tombol *Simulasi Lewat Tenggat* & *Ajukan Komplain* berfungsi. | `TODO` |
| **T15** | Panel Admin Escrow (verifikasi KYC, moderasi barang, & putusan sengketa `refund` / `release_escrow`) | Intan | `lib/features/transaction/screens/admin_panel_screen.dart` | Hanya dapat diakses role `admin`; putusan sengketa mengubah status transaksi & mengirim notifikasi ke kedua pihak. | `TODO` |

#### Modul Komunikasi & Notifikasi (PIC: Indra)
| ID | Task | PIC | File / Folder Utama | Acceptance Criteria | Status |
|---|---|---|---|---|---|
| **T16** | Daftar Chat & Room Chat Realtime (Supabase Realtime + kartu konteks penawaran barter di header chat) | Indra | `lib/features/communication/screens/chat_room_screen.dart` | Pesan masuk/keluar tampil real-time; state loading/empty/error tertangani. | `TODO` |
| **T17** | Fitur Simulasi Telepon dari Room Chat (layar panggilan masuk/keluar simulasi + simpan log panggilan di chat) | Indra | `lib/features/communication/screens/mock_call_screen.dart` | Tombol telepon membuka layar panggilan simulasi dengan timer & mencatat `call_log` saat panggilan selesai. | `TODO` |
| **T18** | Pusat Notifikasi + Notifikasi Lokal (`flutter_local_notifications` untuk chat baru, status Escrow, & barang `reserved`) | Indra | `lib/features/communication/screens/notifications_screen.dart` | Notifikasi muncul saat status berubah/chat masuk; klik notifikasi membuka layar terkait & menandai terbaca. | `TODO` |

### Fase 3: Integrasi, Uji APK & Finalisasi UAS (Hari 5–6: 17–19 Des)
| ID | Task | PIC | File / Folder Utama | Acceptance Criteria | Status |
|---|---|---|---|---|---|
| **T19** | Integrasi akhir seluruh modul di `main`, uji end-to-end di HP Android fisik (termasuk uji kasus negatif), & build APK Release | Seluruh Tim (dipimpin Santa) | `android/`, GitHub Releases | Alur lengkap (Register→KYC→Upload→Explore/Peta→Barter/Escrow/COD→Chat→Admin) berjalan mulus di APK fisik. | `TODO` |
| **T20** | Lengkapi Form 1–6 Worksheet PDF, Video Demo (maks. 5–6 menit), akses repo ke Dosen/TA, & gladi pemahaman kode tanpa AI | Seluruh Tim | `README.md`, `docs/ai-log/`, E-Learning Undiksha | Semua berkas dikumpulkan sebelum 19 Des 2026; seluruh 5 anggota siap ubah kode 3–5 menit tanpa AI. | `TODO` |

---

## 3. Jadwal Kerja Cepat 6 Hari (13 – 19 Desember 2026)
- **Minggu, 13 Des:** Kunci dokumen AIDLC (`T01`), setup Supabase (`T02`), fondasi `lib/core/` (`T03`), dan bagikan akses repo GitHub ke 4 anggota.
- **Senin, 14 Des:** Santa tuntaskan Auth/KYC/About (`T04`–`T05`); 4 anggota mulai branch fitur masing-masing (`T06`, `T09`, `T12`, `T16`).
- **Selasa–Rabu, 15–16 Des:** Penyelesaian seluruh modul fitur paralel + PR bertahap (wajib screenshot + `ai-log`).
- **Kamis, 17 Des:** Integrasi di `main`, uji end-to-end & kasus negatif di HP Android fisik, perbaikan bug (`T19`).
- **Jumat, 18 Des:** Build APK Release → upload ke **GitHub Releases**, rekam video demo 5–6 menit, lengkapi PDF Worksheet Form 1–6, dan latihan internal modifikasi kode tanpa AI (`T20`).
- **Sabtu, 19 Des:** Final check semua tautan & kumpulkan di E-Learning Undiksha.
