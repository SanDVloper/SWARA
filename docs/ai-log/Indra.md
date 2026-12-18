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

### 2026-12-19 | T19 - Perbaikan Konfigurasi Gradle & Build APK Release Android
- **Prompt Asli:** "build aplikasinya ya"
- **Tindakan Agen:**
  - Memperbaiki kegagalan build `assembleRelease` akibat OOM JVM (`-Xmx8G` di RAM 7 GB) dengan menyetel `-Xmx2G -XX:MaxMetaspaceSize=768m` dan `org.gradle.workers.max=2` di `android/gradle.properties`.
  - Memperbarui `compileSdk = 37` dan mengaktifkan `isCoreLibraryDesugaringEnabled = true` (`desugar_jdk_libs:2.1.4`) di `android/app/build.gradle.kts` untuk kompatibilitas `flutter_local_notifications` & `permission_handler_android`.
  - Berhasil membangun APK Release (`build/app/outputs/flutter-apk/app-release.apk`, 91.8 MB).
  - File diubah: `android/gradle.properties`, `android/app/build.gradle.kts`, `docs/ai-log/Indra.md`.
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah menginstal `app-release.apk` di HP Android fisik dan memastikan aplikasi berjalan normal]

### 2026-12-19 | T17 - Diagnosa & Perbaikan Error "Panggilan Gagal" saat Penerima Menekan Terima
- **Prompt Asli:** "Halo, saya Putu Indra Mahardika (Indra), PIC modul komunikasi proyek SWARA (T17). Saat pengujian di dua HP Android (jaringan 4G, izin Mikrofon sudah Diizinkan), ketika penerima menekan Terima, layar VoiceCallScreen langsung menampilkan error: 'Panggilan Gagal' -> 'Akses Mikrofon / Koneksi Diperlukan: Gagal menyambungkan panggilan suara. Coba terima kembali beberapa saat lagi.' Tolong diagnosa dan perbaiki..."
- **Tindakan Agen:**
  - Mengembalikan `_audioConstraints` ke `{'audio': true, 'video': false}` yang kompatibel penuh dengan `flutter_webrtc` Android, menambahkan `CallStepException` + `debugPrint` stack trace penuh agar error asli (`getUserMedia`, `setRemoteDescription`, `sdp_offer_empty`, `channel_not_subscribed`) tampil jelas di UI & log.
  - Melacak status `_isChannelSubscribed` di `CallRepository` dan memastikan `joinSignalChannel(..., throwOnFailure: true)` sudah berstatus `subscribed` sebelum `acceptIncomingOffer()` mengirim `call_answer` / `ice_candidate`, serta mempertahankan `_incomingOffer` saat retry.
  - Memisahkan judul & ikon fallback di `VoiceCallScreen`: `'Izin Mikrofon Diperlukan'` (bila izin ditolak) vs `'Koneksi Panggilan Gagal'` (bila izin sudah granted namun koneksi/signaling gagal), ditambah unit test.
  - File diubah: `call_repository.dart`, `call_provider.dart`, `voice_call_screen.dart`, `test/communication_t17_test.dart`, `docs/ai-log/Indra.md`.
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji terima panggilan ulang di 2 HP Android dan mengecek status/detail error di layar & konsol]

### 2026-12-19 | T17 - Perbaikan Konflik Key `payload['type']` Supabase Broadcast pada SDP Offer/Answer
- **Prompt Asli:** "Halo, saya Putu Indra Mahardika (Indra), PIC modul komunikasi proyek SWARA (T17). Berkat pesan error diagnostik yang baru ditambahkan, penyebab pasti error sudah muncul di layar saat menguji panggilan (terutama di Web/Chrome): 'Gagal memasang SDP Offer lawan bicara (TypeError: Failed to execute setRemoteDescription on RTCPeerConnection: Failed to read the type property from RTCSessionDescriptionInit).' Tolong periksa dan perbaiki serialisasi/deserialisasi SDP Offer & Answer..."
- **Tindakan Agen:**
  - Menemukan akar masalah di `realtime_client` (`realtime_channel.dart:792`) yang menimpa `payload['type'] = 'broadcast'` saat `sendBroadcastMessage()`, sehingga nilai `'broadcast'` masuk ke `RTCSessionDescription` dan ditolak WebRTC (`RTCSdpType` hanya menerima `'offer'`/`'answer'`).
  - Mengganti key payload SDP dari `'type'` menjadi `'sdp_type'`, menambahkan normalisasi `IncomingCallOffer.normalizeSdpType()`, memaksa `'offer'` pada `acceptIncomingOffer()` & `'answer'` pada `handleRemoteAnswer()` dengan urutan `RTCSessionDescription(sdp, type)`, serta validasi + `debugPrint` payload.
  - Menambahkan unit test ketahanan deserialisasi terhadap `payload['type'] == 'broadcast'` dan memverifikasi `flutter analyze` & `flutter test`.
  - File diubah: `call_signal_model.dart`, `call_repository.dart`, `call_provider.dart`, `test/communication_t17_test.dart`, `docs/ai-log/Indra.md`.
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji ulang panggilan suara Web/Chrome <-> Android & Android <-> Android]

