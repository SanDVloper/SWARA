import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';
import 'package:swara/features/communication/models/message_model.dart';
import 'package:swara/features/communication/repositories/communication_repository.dart';

/// Provider state management untuk modul Komunikasi (T16):
/// mengelola daftar percakapan (`threads`), pesan real-time (`messages`),
/// validasi input pesan, serta Mode Preview lokal saat user belum login.
class CommunicationProvider extends ChangeNotifier {
  CommunicationProvider({CommunicationRepository? repository})
    : _repository = repository ?? CommunicationRepository();

  static const int maxMessageLength = 500;

  final CommunicationRepository _repository;

  // State daftar percakapan (ChatListScreen)
  List<ChatThreadModel> _threads = [];
  bool _isLoadingThreads = false;
  String? _threadsError;
  String _searchQuery = '';
  static const Set<String> _purchasedStatuses = {
    'accepted',
    'in_escrow',
    'shipped',
    'completed',
    'auto_completed',
  };

  static const Set<String> _finishedCleanupStatuses = {
    'completed',
    'auto_completed',
    'rejected',
    'cancelled_reserved',
    'auto_cancelled',
  };

  bool _isPreviewMode = false;
  Set<String> _archivedOfferIds = {};
  Set<String> _deletedOfferIds = {};
  Map<String, DateTime> _deletedOfferTimestamps = {};
  bool _showArchivedOnly = false;

  // State room chat aktif (ChatRoomScreen)
  String? _activeOfferId;
  ChatThreadModel? _activeThread;
  List<MessageModel> _messages = [];
  bool _isLoadingMessages = false;
  String? _messagesError;
  bool _isSending = false;
  bool _isUpdatingOfferStatus = false;
  String? _sendError;

  // Siklus hidup Supabase Realtime subscription
  StreamSubscription<List<MessageModel>>? _messagesSubscription;
  StreamSubscription<String?>? _offerStatusSubscription;
  bool _isDisposed = false;

  // ---------------------------------------------------------------------------
  // GETTERS
  // ---------------------------------------------------------------------------

  bool get isAuthenticated => _repository.isAuthenticated;

  /// Mode Preview lokal hanya boleh bernilai `true` ketika user belum login.
  bool get isPreviewMode => _isPreviewMode && !_repository.isAuthenticated;

  /// ID pengguna aktif (Supabase user ID saat login, atau preview ID saat Mode Preview).
  String? get activeUserId =>
      _repository.currentUserId ??
      (isPreviewMode ? CommunicationRepository.previewUserId : null);

  bool _isThreadDeleted(ChatThreadModel thread) {
    if (!_deletedOfferIds.contains(thread.offerId)) return false;
    final deletedAt = _deletedOfferTimestamps[thread.offerId];
    if (deletedAt != null && thread.lastMessageAt.isAfter(deletedAt)) {
      return false;
    }
    return true;
  }

  List<ChatThreadModel> get threads => List.unmodifiable(
    _threads.where((t) => !_isThreadDeleted(t)),
  );
  bool get isLoadingThreads => _isLoadingThreads;
  String? get threadsError => _threadsError;
  String get searchQuery => _searchQuery;
  bool get showArchivedOnly => _showArchivedOnly;
  bool get isUpdatingOfferStatus => _isUpdatingOfferStatus;

  /// Mengecek apakah percakapan `offerId` sedang berada di folder Arsip.
  bool isThreadArchived(String offerId) => _archivedOfferIds.contains(offerId);

  /// Jumlah percakapan aktif di daftar utama (tidak diarsipkan & tidak dihapus).
  int get activeThreadsCount => _threads
      .where(
        (t) =>
            !_isThreadDeleted(t) &&
            !_archivedOfferIds.contains(t.offerId),
      )
      .length;

  /// Jumlah percakapan di dalam folder Arsip.
  int get archivedThreadsCount => _threads
      .where(
        (t) =>
            !_isThreadDeleted(t) &&
            _archivedOfferIds.contains(t.offerId),
      )
      .length;

  /// Jumlah percakapan yang sedang disembunyikan (soft-delete lokal).
  int get deletedThreadsCount => _threads.where(_isThreadDeleted).length;

