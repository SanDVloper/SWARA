import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';
import 'package:swara/features/communication/models/message_model.dart';

/// Repository modul Komunikasi (T16): satu-satunya lapisan yang mengakses
/// Supabase (`offers`, `items`, `public_profiles`, `messages`, `notifications`)
/// serta menyediakan data simulasi lokal khusus Mode Preview saat belum login.
class CommunicationRepository {
  CommunicationRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  /// ID pengguna simulasi yang hanya dipakai ketika Mode Preview aktif
  /// (`currentUserId == null`, misalnya sebelum T04 Auth selesai).
  static const String previewUserId = 'preview-user-indra';

  SupabaseClient get _client => _overrideClient ?? SupabaseConfig.client;

  /// Mengambil ID user Supabase yang sedang login, atau `null` jika belum login.
  String? get currentUserId {
    if (_overrideClient != null) {
      return _overrideClient.auth.currentUser?.id;
    }
    if (!SupabaseConfig.isConfigured) return null;
    return SupabaseConfig.client.auth.currentUser?.id;
  }

  /// Bernilai `true` bila Supabase sudah terkonfigurasi dan user sudah login.
  bool get isAuthenticated => currentUserId != null;

  // ---------------------------------------------------------------------------
  // A. ALUR UTAMA SUPABASE (AKTIF PENUH SAAT USER SUDAH LOGIN)
  // ---------------------------------------------------------------------------

  /// Mengambil daftar percakapan (`offers`) milik user yang sedang login,
  /// dilengkapi info barang (`items`), profil publik lawan bicara
  /// (`public_profiles` agar privasi terjaga), dan pesan terakhir (`messages`).
  Future<List<ChatThreadModel>> fetchChatThreads() async {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError('Pengguna belum login.');
    }

    final offerRows = await _client
        .from('offers')
        .select()
        .or('proposer_id.eq.$userId,target_owner_id.eq.$userId')
        .order('updated_at', ascending: false);

    final offers = List<Map<String, dynamic>>.from(offerRows);
    if (offers.isEmpty) return [];

    // Kumpulkan ID unik untuk batch query (hindari N+1 query).
    final offerIds = <String>[];
    final itemIds = <String>{};
    final partnerIds = <String>{};

    for (final offer in offers) {
      final offerId = offer['id']?.toString() ?? '';
      if (offerId.isNotEmpty) offerIds.add(offerId);

      final targetItemId = offer['target_item_id']?.toString();
      if (targetItemId != null && targetItemId.isNotEmpty) {
        itemIds.add(targetItemId);
      }

      final offeredItemId = offer['offered_item_id']?.toString();
      if (offeredItemId != null && offeredItemId.isNotEmpty) {
        itemIds.add(offeredItemId);
      }

      final proposerId = offer['proposer_id']?.toString() ?? '';
      final targetOwnerId = offer['target_owner_id']?.toString() ?? '';
      final partnerId = proposerId == userId ? targetOwnerId : proposerId;
      if (partnerId.isNotEmpty) partnerIds.add(partnerId);
    }

    // Ambil ringkasan items, view public_profiles, pesan terakhir, dan notifikasi belum dibaca secara paralel.
    final results = await Future.wait([
      itemIds.isEmpty
          ? Future.value(<Map<String, dynamic>>[])
          : _client
              .from('items')
              .select('id, title, estimated_value, photo_urls')
              .inFilter('id', itemIds.toList()),
      partnerIds.isEmpty
          ? Future.value(<Map<String, dynamic>>[])
          : _client
              .from('public_profiles')
              .select('id, full_name, city_label, kyc_status')
              .inFilter('id', partnerIds.toList()),
      offerIds.isEmpty
          ? Future.value(<Map<String, dynamic>>[])
          : _client
              .from('messages')
              .select()
              .inFilter('offer_id', offerIds)
              .order('created_at', ascending: false),
      _client
          .from('notifications')
          .select('related_id')
          .eq('user_id', userId)
          .eq('type', 'chat')
          .eq('is_read', false),
    ]);

    final itemsById = <String, Map<String, dynamic>>{};
    for (final row in List<Map<String, dynamic>>.from(results[0])) {
      final id = row['id']?.toString();
      if (id != null) itemsById[id] = row;
    }

    final partnersById = <String, Map<String, dynamic>>{};
    for (final row in List<Map<String, dynamic>>.from(results[1])) {
      final id = row['id']?.toString();
      if (id != null) partnersById[id] = row;
    }

