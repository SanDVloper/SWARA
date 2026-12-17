import 'package:swara/core/utils/business_rules.dart';

/// Ringkasan barang terkait penawaran (target atau barang yang ditawarkan).
class OfferItemSummary {
  const OfferItemSummary({
    required this.id,
    required this.title,
    required this.estimatedValue,
    required this.status,
    required this.logisticsType,
    this.photoUrls = const [],
  });

  final String id;
  final String title;
  final int estimatedValue;
  final String status;
  final String logisticsType;
  final List<String> photoUrls;

  bool get isAvailable => status == 'available';
  bool get isReserved => status == 'reserved';
  String? get firstPhotoUrl => photoUrls.isNotEmpty ? photoUrls.first : null;

  factory OfferItemSummary.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photo_urls'];
    final photos = rawPhotos is List
        ? rawPhotos.map((e) => e.toString()).toList()
        : const <String>[];

    return OfferItemSummary(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Barang tanpa judul').toString(),
      estimatedValue: _parseInt(json['estimated_value']),
      status: (json['status'] ?? 'available').toString(),
      logisticsType: (json['logistics_type'] ?? 'ekspedisi').toString(),
      photoUrls: photos,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'estimated_value': estimatedValue,
        'status': status,
        'logistics_type': logisticsType,
        'photo_urls': photoUrls,
      };

  OfferItemSummary copyWith({
    String? id,
    String? title,
    int? estimatedValue,
    String? status,
    String? logisticsType,
    List<String>? photoUrls,
  }) {
    return OfferItemSummary(
      id: id ?? this.id,
      title: title ?? this.title,
      estimatedValue: estimatedValue ?? this.estimatedValue,
      status: status ?? this.status,
      logisticsType: logisticsType ?? this.logisticsType,
      photoUrls: photoUrls ?? this.photoUrls,
    );
  }
}

/// Representasi data penawaran transaksi pada tabel `public.offers`.
class OfferModel {
  const OfferModel({
    required this.id,
    required this.type,
    required this.proposerId,
    required this.targetOwnerId,
    required this.targetItemId,
    this.offeredItemId,
    this.cashTopup = 0,
    this.valueGapPercent = 0,
    this.logisticsType = 'ekspedisi',
    this.status = 'pending',
    this.proposerDeposit = 0,
    this.proposerPaid = false,
    this.targetDeposit = 0,
    this.targetPaid = false,
    this.paymentMethod,
    this.autoCancelAt,
    this.autoCompleteAt,
    this.createdAt,
    this.updatedAt,
    this.targetItem,
    this.offeredItem,
    this.proposerName,
    this.proposerCity,
    this.targetOwnerName,
    this.targetOwnerCity,
  });

  final String id;
  final String type;
  final String proposerId;
  final String targetOwnerId;
  final String targetItemId;
  final String? offeredItemId;
  final int cashTopup;
  final double valueGapPercent;
  final String logisticsType;
  final String status;
  final int proposerDeposit;
  final bool proposerPaid;
  final int targetDeposit;
  final bool targetPaid;
  final String? paymentMethod;
  final DateTime? autoCancelAt;
  final DateTime? autoCompleteAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  final OfferItemSummary? targetItem;
  final OfferItemSummary? offeredItem;
  final String? proposerName;
  final String? proposerCity;
  final String? targetOwnerName;
  final String? targetOwnerCity;

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';
  bool get isCancelledReserved => status == 'cancelled_reserved';
  bool get isBarterOrTradeIn => type == 'barter' || type == 'tukar_tambah';
  bool get hasSignificantValueGap =>
      valueGapPercent > BusinessRules.valueGapWarningThreshold;

  String get typeLabel => BusinessRules.transactionModeLabel(type);

  String get logisticsLabel => logisticsType == 'cod' ? 'COD' : 'Escrow';

  String get statusLabel {
    switch (status) {
      case 'pending':
        return 'Menunggu Persetujuan';
      case 'accepted':
        return 'Disetujui · Reserved';
      case 'rejected':
        return 'Ditolak';
      case 'cancelled_reserved':
        return 'Batal · Barang Reserved';
      case 'in_escrow':
        return 'Dana di Escrow';
      case 'shipped':
        return 'Dalam Pengiriman';
      case 'completed':
        return 'Selesai';
      case 'disputed':
        return 'Sengketa';
      case 'auto_cancelled':
        return 'Batal Otomatis';
      case 'auto_completed':
        return 'Selesai Otomatis';
      default:
        return status;
    }
  }