  /// Jumlah percakapan berstatus selesai/batal yang masih tampil dan bisa dibersihkan massal.
  int get finishedVisibleThreadsCount => _threads
      .where(
        (t) =>
            !_isThreadDeleted(t) &&
            _finishedCleanupStatuses.contains(t.offerStatus),
      )
      .length;

  /// Daftar percakapan yang sudah difilter berdasarkan status arsip/soft-delete
  /// serta pencarian lokal (nama lawan bicara, barang, atau kota).
  List<ChatThreadModel> get filteredThreads {
    final query = _searchQuery.trim().toLowerCase();
    final visible = _threads.where((thread) {
      if (_isThreadDeleted(thread)) return false;
      final isArchived = _archivedOfferIds.contains(thread.offerId);
      if (_showArchivedOnly != isArchived) return false;
      if (query.isEmpty) return true;

      final partner = thread.partnerName.toLowerCase();
      final targetItem = thread.targetItemTitle.toLowerCase();
      final offeredItem = (thread.offeredItemTitle ?? '').toLowerCase();
      final city = thread.partnerCity.toLowerCase();
      return partner.contains(query) ||
          targetItem.contains(query) ||
          offeredItem.contains(query) ||
          city.contains(query);
    });

    return List.unmodifiable(visible);
  }

  /// Daftar riwayat pembelian & transaksi aktif/selesai di mana user adalah
  /// pengaju/pembeli (mengabaikan penawaran pending/ditolak/batal & penawaran masuk sebagai penjual).
  List<ChatThreadModel> get purchaseHistoryThreads {
    final items = _threads
        .where(
          (t) =>
              t.isCurrentUserProposer &&
              _purchasedStatuses.contains(t.offerStatus),
        )
        .toList()
      ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    return List.unmodifiable(items);
  }

  bool get isThreadsEmpty => filteredThreads.isEmpty;

  /// Jumlah total thread/notifikasi chat yang belum dibaca untuk badge lonceng AppBar.
  int get unreadNotificationCount => _threads
      .where((t) => !_isThreadDeleted(t))
      .fold(0, (total, thread) => total + thread.unreadCount);

  bool get hasUnreadNotifications => unreadNotificationCount > 0;

  String? get activeOfferId => _activeOfferId;
  ChatThreadModel? get activeThread => _activeThread;
  List<MessageModel> get messages => List.unmodifiable(_messages);
  bool get isLoadingMessages => _isLoadingMessages;
  String? get messagesError => _messagesError;
  bool get isSending => _isSending;
  String? get sendError => _sendError;
  bool get isMessagesEmpty => _messages.isEmpty;

  // ---------------------------------------------------------------------------
  // VALIDASI INPUT PESAN (BAHASA INDONESIA)
  // ---------------------------------------------------------------------------

