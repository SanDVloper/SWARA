import 'package:swara/core/utils/business_rules.dart';

/// Konstanta tipe transaksi pada tabel `public.offers`.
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

/// Konstanta metode logistik pada `public.items` dan `public.offers`.
class LogisticsType {
  LogisticsType._();

  static const String ekspedisi = 'ekspedisi';
  static const String cod = 'cod';

  static const List<String> all = [ekspedisi, cod];
}

/// Konstanta kanal pembayaran digital simulasi pada `public.offers`.
class PaymentChannel {
  PaymentChannel._();

  static const String qris = 'qris';
  static const String ovo = 'ovo';
  static const String transfer = 'transfer';

  static const List<String> all = [qris, ovo, transfer];

  static String label(String? method) {
    switch (method) {
      case qris:
        return 'QRIS';
      case ovo:
        return 'OVO';
      case transfer:
        return 'Transfer Bank';
      default:
        return '-';
    }
  }
}

/// Ringkasan barang terkait penawaran (target atau barang yang diajukan).
class OfferItemSummary {
  const OfferItemSummary({
    required this.id,
    required this.title,
    required this.estimatedValue,
    this.status = 'available',
    this.logisticsType = LogisticsType.ekspedisi,
    this.ownerId = '',
    this.ownerName,
    this.category = 'fashion',
    this.transactionModes = const [OfferType.barter],
    this.weightKg = 1.0,
    this.isBulky = false,
    this.surveyScore = 0,
    this.cityLabel = 'Singaraja, Buleleng',
    this.photoUrls = const [],
  });

  final String id;
  final String ownerId;
  final String? ownerName;
  final String title;
  final String category;
  final List<String> transactionModes;
  final int estimatedValue;
  final double weightKg;
  final bool isBulky;
  final String status;
  final String logisticsType;
  final int surveyScore;
  final String cityLabel;
  final List<String> photoUrls;

  bool get isAvailable => status == 'available';
  bool get isReserved => status == 'reserved';
  bool get isCompleted => status == 'completed';
  bool get isCodForced =>
      logisticsType == LogisticsType.cod ||
      isBulky ||
      weightKg > BusinessRules.codWeightThresholdKg;

  String? get firstPhotoUrl => photoUrls.isNotEmpty ? photoUrls.first : null;
  String? get photoUrl => firstPhotoUrl;
  bool supportsMode(String mode) => transactionModes.contains(mode);

  factory OfferItemSummary.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photo_urls'];
    final photos = rawPhotos is List
        ? rawPhotos.map((e) => e.toString()).toList()
        : (json['photo_url'] != null
            ? [json['photo_url'].toString()]
            : const <String>[]);

    final rawModes = json['transaction_modes'];
    final modes = rawModes is List
        ? rawModes.map((e) => e.toString()).toList()
        : const <String>[OfferType.barter];

    String? resolvedOwnerName = json['owner_name']?.toString();
    final ownerProfile = json['public_profiles'] ?? json['owner'];
    if (resolvedOwnerName == null && ownerProfile is Map) {
      resolvedOwnerName = ownerProfile['full_name']?.toString();
    }

    return OfferItemSummary(
      id: (json['id'] ?? '').toString(),
      ownerId: (json['owner_id'] ?? '').toString(),
      ownerName: resolvedOwnerName,
      title: (json['title'] ?? 'Barang tanpa judul').toString(),
      category: (json['category'] ?? 'fashion').toString(),
      transactionModes: modes,
      estimatedValue: _parseInt(json['estimated_value']),
      weightKg: _parseDouble(json['weight_kg'], fallback: 1.0),
      isBulky: json['is_bulky'] == true,
      status: (json['status'] ?? 'available').toString(),
      logisticsType: (json['logistics_type'] ?? LogisticsType.ekspedisi)
          .toString(),
      surveyScore: _parseInt(json['survey_score']),
      cityLabel: (json['city_label'] ?? 'Singaraja, Buleleng').toString(),
      photoUrls: photos,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'owner_id': ownerId,
        if (ownerName != null) 'owner_name': ownerName,
        'title': title,
        'category': category,
        'transaction_modes': transactionModes,
        'estimated_value': estimatedValue,
        'weight_kg': weightKg,
        'is_bulky': isBulky,
        'status': status,
        'logistics_type': logisticsType,
        'survey_score': surveyScore,
        'city_label': cityLabel,
        'photo_urls': photoUrls,
      };

