import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/features/transaction/models/offer_item_summary.dart';

/// Konstanta tipe transaksi yang didukung tabel `public.offers`.
class OfferType {
  OfferType._();

  static const String beli = 'beli';
  static const String barter = 'barter';
  static const String tukarTambah = 'tukar_tambah';

  static const List<String> all = [beli, barter, tukarTambah];
}

/// Konstanta status penawaran & Escrow pada tabel `public.offers`.
class OfferStatus {
  OfferStatus._();

  static const String pending = 'pending';
  static const String accepted = 'accepted';
  static const String rejected = 'rejected';
  static const String cancelledReserved = 'cancelled_reserved';
  static const String inEscrow = 'in_escrow';
  static const String shipped = 'shipped';
  static const String completed = 'completed';
  static const String disputed = 'disputed';
  static const String autoCancelled = 'auto_cancelled';
  static const String autoCompleted = 'auto_completed';
}

/// Model penawaran transaksi SWARA yang memetakan seluruh kolom tabel `public.offers`.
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
    this.status = OfferStatus.pending,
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

  /// Relasi opsional hasil join item target dan item yang diajukan.
  final OfferItemSummary? targetItem;
  final OfferItemSummary? offeredItem;

  bool get isBeli => type == OfferType.beli;
  bool get isBarter => type == OfferType.barter;
  bool get isTukarTambah => type == OfferType.tukarTambah;
  bool get isCod => logisticsType == 'cod';
  bool get hasValueGapWarning =>
      valueGapPercent > BusinessRules.valueGapWarningThreshold;

  factory OfferModel.fromJson(Map<String, dynamic> json) {
    final targetItemMap = json['target_item'];
    final offeredItemMap = json['offered_item'];

    return OfferModel(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? OfferType.barter).toString(),
      proposerId: (json['proposer_id'] ?? '').toString(),
      targetOwnerId: (json['target_owner_id'] ?? '').toString(),
      targetItemId: (json['target_item_id'] ?? '').toString(),
      offeredItemId: json['offered_item_id']?.toString(),
      cashTopup: (json['cash_topup'] as num?)?.toInt() ?? 0,
      valueGapPercent: (json['value_gap_percent'] as num?)?.toDouble() ?? 0.0,
      logisticsType: (json['logistics_type'] ?? 'ekspedisi').toString(),
      status: (json['status'] ?? OfferStatus.pending).toString(),
      proposerDeposit: (json['proposer_deposit'] as num?)?.toInt() ?? 0,
      proposerPaid: json['proposer_paid'] as bool? ?? false,
      targetDeposit: (json['target_deposit'] as num?)?.toInt() ?? 0,
      targetPaid: json['target_paid'] as bool? ?? false,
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
    );
  }

  /// Payload siap pakai untuk `INSERT` ke `public.offers` saat pengajuan baru (`T12`).
  Map<String, dynamic> toInsertJson() {
    return {
      'type': type,
      'proposer_id': proposerId,
      'target_owner_id': targetOwnerId,
      'target_item_id': targetItemId,
      if (offeredItemId != null && offeredItemId!.isNotEmpty)
        'offered_item_id': offeredItemId,
      'cash_topup': cashTopup,
      'value_gap_percent': double.parse(valueGapPercent.toStringAsFixed(2)),
      'logistics_type': logisticsType,
      'status': status,
    };
  }

  Map<String, dynamic> toJson() {
    return {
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
  }

  OfferModel copyWith({
    String? id,
    String? type,
    String? proposerId,
    String? targetOwnerId,
    String? targetItemId,
    String? offeredItemId,
    int? cashTopup,
    double? valueGapPercent,
    String? logisticsType,
    String? status,
    int? proposerDeposit,
    bool? proposerPaid,
    int? targetDeposit,
    bool? targetPaid,
    String? paymentMethod,
    DateTime? autoCancelAt,
    DateTime? autoCompleteAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    OfferItemSummary? targetItem,
    OfferItemSummary? offeredItem,
  }) {
    return OfferModel(
      id: id ?? this.id,
      type: type ?? this.type,
      proposerId: proposerId ?? this.proposerId,
      targetOwnerId: targetOwnerId ?? this.targetOwnerId,
      targetItemId: targetItemId ?? this.targetItemId,
      offeredItemId: offeredItemId ?? this.offeredItemId,
      cashTopup: cashTopup ?? this.cashTopup,
      valueGapPercent: valueGapPercent ?? this.valueGapPercent,
      logisticsType: logisticsType ?? this.logisticsType,
      status: status ?? this.status,
      proposerDeposit: proposerDeposit ?? this.proposerDeposit,
      proposerPaid: proposerPaid ?? this.proposerPaid,
      targetDeposit: targetDeposit ?? this.targetDeposit,
      targetPaid: targetPaid ?? this.targetPaid,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      autoCancelAt: autoCancelAt ?? this.autoCancelAt,
      autoCompleteAt: autoCompleteAt ?? this.autoCompleteAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      targetItem: targetItem ?? this.targetItem,
      offeredItem: offeredItem ?? this.offeredItem,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }
}