  /// Memvalidasi teks pesan sebelum dikirim. Dapat dipakai langsung oleh
  /// `TextFormField.validator` di UI sekaligus oleh `sendMessage`.
  String? validateMessageInput(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Pesan tidak boleh kosong.';
    }
    if (trimmed.length > maxMessageLength) {
      return 'Pesan maksimal $maxMessageLength karakter.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // DAFTAR PERCAKAPAN, PENCARIAN & MODE PREVIEW
  // ---------------------------------------------------------------------------

  /// Mengaktifkan Mode Preview lokal khusus saat sesi login belum tersedia.
  Future<void> enablePreviewMode() async {
    if (_repository.isAuthenticated) {
      _isPreviewMode = false;
      await loadThreads();
      return;
    }

    _isPreviewMode = true;
    await loadThreads();
  }

  /// Menonaktifkan Mode Preview lokal dan memuat ulang state sesuai sesi Supabase.
  Future<void> disablePreviewMode() async {
    await closeChatRoom();
    _isPreviewMode = false;
    await loadThreads();
  }

  /// Memuat daftar percakapan dari Supabase (saat login) atau dari data lokal
  /// (saat Mode Preview aktif).
  Future<void> loadThreads({bool showLoading = true}) async {
    if (showLoading) {
      _isLoadingThreads = true;
      _threadsError = null;
      _safeNotify();
    } else {
      _threadsError = null;
    }

    // Jika user sudah login di Supabase, selalu gunakan alur utama Supabase.
    if (_repository.isAuthenticated) {
      _isPreviewMode = false;
      try {
        final userId = _repository.currentUserId!;
        final flags = await _repository.loadLocalChatFlags(userId);
        if (flags != null) {
          _archivedOfferIds = flags.archivedIds;
          _deletedOfferIds = flags.deletedIds;
          _deletedOfferTimestamps = flags.deletedTimestamps;
        }

        final fetched = await _repository.fetchChatThreads();
        _threads = fetched;
        _pruneRevivedDeletedThreads(userId);
        _threadsError = null;
      } catch (error) {
        _threadsError = _friendlyErrorMessage(
          error,
          fallback: 'Gagal memuat daftar percakapan. Periksa koneksi internetmu.',
        );
      } finally {
        _isLoadingThreads = false;
        _safeNotify();
      }
      return;
    }

    // Jika belum login & Mode Preview aktif, muat data simulasi lokal langsung.
    if (_isPreviewMode) {
      _threads = _repository.getPreviewThreads();
      _threadsError = null;
      _isLoadingThreads = false;
      _safeNotify();

      // Sinkronkan flag arsip/hapus tersimpan secara non-blocking bila tersedia.
      unawaited(
        _repository
            .loadLocalChatFlags(CommunicationRepository.previewUserId)
            .then((flags) {
              if (_isDisposed || !_isPreviewMode || flags == null) return;
              if (flags.archivedIds.isEmpty && flags.deletedIds.isEmpty) return;
              _archivedOfferIds = {..._archivedOfferIds, ...flags.archivedIds};
              _deletedOfferIds = {..._deletedOfferIds, ...flags.deletedIds};
              _deletedOfferTimestamps = {
                ..._deletedOfferTimestamps,
                ...flags.deletedTimestamps,
              };
              _safeNotify();
            }),
      );
      return;
    }

    // Belum login dan Mode Preview belum diaktifkan.
    _threads = [];
    _threadsError = null;
    _isLoadingThreads = false;
    _safeNotify();
  }

  /// Menyegarkan daftar percakapan (cocok dipanggil dari `RefreshIndicator`).
  Future<void> refreshThreads() => loadThreads(showLoading: false);

  /// Berpindah antara daftar chat utama (`false`) dan folder Arsip (`true`).
  void setShowArchivedOnly(bool value) {
    if (_showArchivedOnly == value) return;
    _showArchivedOnly = value;
    _safeNotify();
  }

  /// Mengarsipkan atau membuka arsip satu percakapan secara persisten lokal.
  Future<bool> toggleArchiveThread(String offerId) async {
    final next = Set<String>.from(_archivedOfferIds);
    final nowArchived = !next.contains(offerId);
    if (nowArchived) {
      next.add(offerId);
    } else {
      next.remove(offerId);
    }
    _archivedOfferIds = next;
    _safeNotify();

    final uid = activeUserId;
    if (uid != null) {
      await _repository.saveArchivedChatIds(uid, _archivedOfferIds);
    }
    return nowArchived;
  }

  /// Menghapus/menyembunyikan percakapan secara lokal (soft-delete) tanpa
  /// menghapus baris transaksi di database Supabase. Jika ada pesan baru
  /// masuk setelah waktu hapus, chat akan otomatis muncul kembali.
  Future<void> deleteThread(String offerId) async {
    final now = DateTime.now();
    _deletedOfferIds = {..._deletedOfferIds, offerId};
    _deletedOfferTimestamps = {..._deletedOfferTimestamps, offerId: now};
    _archivedOfferIds = Set<String>.from(_archivedOfferIds)..remove(offerId);
    if (_activeOfferId == offerId) {
      await closeChatRoom();
    } else {
      _safeNotify();
    }

    final uid = activeUserId;
    if (uid != null) {
      await _repository.saveDeletedChatIds(
        uid,
        _deletedOfferIds,
        timestamps: _deletedOfferTimestamps,
      );
      await _repository.saveArchivedChatIds(uid, _archivedOfferIds);
    }
  }

  /// Menghapus massal seluruh percakapan berstatus selesai/dibatalkan agar
  /// daftar chat tidak menumpuk. Mengembalikan jumlah chat yang dibersihkan.
  Future<int> deleteFinishedThreads() async {
    final targets = _threads
        .where(
          (t) =>
              !_isThreadDeleted(t) &&
              _finishedCleanupStatuses.contains(t.offerStatus),
        )
        .map((t) => t.offerId)
        .toList();
    if (targets.isEmpty) return 0;

    final now = DateTime.now();
    final nextDeleted = Set<String>.from(_deletedOfferIds)..addAll(targets);
    final nextTimestamps = Map<String, DateTime>.from(_deletedOfferTimestamps);
    for (final id in targets) {
      nextTimestamps[id] = now;
    }
    final nextArchived = Set<String>.from(_archivedOfferIds)
      ..removeAll(targets);

    _deletedOfferIds = nextDeleted;
    _deletedOfferTimestamps = nextTimestamps;
    _archivedOfferIds = nextArchived;

    if (_activeOfferId != null && targets.contains(_activeOfferId)) {
      await closeChatRoom();
    } else {
      _safeNotify();
    }

    final uid = activeUserId;
    if (uid != null) {
      await _repository.saveDeletedChatIds(
        uid,
        _deletedOfferIds,
        timestamps: _deletedOfferTimestamps,
      );
      await _repository.saveArchivedChatIds(uid, _archivedOfferIds);
    }
    return targets.length;
  }

  /// Memulihkan semua percakapan yang sebelumnya dihapus secara lokal.
  Future<void> restoreAllDeletedThreads() async {
    if (_deletedOfferIds.isEmpty) return;
    _deletedOfferIds = {};
    _deletedOfferTimestamps = {};
    _safeNotify();

    final uid = activeUserId;
    if (uid != null) {
      await _repository.saveDeletedChatIds(
        uid,
        _deletedOfferIds,
        timestamps: _deletedOfferTimestamps,
      );
    }
  }

  void _pruneRevivedDeletedThreads(String userId) {
    final revived = <String>[];
    for (final thread in _threads) {
      if (!_deletedOfferIds.contains(thread.offerId)) continue;
      final deletedAt = _deletedOfferTimestamps[thread.offerId];
      if (deletedAt != null && thread.lastMessageAt.isAfter(deletedAt)) {
        revived.add(thread.offerId);
      }
    }
    if (revived.isEmpty) return;
    _deletedOfferIds = Set<String>.from(_deletedOfferIds)..removeAll(revived);
    _deletedOfferTimestamps = Map<String, DateTime>.from(
      _deletedOfferTimestamps,
    )..removeWhere((k, _) => revived.contains(k));
    unawaited(
      _repository.saveDeletedChatIds(
        userId,
        _deletedOfferIds,
        timestamps: _deletedOfferTimestamps,
      ),
    );
  }

  /// Membersihkan state percakapan & menutup subscription saat user logout.
  Future<void> resetSessionState() async {
    await closeChatRoom();
    _threads = [];
    _isLoadingThreads = false;
    _threadsError = null;
    _searchQuery = '';
    _isPreviewMode = false;
    _archivedOfferIds = {};
    _deletedOfferIds = {};
    _deletedOfferTimestamps = {};
    _showArchivedOnly = false;
    _safeNotify();
  }

  /// Mengubah kata kunci pencarian percakapan secara lokal.
  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _safeNotify();
  }