  OfferItemSummary copyWith({
    String? id,
    String? ownerId,
    String? ownerName,
    String? title,
    String? category,
    List<String>? transactionModes,
    int? estimatedValue,
    double? weightKg,
    bool? isBulky,
    String? status,
    String? logisticsType,
    int? surveyScore,
    String? cityLabel,
    List<String>? photoUrls,
  }) {
    return OfferItemSummary(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      ownerName: ownerName ?? this.ownerName,
      title: title ?? this.title,
      category: category ?? this.category,
      transactionModes: transactionModes ?? this.transactionModes,
      estimatedValue: estimatedValue ?? this.estimatedValue,
      weightKg: weightKg ?? this.weightKg,
      isBulky: isBulky ?? this.isBulky,
      status: status ?? this.status,
      logisticsType: logisticsType ?? this.logisticsType,
      surveyScore: surveyScore ?? this.surveyScore,
      cityLabel: cityLabel ?? this.cityLabel,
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
    this.logisticsType = LogisticsType.ekspedisi,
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

  bool get isPending => status == OfferStatus.pending;
  bool get isAccepted => status == OfferStatus.accepted;
  bool get isRejected => status == OfferStatus.rejected;
  bool get isCancelledReserved => status == OfferStatus.cancelledReserved;
  bool get isInEscrow => status == OfferStatus.inEscrow;
  bool get isShipped => status == OfferStatus.shipped;
  bool get isCompleted =>
      status == OfferStatus.completed || status == OfferStatus.autoCompleted;
  bool get isDisputed => status == OfferStatus.disputed;
  bool get isAutoCancelled => status == OfferStatus.autoCancelled;

  bool get isBeli => type == OfferType.beli;
  bool get isBarter => type == OfferType.barter;
  bool get isTukarTambah => type == OfferType.tukarTambah;
  bool get isCod => logisticsType == LogisticsType.cod;
  bool get isEscrow => logisticsType == LogisticsType.ekspedisi;
  bool get isBarterOrTradeIn =>
      type == OfferType.barter || type == OfferType.tukarTambah;
  bool get hasSignificantValueGap =>
      valueGapPercent > BusinessRules.valueGapWarningThreshold;
  bool get hasValueGapWarning => hasSignificantValueGap;

  /// Transaksi yang telah disetujui dan memiliki alur lanjut Escrow atau COD.
  bool get canOpenEscrowOrCod =>
      isAccepted ||
      isInEscrow ||
      isShipped ||
      isCompleted ||
      isDisputed ||
      isAutoCancelled;

  /// Barang berat > 5 kg atau bulky wajib memakai COD (bypass Escrow).
  bool get mustUseCod =>
      (targetItem?.isCodForced ?? false) || (offeredItem?.isCodForced ?? false);

  /// Perubahan metode hanya diizinkan saat `accepted` dan belum ada setoran.
  bool get canChangeLogisticsMethod =>
      isAccepted && !proposerPaid && !targetPaid && !mustUseCod;

  /// Jaminan Escrow pihak pengaju:
  /// - `cod`: 0
  /// - `beli`: penuh harga beli (`cashTopup` / estimasi barang target)
  /// - `barter`: 20% estimasi barang yang diajukan
  /// - `tukar_tambah`: 20% estimasi barang yang diajukan + `cashTopup`
  int get effectiveProposerDeposit {
    if (isCod) return 0;
    if (proposerDeposit > 0) return proposerDeposit;
    if (type == OfferType.beli) {
      return cashTopup > 0 ? cashTopup : (targetItem?.estimatedValue ?? 0);
    }
    final baseValue =
        offeredItem?.estimatedValue ?? targetItem?.estimatedValue ?? 0;
    final securityDeposit = (baseValue * 20) ~/ 100;
    if (type == OfferType.tukarTambah) {
      return securityDeposit + cashTopup;
    }
    return securityDeposit;
  }

  /// Jaminan Escrow pemilik barang target (`beli` & `cod` tidak perlu setoran).
  int get effectiveTargetDeposit {
    if (isCod || type == OfferType.beli) return 0;
    if (targetDeposit > 0) return targetDeposit;
    final targetVal = targetItem?.estimatedValue ?? 0;
    return (targetVal * 20) ~/ 100;
  }

  bool get isProposerPaymentSatisfied =>
      effectiveProposerDeposit == 0 || proposerPaid;

  bool get isTargetPaymentSatisfied =>
      effectiveTargetDeposit == 0 || targetPaid;

  bool get isBothEscrowPaid =>
      isProposerPaymentSatisfied && isTargetPaymentSatisfied;

  bool isParticipant(String? userId) {
    if (userId == null || userId.isEmpty) return false;
    return userId == proposerId || userId == targetOwnerId;
  }

  int depositForUser(String? userId) {
    if (userId == proposerId) return effectiveProposerDeposit;
    if (userId == targetOwnerId) return effectiveTargetDeposit;
    return 0;
  }

  bool hasUserPaid(String? userId) {
    if (userId == null || userId.isEmpty) return false;
    if (userId == proposerId) return isProposerPaymentSatisfied;
    if (userId == targetOwnerId) return isTargetPaymentSatisfied;
    return false;
  }

  String get paymentMethodLabel => PaymentChannel.label(paymentMethod);
  String get typeLabel => BusinessRules.transactionModeLabel(type);
  String get logisticsLabel => isCod ? 'COD' : 'Escrow';

  String get statusLabel {
    switch (status) {
      case OfferStatus.pending:
        return 'Menunggu Persetujuan';
      case OfferStatus.accepted:
        return 'Disetujui · Reserved';
      case OfferStatus.rejected:
        return 'Ditolak';
      case OfferStatus.cancelledReserved:
        return 'Batal · Barang Reserved';
      case OfferStatus.inEscrow:
        return 'Dana di Escrow';
      case OfferStatus.shipped:
        return 'Dalam Pengiriman';
      case OfferStatus.completed:
        return 'Selesai';
      case OfferStatus.disputed:
        return 'Sengketa';
      case OfferStatus.autoCancelled:
        return 'Batal Otomatis';
      case OfferStatus.autoCompleted:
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
      type: (json['type'] ?? OfferType.barter).toString(),
      proposerId: (json['proposer_id'] ?? '').toString(),
      targetOwnerId: (json['target_owner_id'] ?? '').toString(),
      targetItemId: (json['target_item_id'] ?? '').toString(),
      offeredItemId: json['offered_item_id']?.toString(),
      cashTopup: _parseInt(json['cash_topup']),
      valueGapPercent: _parseDouble(json['value_gap_percent']),
      logisticsType: (json['logistics_type'] ?? LogisticsType.ekspedisi)
          .toString(),
      status: (json['status'] ?? OfferStatus.pending).toString(),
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

  /// Payload untuk `INSERT` penawaran baru (`T12`) ke tabel `public.offers`.
  Map<String, dynamic> toInsertJson() => {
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
        if (paymentMethod != null && paymentMethod!.isNotEmpty)
          'payment_method': paymentMethod,
      };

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
    String? id,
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
    String? proposerName,
    String? proposerCity,
    String? targetOwnerName,
    String? targetOwnerCity,
  }) {
    return OfferModel(
      id: id ?? this.id,
      type: type,
      proposerId: proposerId,
      targetOwnerId: targetOwnerId,
      targetItemId: targetItemId,
      offeredItemId: offeredItemId,
      cashTopup: cashTopup,
      valueGapPercent: valueGapPercent,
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
      proposerName: proposerName ?? this.proposerName,
      proposerCity: proposerCity ?? this.proposerCity,
      targetOwnerName: targetOwnerName ?? this.targetOwnerName,
      targetOwnerCity: targetOwnerCity ?? this.targetOwnerCity,
    );
  }
}

/// Hasil eksekusi atomik RPC `accept_offer` pada Supabase (T13).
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
      status: (json['status'] ?? OfferStatus.accepted).toString(),
      cancelledCompetingOffers: _parseInt(json['cancelled_competing_offers']),
    );
  }
}

/// Hasil eksekusi RPC `process_expired_offers` pada Supabase (T14).
class ExpiredOffersProcessResult {
  const ExpiredOffersProcessResult({
    required this.autoCancelled,
    required this.autoCompleted,
  });

  final int autoCancelled;
  final int autoCompleted;

  int get totalProcessed => autoCancelled + autoCompleted;

  factory ExpiredOffersProcessResult.fromJson(Map<String, dynamic> json) {
    return ExpiredOffersProcessResult(
      autoCancelled: _parseInt(json['auto_cancelled']),
      autoCompleted: _parseInt(json['auto_completed']),
    );
  }
}

int _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _parseDouble(dynamic value, {double fallback = 0.0}) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}
