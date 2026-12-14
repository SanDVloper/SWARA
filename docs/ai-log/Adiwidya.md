# AI-Log — I Gede Adiwidya Utama (NIM: [Lengkapi])

> **Modul:** Upload Barang, Validation Survey Dinamis per Kategori & Etalase (`lib/features/listing/`) | **Task:** `T09`–`T11`

---

<!-- Tambahkan entri baru di bawah garis ini (append, jangan hapus catatan lama) -->

### 2026-12-14 | T09 - Skema Validation Survey Dinamis per Kategori
- **Prompt Asli:** "aku adiwidya dapat tugas T09-T011, pandu aku ya dari awal sampe akhir , ingatkan aku juga kapann harus comit pull push dan mengupdate docs ai log nya" (dilanjutkan persetujuan memulai T09)
- **Tindakan Agen:**
  - Mengembalikan `.env.example`, membuat branch `feat/T09-validation-survey`, dan membuat model `SurveySchema` beserta `SurveyQuestion` untuk 4 kategori (`fashion`, `elektronik`, `rumah_tangga`, `hobi`) serta aturan otomatis logistik (`ekspedisi` vs `cod`) yang terhubung ke `BusinessRules`.
  - File diubah: `lib/features/listing/models/survey_schema.dart`, `docs/ai-log/Adiwidya.md`
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji & memahami alur kode]

### 2026-12-14 | T10 - Upload Barang Screen + Validation Survey & Draft Lokal
- **Prompt Asli:** "udah" (melanjutkan ke T10 setelah PR T09 dibuat)
- **Tindakan Agen:**
  - Membuat `ItemModel`, `ListingRepository` (upload foto ke Supabase Storage `item-photos`, CRUD `items`, dan draft lokal `SharedPreferences`), `ListingProvider`, serta `UploadItemScreen` (kamera/galeri, GPS lokasi, survey dinamis, validasi catatan minus, & logistik otomatis).
  - File diubah: `lib/features/listing/models/item_model.dart`, `lib/features/listing/repositories/listing_repository.dart`, `lib/features/listing/providers/listing_provider.dart`, `lib/features/listing/screens/upload_item_screen.dart`, `docs/ai-log/Adiwidya.md`
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji di HP & memahami alur UI -> Provider -> Repository]

### 2026-12-14 | T11 - Etalase Barang Saya Screen
- **Prompt Asli:** "lanjut" (melanjutkan ke T11 setelah PR T10 dibuat)
- **Tindakan Agen:**
  - Membuat `MyItemsScreen` pada branch `feat/T11-my-items` untuk menampilkan daftar barang milik sendiri dengan state Loading/Empty/Error/Success, indikator status (`available`, `reserved`, `completed`), serta aksi edit/hapus yang terkunci otomatis saat status `reserved`.
  - File diubah: `lib/features/listing/screens/my_items_screen.dart`, `docs/ai-log/Adiwidya.md`
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji di HP & memahami alur UI -> Provider -> Repository]
