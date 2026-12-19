import 'package:swara/core/utils/business_rules.dart';

/// Konstanta status verifikasi KYC pada `public.profiles`.
class KycStatus {
  KycStatus._();

  static const String unverified = 'unverified';
  static const String pending = 'pending';
  static const String verified = 'verified';
  static const String rejected = 'rejected';
}

/// Konstanta status barang pada `public.items`.
class ModerationItemStatus {
  ModerationItemStatus._();

  static const String available = 'available';
  static const String reserved = 'reserved';
  static const String completed = 'completed';
  static const String hidden = 'hidden';
}

/// Data pengajuan KYC pengguna untuk ditinjau Admin Escrow (T15).
class AdminKycSubmission {
  const AdminKycSubmission({
    required this.id,
    required this.fullName,
    required this.cityLabel,
    required this.isUnder17,
    required this.kycStatus,
    this.kycDocType,
    this.kycDocUrl,
    this.birthDate,
    this.phone,
    this.fullAddress,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String cityLabel;
  final bool isUnder17;
  final String kycStatus;
  final String? kycDocType;
  final String? kycDocUrl;
  final String? birthDate;
  final String? phone;
  final String? fullAddress;
  final DateTime? createdAt;

  bool get isPending => kycStatus == KycStatus.pending;
  bool get isVerified => kycStatus == KycStatus.verified;
  bool get isRejected => kycStatus == KycStatus.rejected;
  bool get hasDocUrl => kycDocUrl != null && kycDocUrl!.trim().isNotEmpty;

  String get docTypeLabel {
    switch (kycDocType) {
      case 'kartu_pelajar':
        return 'Kartu Pelajar / KIA (< 17 th)';
      case 'ktp':
        return 'KTP (≥ 17 th)';
      default:
        return isUnder17 ? 'Kartu Pelajar / KIA' : 'KTP';
    }
  }

  String get statusLabel {
    switch (kycStatus) {
      case KycStatus.pending:
        return 'Menunggu Verifikasi';
      case KycStatus.verified:
        return 'Terverifikasi';
      case KycStatus.rejected:
        return 'Ditolak';
      default:
        return 'Belum Verifikasi';
    }
  }

  factory AdminKycSubmission.fromJson(Map<String, dynamic> json) {
    return AdminKycSubmission(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? 'Pengguna SWARA').toString(),
      cityLabel: (json['city_label'] ?? 'Singaraja, Buleleng').toString(),
      isUnder17: json['is_under_17'] == true,
      kycStatus: (json['kyc_status'] ?? KycStatus.unverified).toString(),
      kycDocType: json['kyc_doc_type']?.toString(),
      kycDocUrl: json['kyc_doc_url']?.toString(),
      birthDate: json['birth_date']?.toString(),
      phone: json['phone']?.toString(),
      fullAddress: json['full_address']?.toString(),
      createdAt: _parseDate(json['created_at']),
    );
  }

  AdminKycSubmission copyWith({
    String? kycStatus,
    String? kycDocUrl,
  }) {
    return AdminKycSubmission(
      id: id,
      fullName: fullName,
      cityLabel: cityLabel,
      isUnder17: isUnder17,
      kycStatus: kycStatus ?? this.kycStatus,
      kycDocType: kycDocType,
      kycDocUrl: kycDocUrl ?? this.kycDocUrl,
      birthDate: birthDate,
      phone: phone,
      fullAddress: fullAddress,
      createdAt: createdAt,
    );
  }
}

/// Data ringkas listing barang untuk moderasi Admin Escrow (T15).
class AdminModerationItem {
  const AdminModerationItem({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.category,
    required this.estimatedValue,
    required this.logisticsType,
    required this.surveyScore,
    required this.status,
    this.ownerName,
    this.description = '',
    this.minusNote = '',
    this.cityLabel = 'Singaraja, Buleleng',
    this.photoUrls = const [],
    this.createdAt,
  });

  final String id;
  final String ownerId;
  final String? ownerName;
  final String title;
  final String description;
  final String category;
  final int estimatedValue;
  final String logisticsType;
  final int surveyScore;
  final String minusNote;
  final String cityLabel;
  final String status;
  final List<String> photoUrls;
  final DateTime? createdAt;

  bool get isAvailable => status == ModerationItemStatus.available;
  bool get isReserved => status == ModerationItemStatus.reserved;
  bool get isCompleted => status == ModerationItemStatus.completed;
  bool get isHidden => status == ModerationItemStatus.hidden;

  /// Barang yang sedang `reserved` atau `completed` dikunci dari moderasi langsung
  /// agar transaksi aktif tidak rusak sebelum sengketa/transaksi selesai.
  bool get canBeModerated => isAvailable || isHidden;

  String? get firstPhotoUrl => photoUrls.isNotEmpty ? photoUrls.first : null;
  String get categoryLabel => BusinessRules.categoryLabel(category);

  String get statusLabel {
    switch (status) {
      case ModerationItemStatus.available:
        return 'Aktif (Tersedia)';
      case ModerationItemStatus.reserved:
        return 'Terkunci (Reserved)';
      case ModerationItemStatus.completed:
        return 'Selesai';
      case ModerationItemStatus.hidden:
        return 'Dinonaktifkan';
      default:
        return status;
    }
  }

  factory AdminModerationItem.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photo_urls'];
    final photos = rawPhotos is List
        ? rawPhotos.map((e) => e.toString()).toList()
        : const <String>[];

    return AdminModerationItem(
      id: (json['id'] ?? '').toString(),
      ownerId: (json['owner_id'] ?? '').toString(),
      ownerName: json['owner_name']?.toString(),
      title: (json['title'] ?? 'Barang tanpa judul').toString(),
      description: (json['description'] ?? '').toString(),
      category: (json['category'] ?? 'fashion').toString(),
      estimatedValue: _parseInt(json['estimated_value']),
      logisticsType: (json['logistics_type'] ?? 'ekspedisi').toString(),
      surveyScore: _parseInt(json['survey_score']),
      minusNote: (json['minus_note'] ?? '').toString(),
      cityLabel: (json['city_label'] ?? 'Singaraja, Buleleng').toString(),
      status: (json['status'] ?? ModerationItemStatus.available).toString(),
      photoUrls: photos,
      createdAt: _parseDate(json['created_at']),
    );
  }

  AdminModerationItem copyWith({String? status}) {
    return AdminModerationItem(
      id: id,
      ownerId: ownerId,
      ownerName: ownerName,
      title: title,
      description: description,
      category: category,
      estimatedValue: estimatedValue,
      logisticsType: logisticsType,
      surveyScore: surveyScore,
      minusNote: minusNote,
      cityLabel: cityLabel,
      status: status ?? this.status,
      photoUrls: photoUrls,
      createdAt: createdAt,
    );
  }
}

int _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}
