# AI-Log — Putu Indra Mahardika (NIM: [Lengkapi])

> **Modul:** Chat Realtime, Simulasi Telepon & Pusat Notifikasi (`lib/features/communication/`) | **Task:** `T16`–`T18`

---

<!-- Tambahkan entri baru di bawah garis ini (append, jangan hapus catatan lama) -->

### 2026-12-14 | T16 - Daftar Chat & Room Chat Realtime (Modul Komunikasi)
- **Prompt Asli:** "Halo, saya Putu Indra Mahardika (Indra), anggota tim pengembang proyek SWARA yang bertanggung jawab penuh atas modul vertikal T16... Silakan langsung eksekusi Tahap 1 (Model & Repository)... lanjutkan ke Tahap 2: Provider... Lanjutkan ke Tahap 3: UI (Widgets & Screens)... lanjutkan juga ke Tahap 4: daftarkan ChangeNotifierProvider<CommunicationProvider> di lib/app.dart, pasang ChatListScreen() ke parameter chatTab pada MainShell, daftarkan rute AppRoutes.chatRoom di lib/core/routes/app_routes.dart, serta catat progres di docs/TASKS.md dan docs/ai-log/ atas nama Putu Indra Mahardika."
- **Tindakan Agen:**
  - Membangun lapisan data T16 (`MessageModel`, `ChatThreadModel`, `CommunicationRepository`) dengan alur utama Supabase (`offers`, `items`, view privasi `public_profiles`, `messages` + Realtime `.stream()`, `notifications`) serta Mode Preview lokal khusus saat `currentUser == null`.
  - Membangun `CommunicationProvider` dengan manajemen state loading/empty/error/sending, filter pencarian lokal, validasi input Bahasa Indonesia, dan siklus hidup Realtime subscription yang aman saat berpindah room/dispose.
  - Membangun UI anti-slop sesuai `DESIGN_SYSTEM.md` (`OfferContextCard`, `MessageBubble` untuk `text`/`offer_card`/`call_log`, `ChatListScreen`, `ChatRoomScreen`), mendaftarkan provider & route, serta memverifikasi `flutter analyze` & `flutter test`.
  - File diubah/dibuat: `lib/features/communication/` (models, repositories, providers, widgets, screens), `lib/app.dart`, `lib/core/routes/app_routes.dart`, `test/communication_t16_test.dart`, `docs/TASKS.md`, `docs/ai-log/Indra.md`.
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji di HP/Emulator (termasuk Mode Preview & kirim pesan) serta memahami alur UI -> Provider -> Repository]

### 2026-12-14 | T16 - Penyempurnaan Badge Angka Notifikasi Belum Dibaca pada Lonceng Chat
- **Prompt Asli:** "Tambahkan penyempurnaan kecil pada T16 berdasarkan masukan tim: 1. Pada CommunicationProvider dan ChatListScreen, tampilkan badge angka merah pada ikon lonceng (Icons.notifications_rounded) di AppBar yang menghitung jumlah thread/notifikasi belum dibaca (termasuk simulasi di Mode Preview Chat). 2. Ketika user membuka ruang chat (openChatRoom) atau membalas pesan pada thread tersebut, tandai status belum dibacanya sebagai sudah terbaca sehingga angka badge pada ikon lonceng otomatis berkurang dan hilang (0) jika semuanya sudah dibaca/dibalas. 3. Jalankan flutter analyze dan flutter test setelah selesai."
- **Tindakan Agen:**
  - Menambahkan field `unreadCount` di `ChatThreadModel`, query notifikasi chat belum dibaca (`is_read = false`) & `markThreadNotificationsAsRead()` di `CommunicationRepository` beserta simulasi unread di Mode Preview.
  - Menambahkan getter `unreadNotificationCount` serta `markThreadAsRead()` di `CommunicationProvider` yang otomatis dipanggil saat `openChatRoom()` dan `sendMessage()`.
  - Menampilkan badge angka merah (`AppColors.error` / `AppColors.surface`) pada ikon lonceng AppBar (`ChatListScreen` & `ChatRoomScreen`) serta kartu thread yang otomatis hilang saat `0`, ditambah uji unit & widget.
  - File diubah: `chat_thread_model.dart`, `communication_repository.dart`, `communication_provider.dart`, `chat_list_screen.dart`, `chat_room_screen.dart`, `test/communication_t16_test.dart`, `docs/ai-log/Indra.md`.
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah cek badge angka lonceng berkurang & hilang saat chat dibuka/dibalas di HP/Emulator]
