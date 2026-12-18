import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/features/communication/models/notification_model.dart';
import 'package:swara/features/communication/repositories/communication_repository.dart';

/// Repository Pusat Notifikasi (T18): satu-satunya lapisan yang mengakses tabel
/// `public.notifications` (query, Supabase Realtime stream, update `is_read`)
/// serta menyediakan data simulasi lokal khusus Mode Preview saat belum login.
class NotificationRepository {
  NotificationRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  SupabaseClient get _client => _overrideClient ?? SupabaseConfig.client;

  /// Mengambil ID user Supabase yang sedang login, atau `null` jika belum login.
  String? get currentUserId {
    if (_overrideClient != null) {
      return _overrideClient.auth.currentUser?.id;
    }
    if (!SupabaseConfig.isConfigured) return null;
    return SupabaseConfig.client.auth.currentUser?.id;
  }

  /// Bernilai `true` apabila sesi login Supabase aktif.
  bool get isAuthenticated => currentUserId != null;

  // ---------------------------------------------------------------------------
  // A. ALUR UTAMA SUPABASE (`public.notifications` + REALTIME)
  // ---------------------------------------------------------------------------

  /// Mengambil seluruh notifikasi milik user yang sedang login (terbaru di atas).
  Future<List<NotificationModel>> fetchNotifications() async {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError('Pengguna belum login.');
    }

