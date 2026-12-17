import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/features/transaction/models/offer_model.dart';

/// Repository transaksi SWARA (satu-satunya lapisan yang mengakses Supabase).
///
/// Pada task T13, repository ini menangani pengambilan daftar penawaran,
/// pemanggilan RPC atomik `accept_offer` untuk penguncian `reserved`,
/// serta penolakan penawaran beserta pengiriman notifikasi.
class TransactionRepository {
  TransactionRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  SupabaseClient get _client {
    if (_overrideClient != null) return _overrideClient;
    if (!SupabaseConfig.isConfigured) {
      throw StateError(
        'Koneksi Supabase belum dikonfigurasi. Periksa file .env terlebih dahulu.',
      );
    }
    return SupabaseConfig.client;
  }

  /// ID pengguna yang sedang login, atau `null` jika belum masuk / mode preview.
  String? get currentUserId {
    if (_overrideClient == null && !SupabaseConfig.isConfigured) {
      return null;
    }
    return _client.auth.currentUser?.id;
  }

  /// Mengambil daftar penawaran masuk & keluar milik pengguna aktif.
  Future<List<OfferModel>> fetchUserOffers() async {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError(
        'Silakan masuk terlebih dahulu untuk melihat daftar penawaran transaksi.',
      );
    }

    try {
      final rows = await _client
          .from('offers')
          .select('''
            *,
            target_item:items!offers_target_item_id_fkey(
              id, title, estimated_value, status, logistics_type, photo_urls
            ),
            offered_item:items!offers_offered_item_id_fkey(
              id, title, estimated_value, status, logistics_type, photo_urls
            )
          ''')
          .or('proposer_id.eq.$userId,target_owner_id.eq.$userId')
          .order('created_at', ascending: false);

      final offerMaps = List<Map<String, dynamic>>.from(rows);
      if (offerMaps.isEmpty) return const [];

      final profileMap = await _fetchPublicProfilesMap(offerMaps);

      return offerMaps.map((row) {
        final proposerProfile = profileMap[row['proposer_id']?.toString()];
        final targetProfile = profileMap[row['target_owner_id']?.toString()];

        return OfferModel.fromJson({
          ...row,
          'proposer_name': proposerProfile?['full_name'],
          'proposer_city': proposerProfile?['city_label'],
          'target_owner_name': targetProfile?['full_name'],
          'target_owner_city': targetProfile?['city_label'],
        });
      }).toList();
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal memuat data penawaran dari server.',
      );
    }
  }

  /// Menyetujui 1 penawaran secara atomik melalui RPC `accept_offer`.
  ///
  /// Di sisi database, RPC ini mengunci kedua barang menjadi `reserved`,
  /// mengubah penawaran lain yang melibatkan barang tersebut menjadi
  /// `cancelled_reserved`, dan mengirim notifikasi ke seluruh pihak terkait.
  Future<AcceptOfferResult> acceptOffer(String offerId) async {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError(
        'Sesi login tidak ditemukan. Silakan masuk kembali untuk menyetujui penawaran.',
      );
    }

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

  /// Menolak penawaran berstatus `pending` oleh pemilik barang target.
  Future<void> rejectOffer({
    required String offerId,
    required String reason,
  }) async {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError(
        'Sesi login tidak ditemukan. Silakan masuk kembali untuk menolak penawaran.',
      );
    }

    try {
      final updated = await _client
          .from('offers')
          .update({
            'status': 'rejected',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', offerId)
          .eq('target_owner_id', userId)
          .eq('status', 'pending')
          .select('id, proposer_id')
          .maybeSingle();

      if (updated == null) {
        throw Exception(
          'Penawaran tidak dapat ditolak karena sudah diproses atau bukan milikmu.',
        );
      }

      final proposerId = updated['proposer_id']?.toString();
      if (proposerId != null && proposerId.isNotEmpty) {
        await _client.from('notifications').insert({
          'user_id': proposerId,
          'title': 'Penawaran Ditolak',
          'body': 'Penawaranmu ditolak oleh pemilik barang. Alasan: $reason',
          'type': 'offer',
          'related_id': offerId,
        });
      }
    } on PostgrestException catch (e) {
      throw Exception(
        e.message.isNotEmpty ? e.message : 'Gagal menolak penawaran.',
      );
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
