# AGENTS.md — Aturan Kerja Agen AI & Tim Proyek SWARA

Dokumen ini adalah panduan wajib bagi seluruh **agen AI** (Antigravity, Cursor, Copilot, Claude, Gemini, dll.) dan seluruh **anggota tim (maks. 5 orang)** yang berkontribusi di repositori **SWARA (*Switch for All Product Era*)** untuk Proyek UAS Pengembangan Aplikasi Mobile (Undiksha).

---

## 1. Konteks Proyek & Alur Kerja AIDLC (Worksheet 11b)
- **Aplikasi:** **SWARA** — Platform barter digital, tukar tambah, dan preloved lokal dengan **Validation Survey** dan **Escrow**.
- **Target:** Aplikasi mobile **Flutter** yang utuh (minimal 5 screen fungsional aktif + halaman About berisi NIM & Nama seluruh anggota), terhubung database & fitur perangkat (Kamera/Upload Foto & GPS/Lokasi).
- **DILARANG *one-shot prompt*:** Jangan pernah men-generate seluruh aplikasi sekaligus dalam satu perintah. Kerjakan bertahap **1 task per sesi** sesuai daftar di `docs/TASKS.md`.
- **Wajib Baca Sebelum Ngoding:** Sebelum menulis atau mengubah kode fitur apa pun, agen wajib memeriksa:
  1. `docs/PRD.md` (ruang lingkup & user story yang disepakati)
  2. `docs/ARCHITECTURE.md` (struktur folder, skema database, & kontrak Provider–Repository)
  3. `docs/DESIGN_SYSTEM.md` (token warna, tipografi, komponen, & aturan anti-slop)
  4. `docs/TASKS.md` (ID task, penanggung jawab, & kriteria keberhasilan)
- **Aturan Emas Pemahaman Kode (Persiapan Ujian Tanpa AI — 30% Nilai Individu):**
  - Tulis kode yang **sederhana, eksplisit, mudah dibaca, dan mudah dimodifikasi manual dalam 3–5 menit tanpa AI**.
  - Hindari *over-engineering*, abstraksi berlapis yang tidak perlu, atau *code generation* yang membingungkan.
  - Setelah selesai membuat/mengubah kode, berikan penjelasan singkat alur **Screen → Provider → Repository** agar mahasiswa memahami penuh kode di bagiannya sebelum commit.

---

## 2. Arsitektur Wajib (`Screen – Provider – Repository`)
Seluruh anggota wajib menggunakan pola **Feature-First** + **Screen – Provider – Repository** secara konsisten:

```text
lib/
├── core/                      # Dikelola bersama/PM (theme, shared widgets, config, router)
│   ├── config/
│   ├── routes/
│   ├── theme/
│   └── widgets/
└── features/
    └── <nama_fitur>/          # Milik vertikal 1 anggota (UI sampai data)
        ├── models/            # Entity + fromJson / toJson
        ├── repositories/      # Akses Backend DB / API / Local Storage
        ├── providers/         # ChangeNotifier (state loading, empty, error, data)
        ├── screens/           # Halaman UI (memanggil Provider, BUKAN Repository)
        └── widgets/           # Widget khusus fitur ini
```

**Aturan Arsitektur:**
1. **Screen dilarang memanggil Repository atau SDK database secara langsung.** Semua logika data dan *state* wajib lewat `Provider`.
2. **Setiap Screen fungsional wajib menangani 4 kondisi** menggunakan shared state widget di `lib/core/widgets/`:
   - **Loading** (skeleton/indikator halus)
   - **Empty** (data kosong + pesan jelas)
   - **Error** (gagal koneksi/validasi + tombol *Coba Lagi*)
   - **Success** (konten utama)
3. **Setiap form input wajib memiliki validasi** (`TextFormField` validator) dengan pesan kesalahan dalam Bahasa Indonesia yang jelas.
4. **Halaman About** wajib mencantumkan **Nama dan NIM seluruh anggota tim** (syarat wajib APK Release UAS).

