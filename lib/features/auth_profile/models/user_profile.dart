import 'package:swara/core/utils/business_rules.dart';

/// Model profil pengguna SWARA yang memetakan tabel `public.profiles` di Supabase.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    this.email,
    this.role = 'user',
    this.birthDate,
    this.isUnder17 = false,
    this.fullAddress,
    this.phone,
    this.cityLabel = 'Singaraja, Buleleng',
    this.lat,
    this.lng,
    this.kycStatus = 'unverified',
    this.kycDocType,
    this.kycDocUrl,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String? email;
  final String role;
  final DateTime? birthDate;
  final bool isUnder17;
  final String? fullAddress;
  final String? phone;
  final String cityLabel;
  final double? lat;
  final double? lng;
  final String kycStatus;
  final String? kycDocType;
  final String? kycDocUrl;
  final DateTime? createdAt;

  bool get isAdmin => role == 'admin';

  bool get isKycVerified => kycStatus == 'verified';

  /// Jenis dokumen KYC wajib sesuai usia: Kartu Pelajar (<17) atau KTP (>=17).
  String get requiredKycDocType => isUnder17 ? 'kartu_pelajar' : 'ktp';

  String get requiredKycDocLabel =>
      isUnder17 ? 'Kartu Pelajar / KIA' : 'KTP';

  /// Format tanggal ISO `YYYY-MM-DD` agar cocok dengan kolom `date` PostgreSQL.
  static String formatBirthDateIso(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  factory UserProfile.fromJson(Map<String, dynamic> json, {String? email}) {
    final rawBirthDate = json['birth_date'] as String?;
    final parsedBirthDate =
        rawBirthDate != null && rawBirthDate.isNotEmpty
            ? DateTime.tryParse(rawBirthDate)
            : null;

    final computedUnder17 =
        json['is_under_17'] as bool? ??
        (parsedBirthDate != null
            ? BusinessRules.isUnder17(parsedBirthDate)
            : false);

    return UserProfile(
      id: json['id'] as String,
      fullName: (json['full_name'] as String?)?.trim().isNotEmpty == true
          ? (json['full_name'] as String).trim()
          : 'Pengguna SWARA',
      email: email ?? json['email'] as String?,
      role: (json['role'] as String?) ?? 'user',
      birthDate: parsedBirthDate,
      isUnder17: computedUnder17,
      fullAddress: json['full_address'] as String?,
      phone: json['phone'] as String?,
      cityLabel: (json['city_label'] as String?)?.trim().isNotEmpty == true
          ? (json['city_label'] as String).trim()
          : 'Singaraja, Buleleng',
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      kycStatus: (json['kyc_status'] as String?) ?? 'unverified',
      kycDocType: json['kyc_doc_type'] as String?,
      kycDocUrl: json['kyc_doc_url'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'role': role,
      'birth_date': birthDate != null ? formatBirthDateIso(birthDate!) : null,
      'is_under_17': isUnder17,
      'full_address': fullAddress,
      'phone': phone,
      'city_label': cityLabel,
      'lat': lat,
      'lng': lng,
      'kyc_status': kycStatus,
      'kyc_doc_type': kycDocType,
      'kyc_doc_url': kycDocUrl,
    };
  }

  UserProfile copyWith({
    String? id,
    String? fullName,
    String? email,
    String? role,
    DateTime? birthDate,
    bool? isUnder17,
    String? fullAddress,
    String? phone,
    String? cityLabel,
    double? lat,
    double? lng,
    String? kycStatus,
    String? kycDocType,
    String? kycDocUrl,
    DateTime? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role ?? this.role,
      birthDate: birthDate ?? this.birthDate,
      isUnder17: isUnder17 ?? this.isUnder17,
      fullAddress: fullAddress ?? this.fullAddress,
      phone: phone ?? this.phone,
      cityLabel: cityLabel ?? this.cityLabel,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      kycStatus: kycStatus ?? this.kycStatus,
      kycDocType: kycDocType ?? this.kycDocType,
      kycDocUrl: kycDocUrl ?? this.kycDocUrl,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
