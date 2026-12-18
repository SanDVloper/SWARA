import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/features/transaction/models/dispute_model.dart';
import 'package:swara/features/transaction/models/offer_model.dart';

/// Repository transaksi SWARA (satu-satunya lapisan yang mengakses Supabase).
///
/// Menangani daftar penawaran & penguncian `reserved` (T13) via RPC `accept_offer`,
/// serta alur Escrow, COD, pengiriman, konfirmasi selesai/batal, pengajuan
/// sengketa (`public.disputes`), dan simulasi tenggat otomatis (T14).
class TransactionRepository {
  TransactionRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  static const int maxDisputeEvidenceBytes = 5 * 1024 * 1024; // 5 MB
  static const Set<String> _allowedImageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
  };

  static const String _offerSelectQuery = '''
    *,
    target_item:items!offers_target_item_id_fkey(
      id, owner_id, title, category, transaction_modes, estimated_value,
      weight_kg, is_bulky, status, logistics_type, survey_score, city_label, photo_urls
    ),
    offered_item:items!offers_offered_item_id_fkey(
      id, owner_id, title, category, transaction_modes, estimated_value,
      weight_kg, is_bulky, status, logistics_type, survey_score, city_label, photo_urls
    )
  ''';

  SupabaseClient get _client {
    if (_overrideClient != null) return _overrideClient;
    if (!SupabaseConfig.isConfigured) {
      throw StateError(
        'Koneksi Supabase belum dikonfigurasi. Periksa file .env terlebih dahulu.',
      );
    }
    return SupabaseConfig.client;
  }

  /// ID pengguna yang sedang login, atau `null` jika belum masuk.
  String? get currentUserId {
    if (_overrideClient == null && !SupabaseConfig.isConfigured) {
      return null;
    }
    return _client.auth.currentUser?.id;
  }

  /// Mengambil daftar penawaran masuk & keluar milik pengguna aktif (T13).
  Future<List<OfferModel>> fetchUserOffers() async {
    final userId = _requireUserId('melihat daftar penawaran transaksi');

    try {
      final rows = await _client
          .from('offers')
          .select(_offerSelectQuery)
          .or('proposer_id.eq.$userId,target_owner_id.eq.$userId')
          .order('created_at', ascending: false);

      final offerMaps = List<Map<String, dynamic>>.from(rows);
      if (offerMaps.isEmpty) return const [];

      final profileMap = await _fetchPublicProfilesMap(offerMaps);
      return offerMaps
          .map((row) => _hydrateOffer(row, profileMap))
          .toList();
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal memuat data penawaran dari server.',
      );
    }
  }

  /// Menyetujui 1 penawaran secara atomik melalui RPC `accept_offer` (T13).
  Future<AcceptOfferResult> acceptOffer(String offerId) async {
    _requireUserId('menyetujui penawaran');

    try {
      final response = await _client.rpc(
        'accept_offer',
        params: {'p_offer_id': offerId},
      );

      if (response is Map<String, dynamic>) {
        return AcceptOfferResult.fromJson(response);
      }
      if (response is Map) {
        return AcceptOfferResult.fromJson(Map<String, dynamic>.from(response));
      }

      throw Exception('Respons server tidak valid saat menyetujui penawaran.');
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal menyetujui penawaran dan mengunci barang.',
      );
    }
  }

  /// Menolak penawaran berstatus `pending` oleh pemilik barang target (T13).
  Future<void> rejectOffer({
    required String offerId,
    required String reason,
  }) async {
    final userId = _requireUserId('menolak penawaran');

    try {
      final updated = await _client
          .from('offers')
          .update({
            'status': OfferStatus.rejected,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', offerId)
          .eq('target_owner_id', userId)
          .eq('status', OfferStatus.pending)
          .select('id, proposer_id')
          .maybeSingle();

      if (updated == null) {
        throw Exception(
          'Penawaran tidak dapat ditolak karena sudah diproses atau bukan milikmu.',
        );
      }

      final proposerId = updated['proposer_id']?.toString() ?? '';
      await _sendNotification(
        userId: proposerId,
        title: 'Penawaran Ditolak',
        body: 'Penawaranmu ditolak oleh pemilik barang. Alasan: $reason',
        type: 'offer',
        relatedId: offerId,
      );
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty ? e.message : 'Gagal menolak penawaran.',
      );
    }
  }

  /// Mengambil detail satu transaksi/penawaran berdasarkan [offerId] (T14).
  Future<OfferModel?> fetchOfferById(String offerId) async {
    final userId = _requireUserId('memuat detail transaksi');
    if (offerId.trim().isEmpty) return null;

    try {
      final row = await _client
          .from('offers')
          .select(_offerSelectQuery)
          .eq('id', offerId)
          .or('proposer_id.eq.$userId,target_owner_id.eq.$userId')
          .maybeSingle();

      if (row == null) return null;

      final offerMap = Map<String, dynamic>.from(row);
      final profileMap = await _fetchPublicProfilesMap([offerMap]);
      return _hydrateOffer(offerMap, profileMap);
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal memuat detail transaksi dari server.',
      );
    }
  }

  /// Mengambil data sengketa terbaru untuk suatu [offerId] (T14).
  Future<DisputeModel?> fetchDisputeByOfferId(String offerId) async {
    _requireUserId('memeriksa status sengketa');
    if (offerId.trim().isEmpty) return null;

    try {
      final row = await _client
          .from('disputes')
          .select()
          .eq('offer_id', offerId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (row == null) return null;
      return DisputeModel.fromJson(Map<String, dynamic>.from(row));
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal memuat data sengketa dari server.',
      );
    }
  }

  /// Mengubah metode logistik antara `ekspedisi` (Escrow) dan `cod` (bypass Escrow).
  ///
  /// Menolak perubahan jika salah satu pihak sudah menyetor jaminan, status sudah
  /// berlanjut ke `in_escrow`/`shipped`, atau barang termasuk berat > 5 kg / bulky.
  Future<OfferModel> updateLogisticsMethod({
    required OfferModel offer,
    required String logisticsType,
  }) async {
    final userId = _requireParticipant(offer, 'mengubah metode transaksi');
    if (!LogisticsType.all.contains(logisticsType)) {
      throw ArgumentError('Metode logistik harus ekspedisi atau cod.');
    }
    if (!offer.isAccepted) {
      throw StateError(
        'Metode transaksi tidak dapat diubah karena status sudah berlanjut.',
      );
    }
    if (offer.proposerPaid || offer.targetPaid) {
      throw StateError(
        'Metode transaksi terkunci karena salah satu pihak sudah menyetor jaminan.',
      );
    }
    if (offer.mustUseCod && logisticsType == LogisticsType.ekspedisi) {
      throw StateError(
        'Barang dengan berat > 5 kg atau berukuran besar wajib menggunakan COD (bypass Escrow).',
      );
    }

    try {
      final updated = await _client
          .from('offers')
          .update({
            'logistics_type': logisticsType,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', offer.id)
          .eq('status', OfferStatus.accepted)
          .eq('proposer_paid', false)
          .eq('target_paid', false)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw Exception(
          'Gagal mengubah metode transaksi. Pastikan status masih Disetujui dan belum ada setoran.',
        );
      }

      await _sendNotification(
        userId: _counterpartyId(offer, userId),
        title: logisticsType == LogisticsType.cod
            ? 'Metode Transaksi Diubah ke COD'
            : 'Metode Transaksi Diubah ke Escrow',
        body: logisticsType == LogisticsType.cod
            ? 'Transaksi disepakati memakai COD (lewati Escrow). Lakukan serah terima langsung.'
            : 'Transaksi memakai Ekspedisi + Escrow. Silakan setor jaminan untuk melanjutkan.',
        type: 'escrow',
        relatedId: offer.id,
      );

      return (await fetchOfferById(offer.id)) ??
          offer.copyWith(logisticsType: logisticsType);
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal mengubah metode transaksi.',
      );
    }
  }

  /// Mensimulasikan pembayaran digital (`qris`, `ovo`, atau `transfer`) ke Escrow.
  Future<OfferModel> submitEscrowPayment({
    required OfferModel offer,
    required String paymentMethod,
  }) async {
    final userId = _requireParticipant(offer, 'melakukan pembayaran Escrow');
    if (offer.isCod) {
      throw StateError('Transaksi COD melewati sistem Escrow.');
    }
    if (!offer.isAccepted) {
      throw StateError(
        'Setoran Escrow hanya dapat dilakukan saat transaksi berstatus Disetujui.',
      );
    }
    if (!PaymentChannel.all.contains(paymentMethod)) {
      throw ArgumentError('Metode pembayaran harus qris, ovo, atau transfer.');
    }
    if (offer.hasUserPaid(userId)) {
      throw StateError('Setoran Escrow bagianmu sudah tercatat lunas.');
    }

    final isProposer = userId == offer.proposerId;
    final isTargetOwner = userId == offer.targetOwnerId;

    final proposerDep = offer.effectiveProposerDeposit;
    final targetDep = offer.effectiveTargetDeposit;

    final nextProposerPaid = isProposer
        ? true
        : (proposerDep == 0 ? true : offer.proposerPaid);
    final nextTargetPaid = isTargetOwner
        ? true
        : (targetDep == 0 ? true : offer.targetPaid);

    final bothPaid = nextProposerPaid && nextTargetPaid;
    final nextStatus = bothPaid ? OfferStatus.inEscrow : OfferStatus.accepted;
    final nowUtc = DateTime.now().toUtc();

    try {
      final updated = await _client
          .from('offers')
          .update({
            'proposer_deposit': proposerDep,
            'target_deposit': targetDep,
            'proposer_paid': nextProposerPaid,
            'target_paid': nextTargetPaid,
            'payment_method': paymentMethod,
            'status': nextStatus,
            'auto_cancel_at': nowUtc
                .add(BusinessRules.autoCancelDuration)
                .toIso8601String(),
            'updated_at': nowUtc.toIso8601String(),
          })
          .eq('id', offer.id)
          .eq('status', OfferStatus.accepted)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw Exception(
          'Pembayaran gagal dicatat karena status transaksi sudah berubah atau izin RLS ditolak.',
        );
      }

      final methodName = PaymentChannel.label(paymentMethod);
      await _sendNotification(
        userId: _counterpartyId(offer, userId),
        title: bothPaid
            ? 'Dana Escrow Lengkap & Terkunci'
            : 'Partner Sudah Menyetor Jaminan Escrow',
        body: bothPaid
            ? 'Seluruh jaminan Escrow via $methodName telah diterima. Segera kirim barang dalam 2×24 jam.'
            : 'Partner telah menyetor jaminan Escrow via $methodName. Lengkapi setoranmu agar Escrow terkunci.',
        type: 'escrow',
        relatedId: offer.id,
      );

      return (await fetchOfferById(offer.id)) ??
          offer.copyWith(
            proposerDeposit: proposerDep,
            targetDeposit: targetDep,
            proposerPaid: nextProposerPaid,
            targetPaid: nextTargetPaid,
            paymentMethod: paymentMethod,
            status: nextStatus,
          );
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal memproses pembayaran simulasi Escrow.',
      );
    }
  }

  /// Menandai barang sudah dikirim via ekspedisi dan memulai tenggat 3×24 jam.
  Future<OfferModel> markOfferShipped(OfferModel offer) async {
    final userId = _requireParticipant(offer, 'memperbarui status pengiriman');
    if (offer.isCod) {
      throw StateError('Transaksi COD tidak menggunakan alur kirim ekspedisi.');
    }
    if (!offer.isInEscrow) {
      throw StateError(
        'Barang baru dapat ditandai dikirim setelah status Dana di Escrow.',
      );
    }

    final nowUtc = DateTime.now().toUtc();
    final autoCompleteAt = nowUtc.add(BusinessRules.autoCompleteDuration);

    try {
      final updated = await _client
          .from('offers')
          .update({
            'status': OfferStatus.shipped,
            'auto_cancel_at': null,
            'auto_complete_at': autoCompleteAt.toIso8601String(),
            'updated_at': nowUtc.toIso8601String(),
          })
          .eq('id', offer.id)
          .eq('status', OfferStatus.inEscrow)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw Exception(
          'Status transaksi sudah berubah atau tidak memiliki izin untuk memperbarui pengiriman.',
        );
      }

      await _sendNotification(
        userId: _counterpartyId(offer, userId),
        title: 'Barang Dalam Pengiriman',
        body:
            'Barang telah ditandai dikirim. Konfirmasi selesai atau ajukan komplain sebelum tenggat 3×24 jam.',
        type: 'escrow',
        relatedId: offer.id,
      );

      return (await fetchOfferById(offer.id)) ??
          offer.copyWith(
            status: OfferStatus.shipped,
            autoCompleteAt: autoCompleteAt,
          );
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal menandai pengiriman barang.',
      );
    }
  }

  /// Menyelesaikan transaksi (`completed`) dari `shipped` (Escrow) atau `accepted` (COD).
  Future<OfferModel> confirmTransactionCompleted(OfferModel offer) async {
    final userId = _requireParticipant(offer, 'menyelesaikan transaksi');
    final canCompleteCod = offer.isCod && offer.isAccepted;
    final canCompleteEscrow = offer.isEscrow && offer.isShipped;

    if (!canCompleteCod && !canCompleteEscrow) {
      throw StateError(
        offer.isCod
            ? 'Transaksi COD hanya dapat diselesaikan dari status Reserved.'
            : 'Transaksi Escrow hanya dapat diselesaikan setelah barang dikirim.',
      );
    }

    final nowIso = DateTime.now().toUtc().toIso8601String();

    try {
      final updated = await _client
          .from('offers')
          .update({
            'status': OfferStatus.completed,
            'auto_cancel_at': null,
            'auto_complete_at': null,
            'updated_at': nowIso,
          })
          .eq('id', offer.id)
          .eq('status', offer.status)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw Exception(
          'Transaksi gagal diselesaikan karena status sudah berubah atau izin RLS ditolak.',
        );
      }

      await _bestEffortUpdateItemsStatus(offer, 'completed');

      await _sendNotification(
        userId: _counterpartyId(offer, userId),
        title: offer.isCod
            ? 'Transaksi COD Selesai'
            : 'Transaksi & Pencairan Escrow Selesai',
        body: offer.isCod
            ? 'Serah terima barang COD telah dikonfirmasi selesai.'
            : 'Penerimaan barang dikonfirmasi sesuai Validation Survey. Dana Escrow telah dilepas.',
        type: 'escrow',
        relatedId: offer.id,
      );

      return (await fetchOfferById(offer.id)) ??
          offer.copyWith(status: OfferStatus.completed);
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal menyelesaikan transaksi.',
      );
    }
  }

  /// Membatalkan transaksi aktif sebelum dikirim/diserahterimakan (`auto_cancelled`).
  Future<OfferModel> cancelTransaction({
    required OfferModel offer,
    required String reason,
  }) async {
    final userId = _requireParticipant(offer, 'membatalkan transaksi');
    if (!offer.isAccepted && !(offer.isEscrow && offer.isInEscrow)) {
      throw StateError(
        'Transaksi yang sudah dikirim atau selesai tidak dapat dibatalkan langsung.',
      );
    }

    final nowIso = DateTime.now().toUtc().toIso8601String();

    try {
      final updated = await _client
          .from('offers')
          .update({
            'status': OfferStatus.autoCancelled,
            'auto_cancel_at': null,
            'auto_complete_at': null,
            'updated_at': nowIso,
          })
          .eq('id', offer.id)
          .eq('status', offer.status)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw Exception(
          'Pembatalan gagal karena status transaksi sudah berubah atau izin RLS ditolak.',
        );
      }

      await _bestEffortUpdateItemsStatus(offer, 'available');

      await _sendNotification(
        userId: _counterpartyId(offer, userId),
        title: 'Transaksi Dibatalkan',
        body: 'Transaksi dibatalkan oleh partner dengan alasan: $reason',
        type: 'escrow',
        relatedId: offer.id,
      );

      return (await fetchOfferById(offer.id)) ??
          offer.copyWith(status: OfferStatus.autoCancelled);
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty ? e.message : 'Gagal membatalkan transaksi.',
      );
    }
  }

  /// Mengajukan komplain/sengketa (`disputed`) dan menahan pencairan Escrow
  /// hingga diputus Admin Escrow.
  ///
  /// Mendukung bukti foto (JPG/JPEG/PNG/WEBP, maks. 5 MB) ke bucket `item-photos`
  /// dan membersihkan file terunggah apabila insert `disputes` gagal.
  Future<DisputeModel> submitDispute({
    required OfferModel offer,
    required String reason,
    Uint8List? evidenceBytes,
    String? evidenceFileName,
  }) async {
    final userId = _requireParticipant(offer, 'mengajukan sengketa');
    if (!offer.isInEscrow &&
        !offer.isShipped &&
        !(offer.isCod && offer.isAccepted)) {
      throw StateError(
        'Komplain hanya dapat diajukan pada transaksi yang sedang berjalan.',
      );
    }

    String? evidenceUrl;
    String? uploadedStoragePath;

    if (evidenceBytes != null && evidenceBytes.isNotEmpty) {
      if (evidenceBytes.length > maxDisputeEvidenceBytes) {
        throw ArgumentError('Ukuran foto bukti maksimal 5 MB.');
      }

      final ext = _validateAndNormalizeImageExtension(evidenceFileName);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      uploadedStoragePath = '$userId/disputes/${offer.id}_$timestamp.$ext';

      try {
        await _client.storage.from('item-photos').uploadBinary(
              uploadedStoragePath,
              evidenceBytes,
              fileOptions: FileOptions(
                contentType: _mimeTypeForExtension(ext),
                upsert: true,
              ),
            );
        evidenceUrl = _client.storage
            .from('item-photos')
            .getPublicUrl(uploadedStoragePath);
      } on StorageException catch (e) {
        throw Exception(
          e.message.isNotEmpty
              ? 'Gagal mengunggah foto bukti: ${e.message}'
              : 'Gagal mengunggah foto bukti ke penyimpanan.',
        );
      }
    }

    try {
      final inserted = await _client
          .from('disputes')
          .insert({
            'offer_id': offer.id,
            'reporter_id': userId,
            'reason': reason,
            'evidence_photo_url': evidenceUrl,
            'status': DisputeStatus.open,
          })
          .select()
          .single();

      final updatedOffer = await _client
          .from('offers')
          .update({
            'status': OfferStatus.disputed,
            'auto_cancel_at': null,
            'auto_complete_at': null,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', offer.id)
          .eq('status', offer.status)
          .select('id')
          .maybeSingle();

      if (updatedOffer == null) {
        throw Exception(
          'Status transaksi berubah sebelum sengketa dapat dikunci.',
        );
      }

      await _sendNotification(
        userId: _counterpartyId(offer, userId),
        title: 'Komplain / Sengketa Diajukan',
        body:
            'Partner mengajukan sengketa: "$reason". Pencairan Escrow ditahan hingga putusan Admin.',
        type: 'dispute',
        relatedId: offer.id,
      );

      return DisputeModel.fromJson(Map<String, dynamic>.from(inserted));
    } catch (e) {
      if (uploadedStoragePath != null) {
        await _bestEffortRemoveStorageFile(uploadedStoragePath);
      }
      if (e is PostgrestException) {
        throw Exception(
          e.message.isNotEmpty ? e.message : 'Gagal mengajukan sengketa.',
        );
      }
      rethrow;
    }
  }

  /// Mensimulasikan lewat tenggat (2×24 jam auto-cancel / 3×24 jam auto-complete)
  /// dan memanggil RPC `process_expired_offers`.
  Future<ExpiredOffersProcessResult> simulateDeadlineExpired(
    OfferModel offer,
  ) async {
    final userId = _requireParticipant(offer, 'mensimulasikan tenggat otomatis');
    if (!offer.isAccepted && !offer.isInEscrow && !offer.isShipped) {
      throw StateError(
        'Simulasi tenggat hanya berlaku untuk transaksi Reserved, Dana di Escrow, atau Dikirim.',
      );
    }

    final expiredTimestamp = DateTime.now()
        .toUtc()
        .subtract(const Duration(minutes: 5))
        .toIso8601String();
    final nowIso = DateTime.now().toUtc().toIso8601String();

    try {
      final deadlineColumn = offer.isShipped
          ? 'auto_complete_at'
          : 'auto_cancel_at';

      final updated = await _client
          .from('offers')
          .update({
            deadlineColumn: expiredTimestamp,
            'updated_at': nowIso,
          })
          .eq('id', offer.id)
          .eq('status', offer.status)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw Exception(
          'Gagal memperbarui tenggat transaksi. Periksa status terbaru atau izin akses.',
        );
      }

      final rpcResult = await _client.rpc('process_expired_offers');
      final parsed = rpcResult is Map
          ? ExpiredOffersProcessResult.fromJson(
              Map<String, dynamic>.from(rpcResult),
            )
          : const ExpiredOffersProcessResult(
              autoCancelled: 0,
              autoCompleted: 0,
            );

      if (parsed.totalProcessed == 0) {
        throw Exception(
          'Simulasi belum memproses transaksi apa pun. Pastikan tenggat dan status memenuhi syarat RPC.',
        );
      }

      final isShippedCase = offer.isShipped;
      await _sendNotification(
        userId: _counterpartyId(offer, userId),
        title: isShippedCase
            ? 'Transaksi Selesai Otomatis (3×24 Jam)'
            : 'Transaksi Batal Otomatis (2×24 Jam)',
        body: isShippedCase
            ? 'Tenggat konfirmasi 3×24 jam telah terlewati. Transaksi selesai otomatis dan Escrow dicairkan.'
            : 'Tenggat proses 2×24 jam telah terlewati. Transaksi dibatalkan otomatis dan barang tersedia kembali.',
        type: 'escrow',
        relatedId: offer.id,
      );

      return parsed;
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal memproses simulasi tenggat otomatis.',
      );
    }
  }

  String _requireUserId(String actionLabel) {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError(
        'Silakan masuk terlebih dahulu untuk $actionLabel.',
      );
    }
    return userId;
  }

  String _requireParticipant(OfferModel offer, String actionLabel) {
    final userId = _requireUserId(actionLabel);
    if (!offer.isParticipant(userId)) {
      throw StateError('Kamu bukan peserta dalam transaksi ini.');
    }
    return userId;
  }

  String _counterpartyId(OfferModel offer, String activeUserId) {
    return offer.proposerId == activeUserId
        ? offer.targetOwnerId
        : offer.proposerId;
  }

  OfferModel _hydrateOffer(
    Map<String, dynamic> row,
    Map<String, Map<String, dynamic>> profileMap,
  ) {
    final proposerProfile = profileMap[row['proposer_id']?.toString()];
    final targetProfile = profileMap[row['target_owner_id']?.toString()];

    return OfferModel.fromJson({
      ...row,
      'proposer_name': proposerProfile?['full_name'],
      'proposer_city': proposerProfile?['city_label'],
      'target_owner_name': targetProfile?['full_name'],
      'target_owner_city': targetProfile?['city_label'],
    });
  }

  Future<void> _sendNotification({
    required String userId,
    required String title,
    required String body,
    required String type,
    required String relatedId,
  }) async {
    if (userId.isEmpty) return;
    try {
      await _client.from('notifications').insert({
        'user_id': userId,
        'title': title,
        'body': body,
        'type': type,
        'related_id': relatedId,
      });
    } catch (_) {
      // Kegagalan pengiriman notifikasi sekunder tidak menggagalkan transaksi utama.
    }
  }

  Future<void> _bestEffortUpdateItemsStatus(
    OfferModel offer,
    String nextStatus,
  ) async {
    final itemIds = <String>[
      offer.targetItemId,
      if (offer.offeredItemId != null && offer.offeredItemId!.isNotEmpty)
        offer.offeredItemId!,
    ];
    if (itemIds.isEmpty) return;
    try {
      await _client
          .from('items')
          .update({
            'status': nextStatus,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .inFilter('id', itemIds);
    } catch (_) {
      // RLS pada items membatasi update langsung saat barang berstatus reserved.
    }
  }

  Future<void> _bestEffortRemoveStorageFile(String path) async {
    try {
      await _client.storage.from('item-photos').remove([path]);
    } catch (_) {
      // Pembersihan best-effort apabila gagal menghapus file yatim.
    }
  }

  String _validateAndNormalizeImageExtension(String? fileName) {
    if (fileName == null || !fileName.contains('.')) {
      return 'jpg';
    }
    final ext = fileName.split('.').last.toLowerCase();
    if (!_allowedImageExtensions.contains(ext)) {
      throw ArgumentError(
        'Format file tidak didukung. Gunakan gambar JPG, PNG, atau WEBP.',
      );
    }
    return ext == 'jpeg' ? 'jpg' : ext;
  }

  String _mimeTypeForExtension(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  /// Mengambil info publik (`full_name`, `city_label`) dari view `public_profiles`
  /// agar data sensitif (`birth_date`, `phone`, `full_address`) tetap terlindungi.
  Future<Map<String, Map<String, dynamic>>> _fetchPublicProfilesMap(
    List<Map<String, dynamic>> offerRows,
  ) async {
    final userIds = <String>{};
    for (final row in offerRows) {
      final proposerId = row['proposer_id']?.toString();
      final targetOwnerId = row['target_owner_id']?.toString();
      if (proposerId != null && proposerId.isNotEmpty) userIds.add(proposerId);
      if (targetOwnerId != null && targetOwnerId.isNotEmpty) {
        userIds.add(targetOwnerId);
      }
    }

    if (userIds.isEmpty) return const {};

    final profiles = await _client
        .from('public_profiles')
        .select('id, full_name, city_label')
        .inFilter('id', userIds.toList());

    final map = <String, Map<String, dynamic>>{};
    for (final profile in List<Map<String, dynamic>>.from(profiles)) {
      final id = profile['id']?.toString();
      if (id != null && id.isNotEmpty) {
        map[id] = profile;
      }
    }
    return map;
  }
}
