# AI-Log — Ni Kadek Intan Lestari (NIM: [2415051057)

> **Modul:** Pengajuan Barter/Tukar Tambah/Beli, Penguncian Reserved, Escrow/COD & Panel Admin (`lib/features/transaction/`) | **Task:** `T12`–`T15`

---

<!-- Tambahkan entri baru di bawah garis ini (append, jangan hapus catatan lama) -->

### 2026-12-17 | T12 - Pengajuan Barter
- **Prompt Asli:** "okee ayo kita mulai harus dari mana, berikan dengan detail dan jelas agar aku tidak salah"
- **Tindakan Agen:**
  - Menyusun modul T12 dengan pola Screen–Provider–Repository di `lib/features/transaction/` beserta dukungan mode beli, barter, tukar tambah, validasi, dan state UI.
  - Memverifikasi hasil `flutter analyze` pada modul transaksi tanpa issue serta mengarahkan pembersihan file luar scope sebelum commit.
  - File diubah: `lib/features/transaction/offer_item_summary.dart`, `lib/features/transaction/offer_model.dart`, `lib/features/transaction/transaction_repository.dart`, `lib/features/transaction/transaction_provider.dart`, `lib/features/transaction/create_offer_screen.dart`, `docs/ai-log/Intan.md`
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji di HP & memahami alur UI -> Provider -> Repository]

### 2026-12-17 | T13 - Reserved
- **Prompt Asli:** Implementasi fitur T13 (Reserved) pada modul transaksi SWARA (`lib/features/transaction/`) sesuai aturan proyek dan catat di AI-log.
- **Tindakan Agen:** Membuat/memperbarui berkas fitur T13 di `lib/features/transaction/`, merapikan konstruktor di `transaction_provider.dart` hingga `flutter analyze` bersih, dan memperbarui catatan AI-log.
- **Verifikasi Mahasiswa:** Sudah mengecek tampilan layar `TransactionListScreen` ("Penawaran & Penguncian") di Chrome dalam kondisi belum login/tanpa sesi atau koneksi aktif (tampil pesan kendala koneksi/belum masuk, tab Penawaran Masuk & Terkirim, serta tombol Coba Lagi), lalu mengembalikan `app_routes.dart` ke kondisi semula (`MainShell()`) di branch `feat/T13-Reserved` tanpa melakukan push maupun pull.