    // Karena pesan diurutkan descending, kemunculan pertama per offer_id adalah pesan terakhir.
    final lastMessageByOfferId = <String, MessageModel>{};
    for (final row in List<Map<String, dynamic>>.from(results[2])) {
      final msg = MessageModel.fromJson(row);
      lastMessageByOfferId.putIfAbsent(msg.offerId, () => msg);
    }

    final unreadCountByOfferId = <String, int>{};
    for (final row in List<Map<String, dynamic>>.from(results[3])) {
      final relatedId = row['related_id']?.toString();
      if (relatedId != null && relatedId.isNotEmpty) {
        unreadCountByOfferId[relatedId] =
            (unreadCountByOfferId[relatedId] ?? 0) + 1;
      }
    }

    final threads = offers.map((offer) {
      final offerId = offer['id']?.toString() ?? '';
      final proposerId = offer['proposer_id']?.toString() ?? '';
      final targetOwnerId = offer['target_owner_id']?.toString() ?? '';
      final isProposer = proposerId == userId;
      final partnerId = isProposer ? targetOwnerId : proposerId;

      final targetItemId = offer['target_item_id']?.toString() ?? '';
      final offeredItemId = offer['offered_item_id']?.toString();

      final targetItem = itemsById[targetItemId];
      final offeredItem = offeredItemId != null
          ? itemsById[offeredItemId]
          : null;
      final partner = partnersById[partnerId];
      final lastMsg = lastMessageByOfferId[offerId];

      final photoUrls = targetItem?['photo_urls'];
      String? firstPhotoUrl;
      if (photoUrls is List && photoUrls.isNotEmpty) {
        firstPhotoUrl = photoUrls.first?.toString();
      }

      final fallbackTime =
          DateTime.tryParse(offer['updated_at']?.toString() ?? '')?.toLocal() ??
          DateTime.tryParse(offer['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now();

      return ChatThreadModel(
        offerId: offerId,
        offerType: offer['type']?.toString() ?? 'barter',
        offerStatus: offer['status']?.toString() ?? 'pending',
        logisticsType: offer['logistics_type']?.toString() ?? 'ekspedisi',
        cashTopup: (offer['cash_topup'] as num?)?.toInt() ?? 0,
        valueGapPercent: (offer['value_gap_percent'] as num?)?.toDouble() ?? 0,
        targetItemId: targetItemId,
        targetItemTitle: targetItem?['title']?.toString() ?? 'Barang SWARA',
        targetItemValue:
            (targetItem?['estimated_value'] as num?)?.toInt() ?? 0,
        targetItemPhotoUrl: firstPhotoUrl,
        offeredItemId: offeredItemId,
        offeredItemTitle: offeredItem?['title']?.toString(),
        offeredItemValue: (offeredItem?['estimated_value'] as num?)?.toInt(),
        partnerId: partnerId,
        partnerName: partner?['full_name']?.toString() ?? 'Pengguna SWARA',
        partnerCity: partner?['city_label']?.toString() ?? 'Singaraja, Buleleng',
        partnerKycStatus: partner?['kyc_status']?.toString() ?? 'unverified',
        lastMessage: lastMsg?.content,
        lastMessageType: lastMsg?.messageType,
        lastMessageAt: lastMsg?.createdAt ?? fallbackTime,
        isCurrentUserProposer: isProposer,
        unreadCount: unreadCountByOfferId[offerId] ?? 0,
      );
    }).toList();

    // Urutkan thread berdasarkan aktivitas pesan terbaru.
    threads.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    return threads;
  }

  /// Mengambil riwayat pesan pada satu `offerId` secara kronologis (lama -> baru).
  Future<List<MessageModel>> fetchMessages(String offerId) async {
    final rows = await _client
        .from('messages')
        .select()
        .eq('offer_id', offerId)
        .order('created_at', ascending: true);

    return List<Map<String, dynamic>>.from(
      rows,
    ).map(MessageModel.fromJson).toList();
  }

  /// Berlangganan pembaruan pesan secara real-time melalui Supabase Realtime
  /// untuk satu `offerId`.
  Stream<List<MessageModel>> watchMessages(String offerId) {
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('offer_id', offerId)
        .order('created_at', ascending: true)
        .map(
          (rows) => rows.map(MessageModel.fromJson).toList(),
        );
  }

  /// Mengirim pesan baru ke tabel `public.messages` sekaligus mencatat notifikasi
  /// tipe `'chat'` untuk penerima (best-effort agar tidak menggagalkan kirim pesan).
  Future<MessageModel> sendMessage({
    required String offerId,
    required String receiverId,
    required String content,
    String messageType = MessageType.text,
  }) async {
    final senderId = currentUserId;
    if (senderId == null) {
      throw StateError('Pengguna belum login.');
    }

    final payload = MessageModel(
      id: '',
      offerId: offerId,
      senderId: senderId,
      receiverId: receiverId,
      content: content.trim(),
      messageType: messageType,
      createdAt: DateTime.now(),
    ).toInsertJson();

    final inserted = await _client
        .from('messages')
        .insert(payload)
        .select()
        .single();

    final message = MessageModel.fromJson(Map<String, dynamic>.from(inserted));

    // Catat notifikasi chat bagi lawan bicara agar sinkron dengan T18.
    try {
      await _client.from('notifications').insert({
        'user_id': receiverId,
        'title': 'Pesan Baru di SWARA',
        'body': message.content,
        'type': 'chat',
        'related_id': offerId,
      });
    } catch (_) {
      // Abaikan jika gagal membuat notifikasi agar pesan utama tetap terkirim.
    }

    return message;
  }

  /// Menandai seluruh notifikasi chat yang belum dibaca untuk `offerId` tertentu
  /// sebagai sudah terbaca di tabel `public.notifications`.
  Future<void> markThreadNotificationsAsRead(String offerId) async {
    final userId = currentUserId;
    if (userId == null) return;

    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('type', 'chat')
        .eq('related_id', offerId)
        .eq('is_read', false);
  }

  /// Memantau perubahan status `offers` secara real-time untuk satu `offerId`
  /// (misal saat transaksi COD dikonfirmasi selesai oleh lawan bicara).
  Stream<String?> watchOfferStatus(String offerId) {
    if (!isAuthenticated) return const Stream.empty();
    return _client
        .from('offers')
        .stream(primaryKey: ['id'])
        .eq('id', offerId)
        .map((rows) {
          if (rows.isEmpty) return null;
          return rows.first['status']?.toString();
        });
  }

  /// Mengonfirmasi transaksi COD selesai pada tabel `public.offers` sekaligus
  /// menyinkronkan status `public.items` ke `'completed'` (via RPC
  /// `complete_offer_transaction` dengan fallback aman jika RPC belum dipasang).
  Future<void> confirmCodCompleted(String offerId) async {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError('Pengguna belum login.');
    }

    var completedViaRpc = false;
    try {
      await _client.rpc(
        'complete_offer_transaction',
        params: {'p_offer_id': offerId},
      );
      completedViaRpc = true;
    } on PostgrestException catch (rpcError) {
      final isMissingRpc =
          rpcError.code == 'PGRST202' ||
          rpcError.code == '42883' ||
          rpcError.message.toLowerCase().contains('complete_offer_transaction');
      if (!isMissingRpc) rethrow;
    }

    if (completedViaRpc) return;

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final updated = await _client
        .from('offers')
        .update({
          'status': 'completed',
          'auto_cancel_at': null,
          'auto_complete_at': null,
          'updated_at': nowIso,
        })
        .eq('id', offerId)
        .eq('logistics_type', 'cod')
        .inFilter('status', ['accepted', 'shipped'])
        .select('id, target_item_id, offered_item_id')
        .maybeSingle();

    if (updated == null) {
      throw StateError(
        'Status COD tidak dapat diselesaikan karena status transaksi sudah berubah.',
      );
    }

    // Best-effort sinkronisasi status barang ke `completed` ("Terjual").
    final itemIds = <String>[
      if (updated['target_item_id'] != null &&
          updated['target_item_id'].toString().isNotEmpty)
        updated['target_item_id'].toString(),
      if (updated['offered_item_id'] != null &&
          updated['offered_item_id'].toString().isNotEmpty)
        updated['offered_item_id'].toString(),
    ];
    for (final itemId in itemIds) {
      try {
        await _client
            .from('items')
            .update({'status': 'completed', 'updated_at': nowIso})
            .eq('id', itemId);
      } catch (_) {
        // Diabaikan jika RLS klien membatasi update item reserved sebelum RPC dipasang.
      }
    }
  }

