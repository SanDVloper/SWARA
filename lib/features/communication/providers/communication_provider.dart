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
  bool _isPreviewMode = false;

  // State room chat aktif (ChatRoomScreen)
  String? _activeOfferId;
  ChatThreadModel? _activeThread;
  List<MessageModel> _messages = [];
  bool _isLoadingMessages = false;
  String? _messagesError;
  bool _isSending = false;
  String? _sendError;

  // Siklus hidup Supabase Realtime subscription
  StreamSubscription<List<MessageModel>>? _messagesSubscription;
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

  List<ChatThreadModel> get threads => List.unmodifiable(_threads);
  bool get isLoadingThreads => _isLoadingThreads;
  String? get threadsError => _threadsError;
  String get searchQuery => _searchQuery;

  /// Daftar percakapan yang sudah difilter secara lokal berdasarkan nama lawan
  /// bicara, judul barang target/barter, atau kota.
  List<ChatThreadModel> get filteredThreads {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return List.unmodifiable(_threads);

    return List.unmodifiable(
      _threads.where((thread) {
        final partner = thread.partnerName.toLowerCase();
        final targetItem = thread.targetItemTitle.toLowerCase();
        final offeredItem = (thread.offeredItemTitle ?? '').toLowerCase();
        final city = thread.partnerCity.toLowerCase();
        return partner.contains(query) ||
            targetItem.contains(query) ||
            offeredItem.contains(query) ||
            city.contains(query);
      }),
    );
  }

  bool get isThreadsEmpty => filteredThreads.isEmpty;

  /// Jumlah total thread/notifikasi chat yang belum dibaca untuk badge lonceng AppBar.
  int get unreadNotificationCount =>
      _threads.fold(0, (total, thread) => total + thread.unreadCount);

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
        final fetched = await _repository.fetchChatThreads();
        _threads = fetched;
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

    // Jika belum login & Mode Preview aktif, muat data simulasi lokal.
    if (_isPreviewMode) {
      _threads = _repository.getPreviewThreads();
      _threadsError = null;
      _isLoadingThreads = false;
      _safeNotify();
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

    // Jalur utama Supabase: muat riwayat awal lalu pasang Realtime stream.
    try {
      final initialMessages = await _repository.fetchMessages(offerId);
      if (_isDisposed || _activeOfferId != offerId) return;

      _messages = _deduplicateAndSort(initialMessages);
      _messagesError = null;
      _isLoadingMessages = false;
      _safeNotify();

      _startRealtimeSubscription(offerId);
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
    _activeOfferId = null;
    _activeThread = null;
    _messages = [];
    _messagesError = null;
    _sendError = null;
    _isLoadingMessages = false;
    _isSending = false;
    _safeNotify();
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
    super.dispose();
  }
}
