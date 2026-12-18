# AI-Log — Putu Indra Mahardika (NIM: 2415051003)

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

### 2026-12-16 | T17 - Real-Time Voice Call (WebRTC + Supabase Realtime Broadcast) & Log Panggilan
- **Prompt Asli:** "Halo, saya Putu Indra Mahardika (Indra), PIC modul komunikasi proyek SWARA di branch feat/T17. Untuk T17, kita akan membangun fitur Real-Time Voice Call (panggilan suara sungguhan antarperangkat) berbasis WebRTC + Supabase Realtime Signaling, menggantikan simulasi telepon biasa, dengan tetap mencatat riwayat panggilan ('call_log') ke tabel public.messages... Silakan langsung eksekusi Tahap 1... Lanjutkan ke Tahap 2 T17... Lanjutkan ke Tahap 3 T17... Lanjutkan ke Tahap 4 T17 (Integrasi, Uji, & Log): 1. Daftarkan ChangeNotifierProvider<CallProvider> di lib/app.dart dan sambungkan rute AppRoutes.mockCall ke VoiceCallScreen()... 2. Buat unit & widget test di test/communication_t17_test.dart... 3. Jalankan flutter analyze --no-pub dan flutter test --no-pub... 4. Perbarui status T17 di docs/TASKS.md menjadi DONE dan tambahkan entri sesi T17 (append) di docs/ai-log/Indra.md atas nama Putu Indra Mahardika (NIM 2415051003)."
- **Tindakan Agen:**
  - Menambahkan `flutter_webrtc` & `permission_handler` di `pubspec.yaml`, izin mikrofon Android/iOS (`AndroidManifest.xml` & `Info.plist`), serta membangun `call_signal_model.dart` dan `call_repository.dart` (STUN Google publik + Supabase Realtime Broadcast Channel `call:<offer_id>`).
  - Membangun `CallProvider` untuk state panggilan (`CallStatus`), timer durasi `MM:SS`, kontrol mute/speakerphone, fallback izin mikrofon & Mode Preview, serta penyimpanan otomatis `message_type: 'call_log'` ke `public.messages`.
  - Membangun UI anti-slop `IncomingCallBanner` & `VoiceCallScreen`, menghubungkan tombol telepon di `ChatRoomScreen`, mendaftarkan `CallProvider` di `lib/app.dart` dan rute `AppRoutes.mockCall` di `app_routes.dart`, serta menulis tes di `test/communication_t17_test.dart`.
  - File diubah/dibuat: `pubspec.yaml`, `AndroidManifest.xml`, `Info.plist`, `lib/features/communication/` (`call_signal_model.dart`, `call_repository.dart`, `call_provider.dart`, `incoming_call_banner.dart`, `voice_call_screen.dart`, `chat_room_screen.dart`), `lib/app.dart`, `lib/core/routes/app_routes.dart`, `test/communication_t17_test.dart`, `docs/TASKS.md`, `docs/ai-log/Indra.md`.
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji VoiceCallScreen (Mode Preview & uji WebRTC 2 perangkat/izin mikrofon) serta memahami alur VoiceCallScreen -> CallProvider -> CallRepository]