  /// Menghapus kata kunci pencarian percakapan.
  void clearSearch() {
    if (_searchQuery.isEmpty) return;
    _searchQuery = '';
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // ROOM CHAT REALTIME & KIRIM PESAN
  // ---------------------------------------------------------------------------

  /// Menandai status belum dibaca pada thread `offerId` sebagai sudah terbaca
  /// sehingga angka badge lonceng otomatis berkurang (dan hilang saat 0).
  Future<void> markThreadAsRead(String offerId) async {
    final index = _threads.indexWhere((t) => t.offerId == offerId);
    if (index != -1 && _threads[index].unreadCount > 0) {
      final updated = _threads[index].copyWith(unreadCount: 0);
      final updatedList = List<ChatThreadModel>.from(_threads);
      updatedList[index] = updated;
      _threads = updatedList;

      if (_activeOfferId == offerId) {
        _activeThread = updated;
      }
      _safeNotify();
    }

    if (!_repository.isAuthenticated) {
      if (_isPreviewMode) {
        _repository.markPreviewThreadAsRead(offerId);
      }
      return;
    }

    try {
      await _repository.markThreadNotificationsAsRead(offerId);
    } catch (_) {
      // Abaikan jika gagal menyinkronkan status baca agar alur chat tidak terganggu.
    }
  }

  /// Mencari percakapan yang sudah ada untuk barang [itemId] (dipakai oleh
  /// tombol Chat pada `ItemDetailScreen` agar tidak menuju ruang chat kosong).
  Future<ChatThreadModel?> findThreadForItem(String itemId) async {
    if (itemId.isEmpty) return null;
    if (_threads.isEmpty) {
      if (_repository.isAuthenticated) {
        await loadThreads(showLoading: false);
      } else if (_isPreviewMode) {
        _threads = _repository.getPreviewThreads();
      }
    }
    const preferred = {'accepted', 'in_escrow', 'shipped', 'pending'};
    for (final t in _threads) {
      if (t.targetItemId == itemId && preferred.contains(t.offerStatus)) {
        return t;
      }
    }
    for (final t in _threads) {
      if (t.targetItemId == itemId) return t;
    }
    return null;
  }

  /// Membuka room chat untuk `offerId`, memuat riwayat pesan, dan memulai
  /// subscription Supabase Realtime secara aman (membatalkan listener lama dulu).
  Future<void> openChatRoom(String offerId, {ChatThreadModel? thread}) async {
    await _cancelMessagesSubscription();

    _activeOfferId = offerId;
    _activeThread = thread ?? _findThreadByOfferId(offerId);
    _messages = [];
    _messagesError = null;
    _sendError = null;
    _isLoadingMessages = true;
    _safeNotify();

    // Tandai thread ini sebagai sudah dibaca begitu user membuka ruang chat.
    unawaited(markThreadAsRead(offerId));

    // Jalur Mode Preview lokal saat sesi login belum tersedia.
    if (!_repository.isAuthenticated) {
      if (_isPreviewMode) {
        if (_activeThread == null) {
          if (_threads.isEmpty) {
            _threads = _repository.getPreviewThreads();
          }
          _activeThread = _findThreadByOfferId(offerId);
        }
        _messages = _repository.getPreviewMessages(offerId);
        _messagesError = null;
      } else {
        _messagesError =
            'Silakan login terlebih dahulu atau aktifkan Mode Preview untuk membuka chat.';
      }
      _isLoadingMessages = false;
      _safeNotify();
      return;
    }

    // Jalur utama Supabase: pastikan metadata thread termuat (mis. saat dibuka
    // langsung dari NotificationsScreen sebelum tab Chat sempat dibuka).
    try {
      if (_activeThread == null) {
        final fetchedThreads = await _repository.fetchChatThreads();
        if (_isDisposed || _activeOfferId != offerId) return;
        _threads = fetchedThreads;
        _activeThread = _findThreadByOfferId(offerId);
      }

      final initialMessages = await _repository.fetchMessages(offerId);
      if (_isDisposed || _activeOfferId != offerId) return;

      _messages = _deduplicateAndSort(initialMessages);
      _messagesError = null;
      _isLoadingMessages = false;
      _safeNotify();

      _startRealtimeSubscription(offerId);
      _startOfferStatusSubscription(offerId);
    } catch (error) {
      if (_isDisposed || _activeOfferId != offerId) return;

      _messagesError = _friendlyErrorMessage(
        error,
        fallback: 'Gagal memuat riwayat pesan. Coba lagi beberapa saat.',
      );
      _isLoadingMessages = false;
      _safeNotify();
    }
  }

  /// Memuat ulang pesan pada room chat yang sedang aktif (untuk tombol Coba Lagi).
  Future<void> retryActiveChatRoom() async {
    final offerId = _activeOfferId;
    if (offerId == null) return;
    await openChatRoom(offerId, thread: _activeThread);
  }

  /// Menutup room chat aktif dan membersihkan listener Supabase Realtime agar
  /// tidak terjadi memory leak atau duplicate listener saat berpindah room.
  Future<void> closeChatRoom() async {
    await _cancelMessagesSubscription();
    await _cancelOfferStatusSubscription();
    _activeOfferId = null;
    _activeThread = null;
    _messages = [];
    _messagesError = null;
    _sendError = null;
    _isLoadingMessages = false;
    _isSending = false;
    _isUpdatingOfferStatus = false;
    _safeNotify();
  }

  /// Mengonfirmasi transaksi COD pada room chat aktif telah selesai (`completed`)
  /// sekaligus mencatat pesan info singkat di dalam ruang chat.
  Future<bool> confirmCodCompleted(String offerId) async {
    final target = _activeOfferId == offerId
        ? _activeThread
        : _findThreadByOfferId(offerId);
    if (target == null || !target.canConfirmCod) return false;
    if (_isUpdatingOfferStatus) return false;

    _isUpdatingOfferStatus = true;
    _sendError = null;
    _safeNotify();

    try {
      if (!_repository.isAuthenticated && _isPreviewMode) {
        _repository.markPreviewCodCompleted(offerId);
      } else {
        await _repository.confirmCodCompleted(offerId);
      }

      if (_isDisposed) return false;

      _updateThreadStatusLocally(offerId, 'completed');

      // Catat pesan singkat agar kedua pihak melihat konfirmasi COD di riwayat chat.
      await sendMessage(
        'Transaksi COD telah dikonfirmasi selesai.',
        messageType: MessageType.offerCard,
      );
      return true;
    } catch (error) {
      if (_isDisposed) return false;
      _sendError = _friendlyErrorMessage(
        error,
        fallback: 'Gagal mengonfirmasi status COD selesai. Coba lagi.',
      );
      return false;
    } finally {
      _isUpdatingOfferStatus = false;
      _safeNotify();
    }
  }

  /// Mengirim pesan baru pada room chat aktif setelah lolos validasi input.
  /// Mengembalikan `true` jika berhasil dikirim, `false` jika gagal/tidak valid.
  Future<bool> sendMessage(
    String rawContent, {
    String messageType = MessageType.text,
  }) async {
    final validationError = validateMessageInput(rawContent);
    if (validationError != null) {
      _sendError = validationError;
      _safeNotify();
      return false;
    }

    final offerId = _activeOfferId;
    final thread = _activeThread;
    if (offerId == null || thread == null) {
      _sendError = 'Percakapan belum dipilih. Buka ulang room chat terlebih dahulu.';
      _safeNotify();
      return false;
    }

    if (_isSending) return false;

    _isSending = true;
    _sendError = null;
    _safeNotify();

    final trimmedContent = rawContent.trim();

    try {
      final MessageModel sentMessage;
      if (!_repository.isAuthenticated && _isPreviewMode) {
        sentMessage = _repository.sendPreviewMessage(
          offerId: offerId,
          receiverId: thread.partnerId,
          content: trimmedContent,
          messageType: messageType,
        );
      } else {
        sentMessage = await _repository.sendMessage(
          offerId: offerId,
          receiverId: thread.partnerId,
          content: trimmedContent,
          messageType: messageType,
        );
      }

      if (_isDisposed) return false;

      if (_activeOfferId == offerId) {
        _messages = _deduplicateAndSort([..._messages, sentMessage]);
      }
      _syncThreadLastMessage(offerId, sentMessage, clearUnread: true);
      unawaited(markThreadAsRead(offerId));
      _sendError = null;
      return true;
    } catch (error) {
      if (_isDisposed) return false;
      _sendError = _friendlyErrorMessage(
        error,
        fallback: 'Pesan gagal dikirim. Periksa koneksi internetmu lalu coba lagi.',
      );
      return false;
    } finally {
      _isSending = false;
      _safeNotify();
    }
  }

  /// Menghapus pesan error pengiriman terakhir setelah ditampilkan ke pengguna.
  void clearSendError() {
    if (_sendError == null) return;
    _sendError = null;
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // HELPER INTERNAL
  // ---------------------------------------------------------------------------

  void _startRealtimeSubscription(String offerId) {
    _messagesSubscription = _repository
        .watchMessages(offerId)
        .listen(
          (realtimeMessages) {
            if (_isDisposed || _activeOfferId != offerId) return;

            _messages = _deduplicateAndSort(realtimeMessages);
            _messagesError = null;
            if (_messages.isNotEmpty) {
              _syncThreadLastMessage(offerId, _messages.last);
            }
            _safeNotify();
          },
          onError: (Object error) {
            if (_isDisposed || _activeOfferId != offerId) return;
            // Jika pesan awal sudah ada, jangan hapus riwayat; cukup catat error ringan.
            if (_messages.isEmpty) {
              _messagesError = _friendlyErrorMessage(
                error,
                fallback: 'Koneksi chat real-time terputus. Coba muat ulang.',
              );
            } else {
              _sendError =
                  'Koneksi real-time sempat terputus. Tarik untuk menyegarkan jika pesan terlambat masuk.';
            }
            _safeNotify();
          },
        );
  }

  void _startOfferStatusSubscription(String offerId) {
    unawaited(_cancelOfferStatusSubscription());
    _offerStatusSubscription = _repository
        .watchOfferStatus(offerId)
        .listen((newStatus) {
          if (_isDisposed || _activeOfferId != offerId || newStatus == null) {
            return;
          }
          _updateThreadStatusLocally(offerId, newStatus);
        }, onError: (_) {});
  }

  Future<void> _cancelOfferStatusSubscription() async {
    final subscription = _offerStatusSubscription;
    _offerStatusSubscription = null;
    if (subscription != null) {
      await subscription.cancel();
    }
  }

  void _updateThreadStatusLocally(String offerId, String newStatus) {
    final index = _threads.indexWhere((t) => t.offerId == offerId);
    if (index != -1 && _threads[index].offerStatus != newStatus) {
      final updated = _threads[index].copyWith(offerStatus: newStatus);
      final updatedList = List<ChatThreadModel>.from(_threads);
      updatedList[index] = updated;
      _threads = updatedList;
    }

    if (_activeOfferId == offerId && _activeThread != null) {
      _activeThread = _activeThread!.copyWith(offerStatus: newStatus);
    }
    _safeNotify();
  }

  Future<void> _cancelMessagesSubscription() async {
    final subscription = _messagesSubscription;
    _messagesSubscription = null;
    if (subscription != null) {
      await subscription.cancel();
    }
  }

  ChatThreadModel? _findThreadByOfferId(String offerId) {
    for (final item in _threads) {
      if (item.offerId == offerId) return item;
    }
    return null;
  }

  List<MessageModel> _deduplicateAndSort(List<MessageModel> source) {
    final byId = <String, MessageModel>{};
    for (final msg in source) {
      byId[msg.id] = msg;
    }
    final list = byId.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  void _syncThreadLastMessage(
    String offerId,
    MessageModel latestMessage, {
    bool clearUnread = false,
  }) {
    final index = _threads.indexWhere((t) => t.offerId == offerId);
    if (index == -1) return;

    final updated = _threads[index].copyWith(
      lastMessage: latestMessage.content,
      lastMessageType: latestMessage.messageType,
      lastMessageAt: latestMessage.createdAt,
      unreadCount: clearUnread ? 0 : null,
    );

    final updatedList = List<ChatThreadModel>.from(_threads);
    updatedList[index] = updated;
    updatedList.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    _threads = updatedList;

    if (_activeOfferId == offerId) {
      _activeThread = updated;
    }
  }

  String _friendlyErrorMessage(Object error, {required String fallback}) {
    if (error is PostgrestException) {
      if (error.message.isNotEmpty) {
        return 'Gagal terhubung ke server SWARA: ${error.message}';
      }
    } else if (error is AuthException) {
      return 'Sesi login tidak valid. Silakan login kembali.';
    } else if (error is StateError) {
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
    final subscription = _messagesSubscription;
    _messagesSubscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    final statusSub = _offerStatusSubscription;
    _offerStatusSubscription = null;
    if (statusSub != null) {
      unawaited(statusSub.cancel());
    }
    super.dispose();
  }
}