---

## 3. Aturan Desain & Anti-Slop UI SWARA
Agar tampilan aplikasi buatan 5 orang tetap **satu rasa (serasi)** dan bebas dari *AI UI slop*:

1. **Basis Komponen:** Gunakan **Flutter Material 3 standar** yang sudah di-theme di `lib/core/theme/` dan shared widgets di `lib/core/widgets/`. Dilarang menambah package UI eksternal berat tanpa persetujuan Ketua/PM.
2. **Dilarang Hardcode Warna & Font:**
   - **DILARANG** menulis `Colors.*` atau `Color(0x...)` langsung di dalam screen fitur. Wajib gunakan token `AppColors` dan `AppSpacing`.
   - **DILARANG** menulis `fontFamily` atau ukuran teks acak di screen. Wajib gunakan `Theme.of(context).textTheme`.
3. **Palet Resmi SWARA (Aturan 60-30-10):**
   - **Canvas Background (60%):** Warm Off-White `#F8F9F7`
   - **Surface / Card:** `#FFFFFF` dengan border 1px `#E5E7EB` dan **`elevation: 0`** (tanpa drop shadow hitam tebal)
   - **Ink / Teks:** Utama `#111827`, Sekunder `#6B7280`
   - **Primary (Trust, CTA Utama, Escrow):** Deep Teal `#0F766E` (tint lembut `#F0FDFA`, border `#CCFBF1`)
   - **Secondary Accent (Tag Barter / Tukar Tambah / Sorotan Status):** Warm Terracotta Orange `#EA7D1E` (tint `#FFF7ED`) — gunakan secara hemat
   - **Semantik Status:** Success `#059669`, Warning `#D97706`, Error `#DC2626`
4. **Tipografi Resmi (`google_fonts`, dikonfigurasi terpusat di `app_theme.dart`):**
   - **Heading, Brand & Harga:** `Outfit`
   - **Body, Label, Form Validation Survey & Chat:** `Inter`
5. **Spacing, Radius & Ikon:**
   - Spacing baku: `8`, `12`, `16`, `24` px. Radius baku: `12` (tombol/input) dan `16` (kartu).
   - Gunakan **1 gaya ikon tunggal** di seluruh aplikasi: `Icons.*_rounded`. **DILARANG memakai emoji sebagai pengganti ikon UI.**
6. **Larangan Anti-Slop:**
   - Dilarang memakai gradien dekoratif mencolok, drop shadow tebal, *card* bertumpuk di dalam *card*, atau badge warna-warni berlebihan.
   - Kartu produk pada grid beranda dibatasi **maksimal 4 informasi** (Foto, Judul 1 baris, Harga/Estimasi Nilai, dan 1 pill transaksi + jarak lokasi).
   - Setiap screen hanya boleh memiliki **1 tombol aksi utama (CTA)** yang menonjol.
7. **Aturan Micro-Animation Ringan:**
   - Gunakan hanya widget animasi bawaan Flutter (`Hero`, `AnimatedScale`, `AnimatedContainer`, `AnimatedSwitcher`, `TweenAnimationBuilder`) dengan durasi cepat **`120–280ms`** (`Curves.easeOutCubic`).
   - **Dilarang** membuat `AnimationController` rumit di halaman fitur, dilarang memasang animasi *slide/bounce* berulang pada setiap item `ListView`/`GridView` saat scroll, dan dilarang menambah file Lottie berat.

---

## 4. Keamanan Kode & Data Sensitif
1. **DILARANG KERAS** menaruh API key, URL/key rahasia backend, token, atau password secara *hardcoded* di dalam file `.dart`, `README.md`, `docs/`, maupun `docs/ai-log/`.
2. Seluruh konfigurasi sensitif wajib dimuat dari file `.env` (yang sudah diabaikan di `.gitignore`).
3. Hanya template variabel tanpa nilai rahasia yang boleh di-commit di `.env.example`.
4. Validasi izin akses data (Auth / RLS) agar pengguna hanya dapat mengubah/menghapus data miliknya sendiri.

