import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/features/communication/models/notification_model.dart';
import 'package:swara/features/communication/repositories/local_notification_service.dart';
import 'package:swara/features/communication/repositories/notification_repository.dart';

/// Provider state management untuk Pusat Notifikasi & Notifikasi Lokal (T18).
///
/// Mengelola daftar notifikasi dari `public.notifications` (atau Mode Preview
/// saat belum login), filter per tipe (`NotificationType`), penghitung
/// `unreadCount`, aksi tandai terbaca, serta subscription Supabase Realtime
/// yang otomatis memicu `LocalNotificationService.showNotification(...)`.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider({
    NotificationRepository? repository,
    LocalNotificationService? localNotificationService,
  }) : _repository = repository ?? NotificationRepository(),
       _localNotificationService =
           localNotificationService ?? LocalNotificationService();

  final NotificationRepository _repository;
  final LocalNotificationService _localNotificationService;

  List<NotificationModel> _notifications = [];
  String _selectedType = NotificationType.all;
  bool _isLoading = false;
  String? _errorMessage;
  bool _isPreviewMode = false;

  StreamSubscription<List<NotificationModel>>? _realtimeSubscription;
  final Set<String> _knownNotificationIds = <String>{};
  bool _hasSeededKnownIds = false;
  bool _isDisposed = false;

  // ---------------------------------------------------------------------------
  // GETTERS
  // ---------------------------------------------------------------------------

  bool get isAuthenticated => _repository.isAuthenticated;

  /// Mode Preview hanya boleh aktif ketika sesi login Supabase belum tersedia.
  bool get isPreviewMode => _isPreviewMode && !_repository.isAuthenticated;

  List<NotificationModel> get notifications =>
      List.unmodifiable(_notifications);

  String get selectedType => _selectedType;

  /// Daftar notifikasi sesuai filter kategori `NotificationType` yang dipilih.
  List<NotificationModel> get filteredNotifications {
    if (_selectedType == NotificationType.all) {
      return List.unmodifiable(_notifications);
    }
    return List.unmodifiable(
      _notifications.where((item) => item.type == _selectedType),
    );
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isEmpty => filteredNotifications.isEmpty;

  /// Jumlah seluruh notifikasi yang belum dibaca (`isRead == false`).
  int get unreadCount =>
      _notifications.where((item) => item.isUnread).length;

  bool get hasUnread => unreadCount > 0;

  bool get isNativeLocalNotificationSupported =>
      _localNotificationService.isNativePlatformSupported;

  // ---------------------------------------------------------------------------
  // INISIALISASI, MUAT DATA & SUPABASE REALTIME
  // ---------------------------------------------------------------------------

  /// Menginisialisasi service notifikasi lokal secara aman, memuat daftar
  /// notifikasi, dan menyalakan listener Supabase Realtime jika sudah login.
  Future<void> initializeAndLoad({bool showLoading = true}) async {
    await _localNotificationService.initialize();
    await loadNotifications(showLoading: showLoading);
  }

  /// Memuat daftar notifikasi dari Supabase (saat login) atau dari store lokal
  /// (saat Mode Preview aktif).
  Future<void> loadNotifications({bool showLoading = true}) async {
    if (showLoading) {
      _isLoading = true;
      _errorMessage = null;
      _safeNotify();
    } else {
      _errorMessage = null;
    }

    if (_repository.isAuthenticated) {
      _isPreviewMode = false;
      try {
        final fetched = await _repository.fetchNotifications();
        _notifications = _sortNewestFirst(fetched);
        _seedKnownIds(_notifications);
        _errorMessage = null;
        startRealtimeListener();
      } catch (error) {
        _errorMessage = _friendlyErrorMessage(
          error,
          fallback: 'Gagal memuat daftar notifikasi. Periksa koneksi internetmu.',
        );
      } finally {
        _isLoading = false;
        _safeNotify();
      }
      return;
    }

    await stopRealtimeListener();

    if (_isPreviewMode) {
      _notifications = _sortNewestFirst(_repository.getPreviewNotifications());
      _seedKnownIds(_notifications);
      _errorMessage = null;
      _isLoading = false;
      _safeNotify();
      return;
    }

    _notifications = [];
    _knownNotificationIds.clear();
    _hasSeededKnownIds = false;
    _errorMessage = null;
    _isLoading = false;
    _safeNotify();
  }

  /// Menyegarkan daftar notifikasi (cocok untuk `RefreshIndicator`).
  Future<void> refreshNotifications() => loadNotifications(showLoading: false);

  /// Mengaktifkan listener Supabase Realtime pada tabel `public.notifications`.
  ///
  /// Setiap baris notifikasi baru yang belum dibaca (`isUnread`) otomatis
  /// memicu `LocalNotificationService.showNotification(...)`.
  void startRealtimeListener() {
    if (!_repository.isAuthenticated || _isDisposed) return;

    // Cegah duplikasi listener jika stream sudah aktif.
    if (_realtimeSubscription != null) return;

    _realtimeSubscription = _repository.watchNotifications().listen(
      (incomingList) {
        if (_isDisposed) return;

        final sorted = _sortNewestFirst(incomingList);

        if (_hasSeededKnownIds) {
          for (final item in sorted) {
            if (item.isUnread && !_knownNotificationIds.contains(item.id)) {
              unawaited(_triggerLocalNotification(item));
            }
          }
        }

        _seedKnownIds(sorted);
        _notifications = sorted;
        _errorMessage = null;
        _safeNotify();
      },
      onError: (Object error) {
        if (_isDisposed) return;
        debugPrint('SWARA NotificationProvider realtime error: $error');
        if (_notifications.isEmpty) {
          _errorMessage = _friendlyErrorMessage(
            error,
            fallback: 'Koneksi notifikasi real-time terputus. Coba muat ulang.',
          );
          _safeNotify();
        }
      },
    );
  }

  /// Menghentikan subscription Supabase Realtime dengan bersih.
  Future<void> stopRealtimeListener() async {
    final subscription = _realtimeSubscription;
    _realtimeSubscription = null;
    if (subscription != null) {
      await subscription.cancel();
    }
  }

  // ---------------------------------------------------------------------------
  // FILTER, MODE PREVIEW & AKSI TANDAI TERBACA
  // ---------------------------------------------------------------------------

  /// Mengubah filter kategori notifikasi (`NotificationType.*`).
  void setTypeFilter(String type) {
    if (_selectedType == type) return;
    _selectedType = type;
    _safeNotify();
  }

  /// Mengaktifkan Mode Preview lokal khusus saat user belum login.
  Future<void> enablePreviewMode() async {
    if (_repository.isAuthenticated) {
      _isPreviewMode = false;
      await loadNotifications();
      return;
    }

    _isPreviewMode = true;
    await loadNotifications(showLoading: false);
  }

  /// Menonaktifkan Mode Preview lokal dan memuat ulang sesuai sesi Supabase.
  Future<void> disablePreviewMode() async {
    _isPreviewMode = false;
    _selectedType = NotificationType.all;
    await loadNotifications(showLoading: false);
  }

  /// Menandai satu notifikasi sebagai sudah dibaca.
  Future<void> markAsRead(String notificationId) async {
    final index = _notifications.indexWhere((n) => n.id == notificationId);
    if (index != -1 && _notifications[index].isUnread) {
      final updated = List<NotificationModel>.from(_notifications);
      updated[index] = updated[index].copyWith(isRead: true);
      _notifications = updated;
      _safeNotify();
    }

    if (!_repository.isAuthenticated) {
      if (_isPreviewMode) {
        _repository.markPreviewAsRead(notificationId);
      }
      return;
    }

    try {
      await _repository.markAsRead(notificationId);
    } catch (error) {
      debugPrint('SWARA NotificationProvider markAsRead error: $error');
    }
  }

  /// Menandai seluruh notifikasi milik user sebagai sudah dibaca.
  Future<void> markAllAsRead() async {
    if (!hasUnread) return;

    _notifications = _notifications
        .map((n) => n.isRead ? n : n.copyWith(isRead: true))
        .toList();
    _safeNotify();

    if (!_repository.isAuthenticated) {
      if (_isPreviewMode) {
        _repository.markAllPreviewAsRead();
      }
      return;
    }

    try {
      await _repository.markAllAsRead();
    } catch (error) {
      debugPrint('SWARA NotificationProvider markAllAsRead error: $error');
    }
  }

  /// Menandai seluruh notifikasi chat terkait `offerId` sebagai sudah dibaca
  /// agar sinkron ketika user membuka atau membalas pesan di `ChatRoomScreen`.
  Future<void> markRelatedOfferAsRead(String offerId) async {
    var changed = false;
    final updated = _notifications.map((n) {
      if (n.type == NotificationType.chat &&
          n.relatedId == offerId &&
          n.isUnread) {
        changed = true;
        return n.copyWith(isRead: true);
      }
      return n;
    }).toList();

    if (changed) {
      _notifications = updated;
      _safeNotify();
    }

    if (!_repository.isAuthenticated) {
      if (_isPreviewMode) {
        _repository.markPreviewRelatedOfferAsRead(offerId);
      }
      return;
    }

    try {
      await _repository.markByRelatedOfferAsRead(offerId);
    } catch (error) {
      debugPrint(
        'SWARA NotificationProvider markRelatedOfferAsRead error: $error',
      );
    }
  }

  /// Mensimulasikan masuknya 1 notifikasi baru pada Mode Preview dan memicu
  /// `LocalNotificationService.showNotification(...)` secara aman.
  Future<NotificationModel?> simulatePreviewNotification() async {
    if (_repository.isAuthenticated) return null;

    if (!_isPreviewMode) {
      _isPreviewMode = true;
    }

    final created = _repository.addPreviewSimulatedNotification();
    _notifications = _sortNewestFirst(_repository.getPreviewNotifications());
    _knownNotificationIds.add(created.id);
    _hasSeededKnownIds = true;
    _safeNotify();

    await _triggerLocalNotification(created);
    return created;
  }

  /// Membersihkan seluruh state & memutus listener Realtime saat user logout
  /// agar akun berikutnya tidak mewarisi notifikasi/subscription akun lama.
  Future<void> resetSessionState() async {
    await stopRealtimeListener();
    _notifications = [];
    _isLoading = false;
    _errorMessage = null;
    _selectedType = NotificationType.all;
    _isPreviewMode = false;
    _knownNotificationIds.clear();
    _hasSeededKnownIds = false;
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // HELPER INTERNAL
  // ---------------------------------------------------------------------------

  Future<void> _triggerLocalNotification(NotificationModel item) async {
    final notificationId = item.id.hashCode & 0x7fffffff;
    await _localNotificationService.showNotification(
      id: notificationId,
      title: item.title,
      body: item.body,
      payload: item.relatedId ?? item.id,
    );
  }

  void _seedKnownIds(List<NotificationModel> items) {
    for (final item in items) {
      _knownNotificationIds.add(item.id);
    }
    _hasSeededKnownIds = true;
  }

  List<NotificationModel> _sortNewestFirst(List<NotificationModel> source) {
    final copy = List<NotificationModel>.from(source);
    copy.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return copy;
  }

  String _friendlyErrorMessage(Object error, {required String fallback}) {
    if (error is PostgrestException && error.message.isNotEmpty) {
      return 'Gagal terhubung ke server SWARA: ${error.message}';
    }
    if (error is AuthException) {
      return 'Sesi login tidak valid. Silakan login kembali.';
    }
    if (error is StateError) {
      return error.message;
    }
    return fallback;
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    final subscription = _realtimeSubscription;
    _realtimeSubscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }
}