    final rows = await _client
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(
      rows,
    ).map(NotificationModel.fromJson).toList();
  }

  /// Berlangganan pembaruan tabel `public.notifications` secara real-time
  /// untuk user yang sedang login.
  Stream<List<NotificationModel>> watchNotifications() {
    final userId = currentUserId;
    if (userId == null) {
      return const Stream.empty();
    }

    return _client
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .map(
          (rows) => rows.map(NotificationModel.fromJson).toList(),
        );
  }

  /// Menandai satu notifikasi sebagai sudah dibaca (`is_read = true`).
  Future<void> markAsRead(String notificationId) async {
    final userId = currentUserId;
    if (userId == null) return;

    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId)
        .eq('user_id', userId);
  }

  /// Menandai seluruh notifikasi belum dibaca milik user sebagai sudah dibaca.
  Future<void> markAllAsRead() async {
    final userId = currentUserId;
    if (userId == null) return;

    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  /// Menandai seluruh notifikasi bertipe `'chat'` untuk `offerId` tertentu sebagai
  /// sudah dibaca agar tersinkronisasi saat user membuka/membalas ruang chat.
  Future<void> markByRelatedOfferAsRead(String offerId) async {
    final userId = currentUserId;
    if (userId == null) return;

    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('type', NotificationType.chat)
        .eq('related_id', offerId)
        .eq('is_read', false);
  }

  // ---------------------------------------------------------------------------
  // B. MODE PREVIEW LOKAL (HANYA AKTIF KETIKA SESI LOGIN BELUM TERSEDIA)
  // ---------------------------------------------------------------------------

  List<NotificationModel>? _previewNotifications;
  int _previewSimCounter = 0;

  void _ensurePreviewData() {
    if (_previewNotifications != null) return;

    final now = DateTime.now();
    const previewUid = CommunicationRepository.previewUserId;

    // 2 notifikasi chat belum dibaca tersinkron dengan 2 thread unread di Mode Preview T16,
    // ditambah contoh notifikasi status Escrow, Reserved, Offer, dan KYC.
    _previewNotifications = [
      NotificationModel(
        id: 'prev-notif-1',
        userId: previewUid,
        title: 'Pesan Baru dari Ayu Pratiwi',
        body:
            'Oke deal ya! Jaminan Escrow sudah masuk, besok pagi saya kirim via ekspedisi.',
        type: NotificationType.chat,
        relatedId: 'preview-offer-1',
        isRead: false,
        createdAt: now.subtract(const Duration(minutes: 12)),
      ),
      NotificationModel(
        id: 'prev-notif-2',
        userId: previewUid,
        title: 'Pesan Baru dari Bagus Mahendra',
        body:
            'Keychron K2 switch-nya masih mulus semua, box dan kabel lengkap. Boleh cek dulu detail survey-nya.',
        type: NotificationType.chat,
        relatedId: 'preview-offer-2',
        isRead: false,
        createdAt: now.subtract(const Duration(hours: 3, minutes: 20)),
      ),
      NotificationModel(
        id: 'prev-notif-3',
        userId: previewUid,
        title: 'Dana Jaminan Escrow Terkunci',
        body:
            'Kedua pihak telah menyetor jaminan Escrow untuk barter Jaket Denim Vintage ↔ Sneakers Canvas Putih.',
        type: NotificationType.escrow,
        relatedId: 'preview-offer-1',
        isRead: true,
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      NotificationModel(
        id: 'prev-notif-4',
        userId: previewUid,
        title: 'Barang Sudah Reserved',
        body:
            'Meja Belajar Kayu Lipat kini berstatus reserved untuk transaksi COD di area Kampus Tengah Undiksha.',
        type: NotificationType.reserved,
        relatedId: 'preview-offer-3',
        isRead: true,
        createdAt: now.subtract(const Duration(hours: 9)),
      ),
      NotificationModel(
        id: 'prev-notif-5',
        userId: previewUid,
        title: 'Penawaran Tukar Tambah Terkirim',
        body:
            'Pengajuan Tukar Tambah Keychron K2 Wireless (+ Rp 300.000) menunggu persetujuan pemilik.',
        type: NotificationType.offer,
        relatedId: 'preview-offer-2',
        isRead: true,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      NotificationModel(
        id: 'prev-notif-6',
        userId: previewUid,
        title: 'Verifikasi KYC Disetujui',
        body:
            'Identitas akun SWARA milikmu telah terverifikasi. Kamu dapat bertransaksi Barter, Tukar Tambah, dan Escrow.',
        type: NotificationType.kyc,
        relatedId: null,
        isRead: true,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ];
  }

  /// Mengambil daftar notifikasi simulasi lokal pada Mode Preview.
  List<NotificationModel> getPreviewNotifications() {
    _ensurePreviewData();
    final copy = List<NotificationModel>.from(_previewNotifications!);
    copy.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return copy;
  }

  /// Menandai satu notifikasi Mode Preview sebagai sudah dibaca.
  void markPreviewAsRead(String notificationId) {
    _ensurePreviewData();
    final index = _previewNotifications!.indexWhere(
      (n) => n.id == notificationId,
    );
    if (index != -1 && !_previewNotifications![index].isRead) {
      _previewNotifications![index] = _previewNotifications![index].copyWith(
        isRead: true,
      );
    }
  }

  /// Menandai seluruh notifikasi Mode Preview sebagai sudah dibaca.
  void markAllPreviewAsRead() {
    _ensurePreviewData();
    _previewNotifications = _previewNotifications!
        .map((n) => n.isRead ? n : n.copyWith(isRead: true))
        .toList();
  }

  /// Menandai notifikasi chat terkait `offerId` di Mode Preview sebagai terbaca.
  void markPreviewRelatedOfferAsRead(String offerId) {
    _ensurePreviewData();
    _previewNotifications = _previewNotifications!
        .map(
          (n) => (n.type == NotificationType.chat && n.relatedId == offerId)
              ? n.copyWith(isRead: true)
              : n,
        )
        .toList();
  }

  /// Menambahkan satu notifikasi simulasi baru (belum dibaca) di Mode Preview
  /// agar fitur notifikasi masuk & badge unread dapat diuji secara langsung.
  NotificationModel addPreviewSimulatedNotification() {
    _ensurePreviewData();
    _previewSimCounter++;

    final templates = [
      (
        title: 'Status Escrow Diperbarui',
        body:
            'Resi pengiriman barter Jaket Denim Vintage telah diverifikasi. Tenggat auto-complete 3×24 jam dimulai.',
        type: NotificationType.escrow,
        relatedId: 'preview-offer-1',
      ),
      (
        title: 'Barang Target Reserved',
        body:
            'Salah satu barang pada penawaran gandamu telah berstatus reserved untuk penawaran lain.',
        type: NotificationType.reserved,
        relatedId: 'preview-offer-2',
      ),
      (
        title: 'Pesan Baru dari Ayu Pratiwi',
        body: 'Resi pengiriman sudah saya kirim lewat chat ya, silakan dicek.',
        type: NotificationType.chat,
        relatedId: 'preview-offer-1',
      ),
    ];

    final picked = templates[(_previewSimCounter - 1) % templates.length];
    final created = NotificationModel(
      id: 'prev-notif-sim-${DateTime.now().microsecondsSinceEpoch}',
      userId: CommunicationRepository.previewUserId,
      title: picked.title,
      body: picked.body,
      type: picked.type,
      relatedId: picked.relatedId,
      isRead: false,
      createdAt: DateTime.now(),
    );

    _previewNotifications!.insert(0, created);
    return created;
  }
}