### 2026-12-16 | T18 - Pusat Notifikasi & Local Notifications (`flutter_local_notifications`)
- **Prompt Asli:** "Halo, saya Putu Indra Mahardika (Indra), PIC modul komunikasi proyek SWARA di branch feat/T18. Sesi ini khusus untuk mengerjakan tugas terakhir saya: T18 (Pusat Notifikasi & Local Notifications)... Silakan langsung eksekusi Tahap 1... lanjutkan ke Tahap 2... Lanjutkan ke Tahap 3 T18... Lanjutkan ke Tahap 4 T18 (Integrasi, Uji, & Log): 1. Daftarkan ChangeNotifierProvider<NotificationProvider> di lib/app.dart dan sambungkan rute AppRoutes.notifications ke NotificationsScreen()... 2. Buat unit & widget test di test/communication_t18_test.dart... 3. Jalankan flutter analyze --no-pub dan flutter test --no-pub... 4. Perbarui status T18 di docs/TASKS.md menjadi DONE dan tambahkan entri sesi T18 (append) di docs/ai-log/Indra.md atas nama Putu Indra Mahardika (NIM 2415051003)."
- **Tindakan Agen:**
  - Membangun lapisan data T18 (`NotificationModel`, `LocalNotificationService` berbasis `flutter_local_notifications` v23 dengan fallback aman Web/Chrome & test, serta `NotificationRepository` untuk query/Realtime `public.notifications` & Mode Preview 6 kategori).
  - Membangun `NotificationProvider` dengan filter kategori, penghitung `unreadCount`, listener Supabase Realtime pemanggil `showNotification`, aksi `markAsRead`/`markAllAsRead`/`markRelatedOfferAsRead`, serta `simulatePreviewNotification()`.
  - Membangun UI anti-slop `NotificationTile` & `NotificationsScreen`, menyinkronkan badge angka lonceng di `ChatListScreen` & `ChatRoomScreen`, mendaftarkan provider & route `AppRoutes.notifications`, serta menambahkan unit/widget test di `test/communication_t18_test.dart`.
  - File diubah/dibuat: `lib/features/communication/` (`notification_model.dart`, `local_notification_service.dart`, `notification_repository.dart`, `notification_provider.dart`, `notification_tile.dart`, `notifications_screen.dart`, `chat_list_screen.dart`, `chat_room_screen.dart`), `lib/app.dart`, `lib/core/routes/app_routes.dart`, `test/communication_t18_test.dart`, `docs/TASKS.md`, `docs/ai-log/Indra.md`.
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji Pusat Notifikasi, filter kategori, Tandai Semua, simulasi notifikasi lokal, & sinkronisasi badge lonceng di HP/Emulator]

### 2026-12-19 | T17 - Perbaikan Audio WebRTC (Audio Routing, Remote Track, Antrean ICE & STUN/TURN)
- **Prompt Asli:** "Halo, saya Putu Indra Mahardika (Indra), PIC modul komunikasi proyek SWARA. Saat pengujian panggilan suara sungguhan (T17) di dua HP Android (jaringan 4G dan izin Mikrofon sudah berstatus Diizinkan), panggilan berhasil diterima dan tersambung, tetapi lawan bicara tidak mendengar suara satu sama lain. Tolong periksa dan perbaiki file `lib/features/communication/repositories/call_repository.dart` dan `lib/features/communication/providers/call_provider.dart`..."
- **Tindakan Agen:**
  - Memperbaiki bug penghapusan antrean `_pendingRemoteCandidates` pada `acceptIncomingOffer()` (kandidat ICE pemanggil yang datang saat dering kini dipertahankan) dan memastikan local/remote audio track (`onTrack` + fallback `onAddStream`) selalu diaktifkan (`enabled = true`).
  - Memanggil `applyConnectedAudioRouting()` (mute, remote audio track, & `Helper.setSpeakerphoneOn`) secara eksplisit saat status masuk `connected` di `CallProvider` serta menambahkan log diagnostik `debugPrint` untuk `onConnectionState`, `onIceConnectionState`, `onTrack`, dan `ice_candidate`.
  - Menambahkan STUN cadangan (`stun:stun1.l.google.com:19302`) dan dukungan opsional TURN server via `.env` (`TURN_URL`, `TURN_USERNAME`, `TURN_CREDENTIAL`) + template di `.env.example` serta unit test konfigurasi ICE.
  - File diubah: `lib/features/communication/repositories/call_repository.dart`, `lib/features/communication/providers/call_provider.dart`, `.env.example`, `test/communication_t17_test.dart`, `docs/ai-log/Indra.md`.
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji ulang panggilan suara 2 HP Android (Wi-Fi/4G) & mengecek log diagnostik `SWARA WebRTC:` di konsol]