### 2026-12-19 | T17 - Perbaikan Remote Audio Playback & Izin Mikrofon Web/Chrome
- **Prompt Asli:** "perbaiki"
- **Tindakan Agen:**
  - Menambahkan `_webRemoteAudioRenderer` (`RTCVideoRenderer`) khusus `kIsWeb` di `CallRepository` (beserta fallback `_attachTrackAsRemoteStream` bila `event.streams` kosong & pembersihan pada `closePeerConnection()`) agar browser Chrome membuat elemen `<audio autoplay>` dan memutar suara lawan bicara.
  - Melewati `permission_handler` saat `kIsWeb` pada `ensureMicrophonePermission()` agar izin mikrofon ditangani langsung oleh popup native browser `getUserMedia()`.
  - Memverifikasi `flutter analyze` & `flutter test` lulus tanpa error.
  - File diubah: `lib/features/communication/repositories/call_repository.dart`, `docs/ai-log/Indra.md`.
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah uji panggilan suara 2 arah Chrome <-> Android & Android <-> Android]

### 2026-12-19 | T16 - Fitur Arsip/Hapus Chat (Long Press), Riwayat Pembelian & Indikator COD Selesai
- **Prompt Asli:** "Halo, saya Putu Indra Mahardika (Indra), PIC modul komunikasi proyek SWARA (T16–T18). Masalah WebRTC audio (T17) sudah beres setelah pemasangan TURN server. Sekarang tolong tambahkan 3 fitur baru pada modul chat (`lib/features/communication/`) agar bisa langsung diuji: 1. Aksi Arsip & Hapus Chat dengan Tekan Lama (Long Press)... 2. Ikon Keranjang Riwayat Pembelian di Header Tampilan Chat... 3. Indikator Status 'COD Selesai' di Dalam Ruang Chat... 4. Verifikasi & Build Aplikasi (`flutter build apk --debug`)..."
- **Tindakan Agen:**
  - Menambahkan penyimpanan flag arsip & soft-delete lokal (`SharedPreferences` per user, tanpa mengubah skema SQL), `watchOfferStatus()` Realtime, serta `confirmCodCompleted()` di `CommunicationRepository` & `CommunicationProvider`.
  - Menambahkan `onLongPress` Bottom Sheet (Arsipkan/Buka Arsip + Hapus Chat dengan konfirmasi), tab chip `Utama`/`Arsip`, dan ikon keranjang `Icons.shopping_bag_rounded` → modal `PurchaseHistorySheet` di `ChatListScreen`.
  - Menambahkan `CodStatusBanner` (`Menunggu COD` + aksi `Selesai COD` → banner hijau `COD Selesai` dengan `Icons.check_circle_rounded`) di `ChatRoomScreen`, widget test baru, serta build APK debug.
  - File diubah/dibuat: `chat_thread_model.dart`, `communication_repository.dart`, `communication_provider.dart`, `chat_list_screen.dart`, `chat_room_screen.dart`, `offer_context_card.dart`, `purchase_history_sheet.dart`, `cod_status_banner.dart`, `test/communication_t16_test.dart`, `docs/ai-log/Indra.md`.
- **Verifikasi Mahasiswa:** [Diisi mahasiswa setelah menginstal `app-debug.apk` di HP Android dan menguji Long Press Arsip/Hapus, Riwayat Pembelian, & COD Selesai]