### 2026-12-18 | T14 - Escrow & COD (Clean Rebuild)
- **Prompt Asli:** "Eksekusi rebuild T14 (Escrow & COD) dari awal di branch feat/T14-escrow-cod dengan mematuhi penuh AGENTS.md, docs/DESIGN_SYSTEM.md, seluruh dokumen di docs/, supabase/schema.sql, dan lib/core/."
- **Tindakan Agen:**
  - Membangun ulang T14 dengan pola Screen–Provider–Repository: menyelaraskan `OfferModel` (`OfferType`, `OfferStatus`, `LogisticsType`, `PaymentChannel`, jaminan Escrow `beli`/`barter`/`tukar_tambah`, aturan COD `> 5 kg`/`bulky`) & `DisputeModel`, memperketat validasi peserta/RLS/upload bukti sengketa + cleanup storage di `TransactionRepository`, memisahkan state list T13 & detail T14 di `TransactionProvider`, memecah `EscrowScreen` ke widget modular, serta menyambungkan navigasi `TransactionListScreen` + rute `/transactions` & `/escrow-payment`.
  - **Keputusan Arsitektur T12 → T13 → T14:** T12 membuat penawaran `pending` (`toInsertJson()`), T13 mengunci barang jadi `reserved` & membatalkan penawaran ganda (`accept_offer`), dan T14 melanjutkan transaksi `canOpenEscrowOrCod` ke pemilihan Escrow/COD, setoran QRIS/OVO/Transfer, kirim (`shipped`), selesai/batal, sengketa (`disputed`), dan RPC `process_expired_offers`; state daftar (T13) dan detail (T14) dipisah di `TransactionProvider` agar tidak saling menimpa saat back-navigation.
  - **3 Titik Ubah Cepat (Uji Tanpa AI 3–5 Menit):**
    1. Label & durasi tenggat 2×24j / 3×24j: `lib/core/utils/business_rules.dart` (`autoCancelDuration`, `autoCompleteDuration`) & `lib/features/transaction/widgets/escrow_status_cards.dart` (`EscrowDeadlineCard`).
    2. Opsi metode bayar digital (QRIS/OVO/Transfer): `PaymentChannel` di `lib/features/transaction/models/offer_model.dart` & pilihan tile di `EscrowDepositPanel` (`lib/features/transaction/widgets/escrow_payment_panel.dart`).
    3. Kondisi aktif tombol aksi transaksi: `EscrowActionsSection` di `lib/features/transaction/widgets/escrow_status_cards.dart` (`canMarkShipped`, `canConfirmCompleted`, `canDispute`, `canCancel`) & `OfferModel.canChangeLogisticsMethod`.
  - **Checklist Bukti PR:**
    - [x] `flutter analyze --no-pub` lolos (`No issues found!`).
    - [x] `flutter test --no-pub` lolos (`10/10` test pada `test/transaction_t14_test.dart` & `test/widget_test.dart`).
    - [ ] Lampirkan 2 screenshot alur Escrow & COD dari Chrome/HP pada deskripsi PR sebelum merge.
  - File diubah: `lib/features/transaction/models/offer_model.dart`, `lib/features/transaction/models/dispute_model.dart`, `lib/features/transaction/repositories/transaction_repository.dart`, `lib/features/transaction/providers/transaction_provider.dart`, `lib/features/transaction/screens/escrow_screen.dart`, `lib/features/transaction/screens/transaction_list_screen.dart`, `lib/features/transaction/widgets/offer_approval_card.dart`, `lib/features/transaction/widgets/transaction_feedback_banner.dart`, `lib/features/transaction/widgets/transaction_option_tile.dart`, `lib/features/transaction/widgets/escrow_stepper_card.dart`, `lib/features/transaction/widgets/escrow_payment_panel.dart`, `lib/features/transaction/widgets/escrow_status_cards.dart`, `lib/features/transaction/widgets/escrow_dialogs.dart`, `lib/core/routes/app_routes.dart`, `test/transaction_t14_test.dart`, `docs/ai-log/Intan.md`
- **Verifikasi Mahasiswa:** Sudah meninjau preview tampilan layar `EscrowScreen` ("Escrow & COD") di Chrome dengan `lib/app.dart` dikembalikan ke `AppRoutes.home` sebelum commit.

### 2026-12-18 | T15 - Panel Admin Escrow
- **Prompt Asli:** "Kita lanjut ke T15 di repo SWARA (branch aktif saat ini: feat/T14-escrow-cod, commit cf679d4)."
- **Tindakan Agen:**
  - Membangun Panel Admin Escrow (`T15`) pada branch `feat/T15-admin-panel` mengikuti pola `Screen – Provider – Repository`, memisahkan state admin di `TransactionProvider` dari T13/T14, serta menerapkan guard role `admin`.
  - Mengimplementasikan 3 fungsi admin sesuai `supabase/schema.sql`: putusan sengketa (`resolve_dispute` untuk `resolved_refund` / `resolved_release`), verifikasi KYC (`kyc-docs` signed URL & notifikasi), dan moderasi listing barang (`available` ↔ `hidden`), plus unit/widget test.
  - File diubah: `lib/features/transaction/models/dispute_model.dart`, `lib/features/transaction/models/admin_models.dart`, `lib/features/transaction/repositories/transaction_repository.dart`, `lib/features/transaction/providers/transaction_provider.dart`, `lib/features/transaction/screens/admin_panel_screen.dart`, `lib/features/transaction/widgets/admin_dispute_card.dart`, `lib/features/transaction/widgets/admin_review_cards.dart`, `lib/features/transaction/widgets/admin_dialogs.dart`, `lib/core/routes/app_routes.dart`, `test/transaction_t15_test.dart`, `docs/ai-log/Intan.md`
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah cek di HP/Chrome & memahami alur Screen -> Provider -> Repository]
