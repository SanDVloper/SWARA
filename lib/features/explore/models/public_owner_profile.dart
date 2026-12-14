/// Data profil publik pemilik barang dari view `public.public_profiles`.
///
/// Hanya memuat informasi aman (nama, kota/kecamatan, status KYC) agar
/// data pribadi (TTL, alamat lengkap, no. HP, dokumen KYC) tetap terlindungi.
class PublicOwnerProfile {
  const PublicOwnerProfile({
    required this.id,
    required this.fullName,
    required this.cityLabel,
    required this.kycStatus,
  });

  final String id;
  final String fullName;
  final String cityLabel;
  final String kycStatus;

  bool get isVerified => kycStatus == 'verified';

  String get kycBadgeLabel {
    switch (kycStatus) {
      case 'verified':
        return 'Terverifikasi KYC';
      case 'pending':
        return 'KYC Diproses';
      default:
        return 'Belum KYC';
    }
  }

  factory PublicOwnerProfile.fromJson(Map<String, dynamic> json) {
    return PublicOwnerProfile(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? 'Pengguna SWARA').toString(),
      cityLabel: (json['city_label'] ?? 'Singaraja, Buleleng').toString(),
      kycStatus: (json['kyc_status'] ?? 'unverified').toString(),
    );
  }
}
