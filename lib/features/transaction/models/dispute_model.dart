import 'package:swara/features/transaction/models/offer_model.dart';

/// Konstanta status sengketa pada tabel `public.disputes`.
class DisputeStatus {
  DisputeStatus._();

  static const String open = 'open';
  static const String resolvedRefund = 'resolved_refund';
  static const String resolvedRelease = 'resolved_release';

  static const List<String> resolutions = [resolvedRefund, resolvedRelease];
}

/// Representasi data sengketa transaksi pada tabel `public.disputes` (T14/T15).
class DisputeModel {
  const DisputeModel({
    required this.id,
    required this.offerId,
    required this.reporterId,
    required this.reason,
    this.evidencePhotoUrl,
    this.status = DisputeStatus.open,
    this.adminNote,
    this.resolvedBy,
    this.createdAt,
    this.resolvedAt,
    this.reporterName,
    this.offer,
  });

  final String id;
  final String offerId;
  final String reporterId;
  final String reason;
  final String? evidencePhotoUrl;
  final String status;
  final String? adminNote;
  final String? resolvedBy;
  final DateTime? createdAt;
  final DateTime? resolvedAt;

  /// Metadata tampilan opsional hasil join untuk Panel Admin Escrow (T15).
  final String? reporterName;
  final OfferModel? offer;

  bool get isOpen => status == DisputeStatus.open;
  bool get isResolvedRefund => status == DisputeStatus.resolvedRefund;
  bool get isResolvedRelease => status == DisputeStatus.resolvedRelease;
  bool get hasEvidencePhoto =>
      evidencePhotoUrl != null && evidencePhotoUrl!.trim().isNotEmpty;

  String get statusLabel {
    switch (status) {
      case DisputeStatus.open:
        return 'Menunggu Putusan Admin Escrow';
      case DisputeStatus.resolvedRefund:
        return 'Diputus: Refund ke Pembeli/Pengaju';
      case DisputeStatus.resolvedRelease:
        return 'Diputus: Dana Escrow Dicairkan';
      default:
        return status;
    }
  }

  factory DisputeModel.fromJson(Map<String, dynamic> json) {
    final offerMap = json['offer'];
    return DisputeModel(
      id: (json['id'] ?? '').toString(),
      offerId: (json['offer_id'] ?? '').toString(),
      reporterId: (json['reporter_id'] ?? '').toString(),
      reason: (json['reason'] ?? '').toString(),
      evidencePhotoUrl: json['evidence_photo_url']?.toString(),
      status: (json['status'] ?? DisputeStatus.open).toString(),
      adminNote: json['admin_note']?.toString(),
      resolvedBy: json['resolved_by']?.toString(),
      createdAt: _parseDate(json['created_at']),
      resolvedAt: _parseDate(json['resolved_at']),
      reporterName: json['reporter_name']?.toString(),
      offer: offerMap is Map<String, dynamic>
          ? OfferModel.fromJson(offerMap)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'offer_id': offerId,
        'reporter_id': reporterId,
        'reason': reason,
        'evidence_photo_url': evidencePhotoUrl,
        'status': status,
        'admin_note': adminNote,
        'resolved_by': resolvedBy,
        'created_at': createdAt?.toIso8601String(),
        'resolved_at': resolvedAt?.toIso8601String(),
      };

  DisputeModel copyWith({
    String? status,
    String? adminNote,
    String? resolvedBy,
    DateTime? resolvedAt,
    String? reporterName,
    OfferModel? offer,
  }) {
    return DisputeModel(
      id: id,
      offerId: offerId,
      reporterId: reporterId,
      reason: reason,
      evidencePhotoUrl: evidencePhotoUrl,
      status: status ?? this.status,
      adminNote: adminNote ?? this.adminNote,
      resolvedBy: resolvedBy ?? this.resolvedBy,
      createdAt: createdAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      reporterName: reporterName ?? this.reporterName,
      offer: offer ?? this.offer,
    );
  }
}

/// Hasil eksekusi atomik RPC `resolve_dispute` oleh Admin Escrow (T15).
class DisputeResolutionResult {
  const DisputeResolutionResult({
    required this.disputeId,
    required this.resolution,
  });

  final String disputeId;
  final String resolution;

  bool get isRefund => resolution == DisputeStatus.resolvedRefund;

  factory DisputeResolutionResult.fromJson(Map<String, dynamic> json) {
    return DisputeResolutionResult(
      disputeId: (json['dispute_id'] ?? '').toString(),
      resolution: (json['resolution'] ?? '').toString(),
    );
  }
}

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}
