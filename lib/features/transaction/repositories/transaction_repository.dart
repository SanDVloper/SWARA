import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/features/transaction/models/offer_item_summary.dart';
import 'package:swara/features/transaction/models/offer_model.dart';

/// Repository modul transaksi untuk akses data Supabase (`public.items`,
/// `public.profiles`, `public.offers`) dengan fallback dummy lokal terisolasi.
class TransactionRepository {
  TransactionRepository({SupabaseClient? client}) : _injectedClient = client;

  final SupabaseClient? _injectedClient;
  final List<OfferModel> _dummyOffers = [];

  static const String _dummyUserId = 'demo-user-intan';

  bool get _useFallback {
    if (_injectedClient != null) {
      return _injectedClient.auth.currentUser == null;
    }
    if (!SupabaseConfig.isConfigured) return true;
    return SupabaseConfig.client.auth.currentUser == null;
  }

  SupabaseClient get _client => _injectedClient ?? SupabaseConfig.client;

  /// Mengembalikan `true` jika berjalan memakai data dummy lokal (tanpa Supabase/login).
  bool get isUsingFallback => _useFallback;

  /// Mengambil ID pengguna aktif (atau ID dummy saat mode preview).
  String getCurrentUserId() {
    if (_useFallback) return _dummyUserId;
    return _client.auth.currentUser!.id;
  }

  /// Mengecek status usia `< 17` tahun pengguna aktif untuk batas transaksi Rp 500.000.
  Future<bool> isCurrentUserUnder17() async {
    if (_useFallback) return false;

    final userId = getCurrentUserId();
    final row = await _client
        .from('profiles')
        .select('is_under_17, birth_date')
        .eq('id', userId)
        .maybeSingle();

    if (row == null) return false;
    if (row['is_under_17'] is bool) {
      return row['is_under_17'] as bool;
    }

    final rawBirthDate = row['birth_date']?.toString();
    if (rawBirthDate != null && rawBirthDate.isNotEmpty) {
      final birthDate = DateTime.tryParse(rawBirthDate);
      if (birthDate != null) {
        return BusinessRules.isUnder17(birthDate);
      }
    }
    return false;
  }