  // ---------------------------------------------------------------------------
  // A2. PENYIMPANAN LOKAL FLAG ARSIP & SOFT-DELETE CHAT (SHARED PREFERENCES)
  // ---------------------------------------------------------------------------

  String _storageKey(String prefix, String userId) => '${prefix}_$userId';

  SharedPreferences? _prefsCache;
  bool _prefsProbeTimedOut = false;

  Future<SharedPreferences?> _getPrefsSafely() async {
    if (_prefsCache != null) return _prefsCache;
    if (!isAuthenticated && _prefsProbeTimedOut) return null;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        Duration(milliseconds: isAuthenticated ? 2000 : 250),
      );
      _prefsCache = prefs;
      return prefs;
    } catch (_) {
      if (!isAuthenticated) {
        _prefsProbeTimedOut = true;
      }
      return null;
    }
  }

  /// Memuat daftar `offerId` yang diarsipkan dan yang disembunyikan (soft-delete)
  /// beserta waktu hapus (`deletedTimestamps`) secara lokal per user menggunakan
  /// `SharedPreferences` tanpa mengubah SQL. Mengembalikan `null` jika storage
  /// belum siap agar state di memori tidak tertimpa kosong.
  Future<
    ({
      Set<String> archivedIds,
      Set<String> deletedIds,
      Map<String, DateTime> deletedTimestamps,
    })?
  >
  loadLocalChatFlags(String userId) async {
    final prefs = await _getPrefsSafely();
    if (prefs == null) return null;
    final archived =
        prefs.getStringList(_storageKey('swara_archived_chats', userId)) ??
        const [];
    final deleted =
        prefs.getStringList(_storageKey('swara_deleted_chats', userId)) ??
        const [];
    final rawTimestamps =
        prefs.getStringList(
          _storageKey('swara_deleted_chat_timestamps', userId),
        ) ??
        const [];
    final timestamps = <String, DateTime>{};
    for (final entry in rawTimestamps) {
      final sep = entry.indexOf('|');
      if (sep <= 0) continue;
      final id = entry.substring(0, sep);
      final ms = int.tryParse(entry.substring(sep + 1));
      if (ms != null) {
        timestamps[id] = DateTime.fromMillisecondsSinceEpoch(ms);
      }
    }
    return (
      archivedIds: archived.toSet(),
      deletedIds: deleted.toSet(),
      deletedTimestamps: timestamps,
    );
  }

  /// Menyimpan daftar `offerId` yang diarsipkan ke penyimpanan lokal perangkat.
  Future<void> saveArchivedChatIds(String userId, Set<String> ids) async {
    final prefs = await _getPrefsSafely();
    if (prefs == null) return;
    await prefs.setStringList(
      _storageKey('swara_archived_chats', userId),
      ids.toList(),
    );
  }

  /// Menyimpan daftar `offerId` yang dihapus/disembunyikan (soft-delete) beserta
  /// timestamp penghapusan agar chat otomatis muncul lagi bila ada pesan baru.
  Future<void> saveDeletedChatIds(
    String userId,
    Set<String> ids, {
    Map<String, DateTime>? timestamps,
  }) async {
    final prefs = await _getPrefsSafely();
    if (prefs == null) return;
    await prefs.setStringList(
      _storageKey('swara_deleted_chats', userId),
      ids.toList(),
    );
    if (timestamps != null) {
      final encoded = ids
          .where(timestamps.containsKey)
          .map((id) => '$id|${timestamps[id]!.millisecondsSinceEpoch}')
          .toList();
      await prefs.setStringList(
        _storageKey('swara_deleted_chat_timestamps', userId),
        encoded,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // B. MODE PREVIEW LOKAL (HANYA AKTIF JIKA SESI LOGIN BELUM TERSEDIA)
  // ---------------------------------------------------------------------------

  List<ChatThreadModel>? _previewThreads;
  Map<String, List<MessageModel>>? _previewMessagesByOffer;

  void _ensurePreviewData() {
    if (_previewThreads != null && _previewMessagesByOffer != null) return;

    final now = DateTime.now();

    _previewMessagesByOffer = {
      'preview-offer-1': [
        MessageModel(
          id: 'prev-msg-1',
          offerId: 'preview-offer-1',
          senderId: previewUserId,
          receiverId: 'partner-ayu',
          content:
              'Pengajuan Barter diajukan: Sneakers Canvas Putih (Est. Rp 260.000) untuk Jaket Denim Vintage (Est. Rp 280.000).',
          messageType: MessageType.offerCard,
          createdAt: now.subtract(const Duration(hours: 2, minutes: 15)),
        ),
        MessageModel(
          id: 'prev-msg-2',
          offerId: 'preview-offer-1',
          senderId: 'partner-ayu',
          receiverId: previewUserId,
          content:
              'Halo Indra! Kondisi sneakers sesuai Validation Survey ya? Tidak ada sol yang lepas?',
          messageType: MessageType.text,
          createdAt: now.subtract(const Duration(hours: 1, minutes: 50)),
        ),
        MessageModel(
          id: 'prev-msg-3',
          offerId: 'preview-offer-1',
          senderId: previewUserId,
          receiverId: 'partner-ayu',
          content:
              'Aman banget kak, skor survey 94%. Cuma ada sedikit bekas pemakaian di bagian tumit sesuai catatan minus.',
          messageType: MessageType.text,
          createdAt: now.subtract(const Duration(hours: 1, minutes: 42)),
        ),
        MessageModel(
          id: 'prev-msg-4',
          offerId: 'preview-offer-1',
          senderId: previewUserId,
          receiverId: 'partner-ayu',
          content: 'Panggilan suara simulasi selesai · Durasi 02:18',
          messageType: MessageType.callLog,
          createdAt: now.subtract(const Duration(minutes: 40)),
        ),
        MessageModel(
          id: 'prev-msg-5',
          offerId: 'preview-offer-1',
          senderId: 'partner-ayu',
          receiverId: previewUserId,
          content:
              'Oke deal ya! Jaminan Escrow sudah masuk, besok pagi saya kirim via ekspedisi.',
          messageType: MessageType.text,
          createdAt: now.subtract(const Duration(minutes: 12)),
        ),
      ],
      'preview-offer-2': [
        MessageModel(
          id: 'prev-msg-6',
          offerId: 'preview-offer-2',
          senderId: previewUserId,
          receiverId: 'partner-bagus',
          content:
              'Pengajuan Tukar Tambah: Mouse Wireless Ergonomis (Est. Rp 350.000) + Tambah Rp 300.000 untuk Keychron K2 Wireless (Est. Rp 650.000).',
          messageType: MessageType.offerCard,
          createdAt: now.subtract(const Duration(hours: 5)),
        ),
        MessageModel(
          id: 'prev-msg-7',
          offerId: 'preview-offer-2',
          senderId: 'partner-bagus',
          receiverId: previewUserId,
          content:
              'Keychron K2 switch-nya masih mulus semua, box dan kabel lengkap. Boleh cek dulu detail survey-nya.',
          messageType: MessageType.text,
          createdAt: now.subtract(const Duration(hours: 3, minutes: 20)),
        ),
      ],
      'preview-offer-3': [
        MessageModel(
          id: 'prev-msg-8',
          offerId: 'preview-offer-3',
          senderId: 'partner-made',
          receiverId: previewUserId,
          content:
              'Pengajuan Beli Preloved (COD): Meja Belajar Kayu Lipat seharga Rp 220.000.',
          messageType: MessageType.offerCard,
          createdAt: now.subtract(const Duration(days: 1, hours: 2)),
        ),
        MessageModel(
          id: 'prev-msg-9',
          offerId: 'preview-offer-3',
          senderId: 'partner-made',
          receiverId: previewUserId,
          content:
              'Karena berat > 5 kg otomatis COD tanpa Escrow ya kak. Bisa ketemuan di area Kampus Tengah Undiksha sore ini?',
          messageType: MessageType.text,
          createdAt: now.subtract(const Duration(hours: 8)),
        ),
      ],
    };

    _previewThreads = [
      ChatThreadModel(
        offerId: 'preview-offer-1',
        offerType: 'barter',
        offerStatus: 'in_escrow',
        logisticsType: 'ekspedisi',
        cashTopup: 0,
        valueGapPercent: 7.1,
        targetItemId: 'item-jaket-1',
        targetItemTitle: 'Jaket Denim Vintage',
        targetItemValue: 280000,
        offeredItemId: 'item-sneakers-1',
        offeredItemTitle: 'Sneakers Canvas Putih',
        offeredItemValue: 260000,
        partnerId: 'partner-ayu',
        partnerName: 'Ayu Pratiwi',
        partnerCity: 'Singaraja, Buleleng',
        partnerKycStatus: 'verified',
        lastMessage: _previewMessagesByOffer!['preview-offer-1']!.last.content,
        lastMessageType: MessageType.text,
        lastMessageAt:
            _previewMessagesByOffer!['preview-offer-1']!.last.createdAt,
        isCurrentUserProposer: true,
        unreadCount: 1,
      ),
      ChatThreadModel(
        offerId: 'preview-offer-2',
        offerType: 'tukar_tambah',
        offerStatus: 'pending',
        logisticsType: 'ekspedisi',
        cashTopup: 300000,
        valueGapPercent: 46.2,
        targetItemId: 'item-keychron-2',
        targetItemTitle: 'Keychron K2 Wireless',
        targetItemValue: 650000,
        offeredItemId: 'item-mouse-2',
        offeredItemTitle: 'Mouse Wireless Ergonomis',
        offeredItemValue: 350000,
        partnerId: 'partner-bagus',
        partnerName: 'Bagus Mahendra',
        partnerCity: 'Banyuasri, Buleleng',
        partnerKycStatus: 'verified',
        lastMessage: _previewMessagesByOffer!['preview-offer-2']!.last.content,
        lastMessageType: MessageType.text,
        lastMessageAt:
            _previewMessagesByOffer!['preview-offer-2']!.last.createdAt,
        isCurrentUserProposer: true,
        unreadCount: 1,
      ),
      ChatThreadModel(
        offerId: 'preview-offer-3',
        offerType: 'beli',
        offerStatus: 'accepted',
        logisticsType: 'cod',
        cashTopup: 220000,
        valueGapPercent: 0,
        targetItemId: 'item-meja-3',
        targetItemTitle: 'Meja Belajar Kayu Lipat',
        targetItemValue: 220000,
        partnerId: 'partner-made',
        partnerName: 'Made Wirawan',
        partnerCity: 'Penarukan, Buleleng',
        partnerKycStatus: 'pending',
        lastMessage: _previewMessagesByOffer!['preview-offer-3']!.last.content,
        lastMessageType: MessageType.text,
        lastMessageAt:
            _previewMessagesByOffer!['preview-offer-3']!.last.createdAt,
        isCurrentUserProposer: false,
        unreadCount: 0,
      ),
    ];
  }

  /// Mengambil daftar percakapan simulasi untuk Mode Preview lokal.
  List<ChatThreadModel> getPreviewThreads() {
    _ensurePreviewData();
    final copy = List<ChatThreadModel>.from(_previewThreads!);
    copy.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    return copy;
  }

  /// Mengambil daftar pesan simulasi untuk satu `offerId` di Mode Preview lokal.
  List<MessageModel> getPreviewMessages(String offerId) {
    _ensurePreviewData();
    return List<MessageModel>.from(_previewMessagesByOffer![offerId] ?? []);
  }

  /// Menambahkan pesan baru ke store lokal Mode Preview agar alur kirim chat
  /// dapat diuji secara interaktif tanpa sesi login Supabase.
  MessageModel sendPreviewMessage({
    required String offerId,
    required String receiverId,
    required String content,
    String messageType = MessageType.text,
  }) {
    _ensurePreviewData();
    final now = DateTime.now();
    final message = MessageModel(
      id: 'prev-msg-${now.microsecondsSinceEpoch}',
      offerId: offerId,
      senderId: previewUserId,
      receiverId: receiverId,
      content: content.trim(),
      messageType: messageType,
      createdAt: now,
    );

    final list = _previewMessagesByOffer!.putIfAbsent(offerId, () => []);
    list.add(message);

    final threadIndex = _previewThreads!.indexWhere(
      (t) => t.offerId == offerId,
    );
    if (threadIndex != -1) {
      _previewThreads![threadIndex] = _previewThreads![threadIndex].copyWith(
        lastMessage: message.content,
        lastMessageType: message.messageType,
        lastMessageAt: message.createdAt,
        unreadCount: 0,
      );
    }

    return message;
  }

  /// Menandai thread pada Mode Preview lokal sebagai sudah dibaca.
  void markPreviewThreadAsRead(String offerId) {
    _ensurePreviewData();
    final threadIndex = _previewThreads!.indexWhere(
      (t) => t.offerId == offerId,
    );
    if (threadIndex != -1 && _previewThreads![threadIndex].unreadCount > 0) {
      _previewThreads![threadIndex] = _previewThreads![threadIndex].copyWith(
        unreadCount: 0,
      );
    }
  }

  /// Menandai transaksi COD pada Mode Preview lokal sebagai selesai (`completed`).
  void markPreviewCodCompleted(String offerId) {
    _ensurePreviewData();
    final threadIndex = _previewThreads!.indexWhere(
      (t) => t.offerId == offerId,
    );
    if (threadIndex != -1) {
      _previewThreads![threadIndex] = _previewThreads![threadIndex].copyWith(
        offerStatus: 'completed',
      );
    }
  }
}