  /// Mengecek apakah penawaran dapat disetujui oleh pengguna aktif saat ini.
  bool canBeApprovedBy(String? userId) {
    if (userId == null || userId.isEmpty) return false;
    if (targetOwnerId != userId || !isPending) return false;
    if (targetItem != null && !targetItem!.isAvailable) return false;
    if (offeredItem != null && !offeredItem!.isAvailable) return false;
    return true;
  }

  factory OfferModel.fromJson(Map<String, dynamic> json) {
    final targetItemMap = json['target_item'];
    final offeredItemMap = json['offered_item'];

    return OfferModel(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'barter').toString(),
      proposerId: (json['proposer_id'] ?? '').toString(),
      targetOwnerId: (json['target_owner_id'] ?? '').toString(),
      targetItemId: (json['target_item_id'] ?? '').toString(),
      offeredItemId: json['offered_item_id']?.toString(),
      cashTopup: _parseInt(json['cash_topup']),
      valueGapPercent: _parseDouble(json['value_gap_percent']),
      logisticsType: (json['logistics_type'] ?? 'ekspedisi').toString(),
      status: (json['status'] ?? 'pending').toString(),
      proposerDeposit: _parseInt(json['proposer_deposit']),
      proposerPaid: json['proposer_paid'] == true,
      targetDeposit: _parseInt(json['target_deposit']),
      targetPaid: json['target_paid'] == true,
      paymentMethod: json['payment_method']?.toString(),
      autoCancelAt: _parseDate(json['auto_cancel_at']),
      autoCompleteAt: _parseDate(json['auto_complete_at']),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
      targetItem: targetItemMap is Map<String, dynamic>
          ? OfferItemSummary.fromJson(targetItemMap)
          : null,
      offeredItem: offeredItemMap is Map<String, dynamic>
          ? OfferItemSummary.fromJson(offeredItemMap)
          : null,
      proposerName: json['proposer_name']?.toString(),
      proposerCity: json['proposer_city']?.toString(),
      targetOwnerName: json['target_owner_name']?.toString(),
      targetOwnerCity: json['target_owner_city']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'proposer_id': proposerId,
        'target_owner_id': targetOwnerId,
        'target_item_id': targetItemId,
        'offered_item_id': offeredItemId,
        'cash_topup': cashTopup,
        'value_gap_percent': valueGapPercent,
        'logistics_type': logisticsType,
        'status': status,
        'proposer_deposit': proposerDeposit,
        'proposer_paid': proposerPaid,
        'target_deposit': targetDeposit,
        'target_paid': targetPaid,
        'payment_method': paymentMethod,
        'auto_cancel_at': autoCancelAt?.toIso8601String(),
        'auto_complete_at': autoCompleteAt?.toIso8601String(),
        'created_at': createdAt?.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  OfferModel copyWith({
    String? status,
    DateTime? autoCancelAt,
    DateTime? updatedAt,
    OfferItemSummary? targetItem,
    OfferItemSummary? offeredItem,
    String? proposerName,
    String? proposerCity,
    String? targetOwnerName,
    String? targetOwnerCity,
  }) {
    return OfferModel(
      id: id,
      type: type,
      proposerId: proposerId,
      targetOwnerId: targetOwnerId,
      targetItemId: targetItemId,
      offeredItemId: offeredItemId,
      cashTopup: cashTopup,
      valueGapPercent: valueGapPercent,
      logisticsType: logisticsType,
      status: status ?? this.status,
      proposerDeposit: proposerDeposit,
      proposerPaid: proposerPaid,
      targetDeposit: targetDeposit,
      targetPaid: targetPaid,
      paymentMethod: paymentMethod,
      autoCancelAt: autoCancelAt ?? this.autoCancelAt,
      autoCompleteAt: autoCompleteAt,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      targetItem: targetItem ?? this.targetItem,
      offeredItem: offeredItem ?? this.offeredItem,
      proposerName: proposerName ?? this.proposerName,
      proposerCity: proposerCity ?? this.proposerCity,
      targetOwnerName: targetOwnerName ?? this.targetOwnerName,
      targetOwnerCity: targetOwnerCity ?? this.targetOwnerCity,
    );
  }
}

/// Hasil eksekusi atomik RPC `accept_offer` pada Supabase.
class AcceptOfferResult {
  const AcceptOfferResult({
    required this.offerId,
    required this.status,
    required this.cancelledCompetingOffers,
  });

  final String offerId;
  final String status;
  final int cancelledCompetingOffers;

  factory AcceptOfferResult.fromJson(Map<String, dynamic> json) {
    return AcceptOfferResult(
      offerId: (json['offer_id'] ?? '').toString(),
      status: (json['status'] ?? 'accepted').toString(),
      cancelledCompetingOffers: _parseInt(json['cancelled_competing_offers']),
    );
  }
}

int _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _parseDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0.0;
}

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}