  /// Mengambil daftar barang milik pengguna yang berstatus `available`.
  ///
  /// Barang yang masih terlibat penawaran `pending` tetap dimuat agar mendukung
  /// penawaran ganda selama belum dikunci menjadi `reserved`.
  Future<List<OfferItemSummary>> getMyAvailableItems() async {
    if (_useFallback) {
      return _dummyMyItems();
    }

    final userId = getCurrentUserId();
    final rows = await _client
        .from('items')
        .select(
          'id, owner_id, title, category, transaction_modes, estimated_value, '
          'weight_kg, is_bulky, logistics_type, survey_score, photo_urls, '
          'city_label, status',
        )
        .eq('owner_id', userId)
        .eq('status', 'available')
        .order('created_at', ascending: false);

    return (rows as List)
        .map((row) => OfferItemSummary.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  /// Mengambil detail barang target berdasarkan ID (beserta nama publik pemilik).
  Future<OfferItemSummary?> getTargetItemById(String itemId) async {
    if (_useFallback) {
      return getDummyTargetItem(itemId: itemId);
    }

    final row = await _client
        .from('items')
        .select(
          'id, owner_id, title, category, transaction_modes, estimated_value, '
          'weight_kg, is_bulky, logistics_type, survey_score, photo_urls, '
          'city_label, status',
        )
        .eq('id', itemId)
        .maybeSingle();

    if (row == null) return null;

    final itemMap = Map<String, dynamic>.from(row);
    final ownerId = itemMap['owner_id']?.toString();
    if (ownerId != null && ownerId.isNotEmpty) {
      final ownerRow = await _client
          .from('public_profiles')
          .select('full_name')
          .eq('id', ownerId)
          .maybeSingle();
      if (ownerRow != null) {
        itemMap['owner_name'] = ownerRow['full_name'];
      }
    }

    return OfferItemSummary.fromJson(itemMap);
  }

  /// Menyimpan pengajuan penawaran baru (`beli`, `barter`, atau `tukar_tambah`)
  /// ke tabel `public.offers` dengan status awal `pending`.
  Future<OfferModel> createOffer({
    required OfferItemSummary targetItem,
    required String type,
    OfferItemSummary? offeredItem,
    int cashTopup = 0,
  }) async {
    final proposerId = getCurrentUserId();
    final valueGapPercent = offeredItem == null
        ? 0.0
        : BusinessRules.calculateValueGapPercent(
            offeredValue: offeredItem.estimatedValue,
            targetValue: targetItem.estimatedValue,
          );

    final targetLogistics = BusinessRules.determineLogisticsType(
      weightKg: targetItem.weightKg,
      isBulky: targetItem.isBulky,
    );
    final offeredLogistics = offeredItem == null
        ? 'ekspedisi'
        : BusinessRules.determineLogisticsType(
            weightKg: offeredItem.weightKg,
            isBulky: offeredItem.isBulky,
          );
    final logisticsType =
        (targetLogistics == 'cod' || offeredLogistics == 'cod')
        ? 'cod'
        : 'ekspedisi';

    final draftOffer = OfferModel(
      id: '',
      type: type,
      proposerId: proposerId,
      targetOwnerId: targetItem.ownerId,
      targetItemId: targetItem.id,
      offeredItemId: offeredItem?.id,
      cashTopup: cashTopup,
      valueGapPercent: valueGapPercent,
      logisticsType: logisticsType,
      status: OfferStatus.pending,
      targetItem: targetItem,
      offeredItem: offeredItem,
    );

    if (_useFallback) {
      final created = draftOffer.copyWith(
        id: 'dummy-offer-${_dummyOffers.length + 1}',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _dummyOffers.insert(0, created);
      return created;
    }

    final inserted = await _client
        .from('offers')
        .insert(draftOffer.toInsertJson())
        .select()
        .single();

    return OfferModel.fromJson(
      Map<String, dynamic>.from(inserted),
    ).copyWith(targetItem: targetItem, offeredItem: offeredItem);
  }

  /// Daftar penawaran dummy yang dibuat selama mode fallback untuk keperluan uji lokal.
  List<OfferModel> get dummySubmittedOffers => List.unmodifiable(_dummyOffers);

  /// Contoh barang target lokal jika screen dibuka tanpa argumen atau tanpa login.
  OfferItemSummary getDummyTargetItem({String itemId = 'demo-target-1'}) {
    return OfferItemSummary(
      id: itemId,
      ownerId: 'demo-owner-guntur',
      ownerName: 'Guntur Putra',
      title: 'Keychron K2 Mechanical Keyboard',
      category: 'elektronik',
      transactionModes: const [
        OfferType.barter,
        OfferType.tukarTambah,
        OfferType.beli,
      ],
      estimatedValue: 650000,
      weightKg: 1.1,
      isBulky: false,
      logisticsType: 'ekspedisi',
      surveyScore: 95,
      cityLabel: 'Singaraja · 1.2 km',
      status: 'available',
    );
  }

  List<OfferItemSummary> _dummyMyItems() {
    return const [
      OfferItemSummary(
        id: 'demo-my-item-1',
        ownerId: _dummyUserId,
        ownerName: 'Intan Lestari',
        title: 'Jaket Denim Vintage Oversize',
        category: 'fashion',
        transactionModes: [OfferType.barter, OfferType.tukarTambah],
        estimatedValue: 280000,
        weightKg: 0.8,
        isBulky: false,
        logisticsType: 'ekspedisi',
        surveyScore: 92,
        cityLabel: 'Singaraja, Buleleng',
        status: 'available',
      ),
      OfferItemSummary(
        id: 'demo-my-item-2',
        ownerId: _dummyUserId,
        ownerName: 'Intan Lestari',
        title: 'Headphone Sony WH-CH520',
        category: 'elektronik',
        transactionModes: [
          OfferType.barter,
          OfferType.tukarTambah,
          OfferType.beli,
        ],
        estimatedValue: 580000,
        weightKg: 0.5,
        isBulky: false,
        logisticsType: 'ekspedisi',
        surveyScore: 94,
        cityLabel: 'Singaraja, Buleleng',
        status: 'available',
      ),
      OfferItemSummary(
        id: 'demo-my-item-3',
        ownerId: _dummyUserId,
        ownerName: 'Intan Lestari',
        title: 'Lampu Meja Belajar Minimalis',
        category: 'rumah_tangga',
        transactionModes: [OfferType.barter, OfferType.beli],
        estimatedValue: 160000,
        weightKg: 1.4,
        isBulky: false,
        logisticsType: 'ekspedisi',
        surveyScore: 88,
        cityLabel: 'Singaraja, Buleleng',
        status: 'available',
      ),
    ];
  }
}