---

## 5. Aturan Kolaborasi Git & Pull Request (5 Anggota)
1. **Satu akun GitHub pribadi per anggota:** Setiap anggota wajib commit & membuat PR memakai akun GitHub pribadinya sendiri (diperiksa langsung oleh Dosen/TA pada komponen 20% nilai individu).
2. **Jangan push langsung ke `main` untuk pengerjaan fitur.** Buat branch dari `main` terbaru:
   - `feat/<id-task>-<deskripsi-singkat>` (contoh: `feat/T04-validation-survey`)
   - `fix/<id-task>-<deskripsi-singkat>` (contoh: `fix/T07-escrow-status`)
3. **Format pesan commit wajib menyebut ID Task dari `docs/TASKS.md`:**
   - Contoh: `T04: tambah form validation survey dan upload foto`
4. **Batas Kepemilikan Folder:** Jangan mengubah file di dalam `lib/features/<fitur_anggota_lain>/` atau `lib/core/` tanpa persetujuan pemilik modul / Ketua Kelompok.
5. **Syarat Merge PR:**
   - `flutter analyze` bebas error dan aplikasi berjalan normal.
   - Melampirkan screenshot tampilan dari HP/Emulator untuk verifikasi konsistensi desain.
   - Berkas `docs/ai-log/<NIM_atau_Nama>.md` sudah diperbarui.

---

## Aturan Wajib Pencatatan AI-Log (Otomatis oleh Agen)
Setiap kali selesai mengerjakan satu task, fitur, atau perbaikan bug:
1. Agen WAJIB otomatis menambahkan catatan baru (append, jangan hapus catatan lama)
   ke berkas `docs/ai-log/<NIM_atau_Nama>.md`.
2. Isi setiap catatan wajib singkat dan memuat:
   - Tanggal & ID Task (misal: `2026-12-10 | T03 - Form Laporan`)
   - Prompt Asli: (salin persis perintah pengguna apa adanya, jangan diubah)
   - Tindakan Agen: (maks. 4 baris: ringkasan solusi & daftar file yang diubah)
   - Verifikasi Mahasiswa: [diisi mahasiswa setelah cek di HP & paham kodenya]
3. Dilarang menulis API key, token, atau password ke dalam ai-log.

> **Catatan untuk anggota yang memakai AI versi web browser** (misal ChatGPT Web / Gemini Web): tempelkan catatan dengan format yang persis sama secara manual ke berkas `docs/ai-log/<NIM_atau_Nama>.md` sebelum melakukan commit.

### Template Entri `docs/ai-log/<NIM_atau_Nama>.md`
```markdown
### YYYY-MM-DD | TXX - Nama Task Singkat
- **Prompt Asli:** "<salin persis perintah pengguna apa adanya>"
- **Tindakan Agen:**
  - Ringkasan singkat solusi yang dibuat (maks. 4 baris).
  - File diubah: `lib/features/...`, `...`
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji di HP & memahami alur UI -> Provider -> Repository]
```

---

## 6. Checklist Agen Sebelum Menyatakan Task Selesai
- [ ] Kode sesuai `docs/PRD.md`, `docs/ARCHITECTURE.md`, dan `docs/DESIGN_SYSTEM.md`.
- [ ] Arsitektur `Screen – Provider – Repository` terjaga (tidak ada query langsung dari Screen).
- [ ] Form validasi + state `loading`, `empty`, dan `error` sudah tertangani.
- [ ] Tidak ada hardcode warna/font, tidak ada AI slop, dan tidak ada secret key yang bocor.
- [ ] `flutter analyze` tidak menghasilkan error.
- [ ] Entri baru sudah di-append ke `docs/ai-log/<NIM_atau_Nama>.md` tanpa menghapus catatan lama.
