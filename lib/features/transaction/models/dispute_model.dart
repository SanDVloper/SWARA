/// Konstanta status sengketa pada tabel `public.disputes`.
class DisputeStatus {
  DisputeStatus._();

  static const String open = 'open';
  static const String resolvedRefund = 'resolved_refund';
  static const String resolvedRelease = 'resolved_release';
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
}

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}
