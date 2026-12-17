/// Model ringkas barang untuk kebutuhan pengajuan penawaran (`T12`) dan daftar transaksi.
///
/// Memetakan kolom penting dari tabel `public.items` (serta nama pemilik opsional
/// dari view `public_profiles`) agar modul `transaction` tetap mandiri tanpa
/// bergantung langsung ke model modul `listing`/`explore`.
class OfferItemSummary {
  const OfferItemSummary({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.category,
    required this.transactionModes,
    required this.estimatedValue,
    required this.logisticsType,
    this.ownerName,
    this.weightKg = 1.0,
    this.isBulky = false,
    this.surveyScore = 0,
    this.photoUrl,
    this.cityLabel = 'Singaraja, Buleleng',
    this.status = 'available',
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
  final String logisticsType;
  final int surveyScore;
  final String? photoUrl;
  final String cityLabel;
  final String status;

  bool get isAvailable => status == 'available';
  bool get isReserved => status == 'reserved';
  bool supportsMode(String mode) => transactionModes.contains(mode);

  factory OfferItemSummary.fromJson(Map<String, dynamic> json) {
    final rawModes = json['transaction_modes'];
    final modes = rawModes is List
        ? rawModes.map((e) => e.toString()).toList()
        : <String>['barter'];

    final rawPhotos = json['photo_urls'];
    String? firstPhoto;
    if (rawPhotos is List && rawPhotos.isNotEmpty) {
      firstPhoto = rawPhotos.first?.toString();
    } else if (json['photo_url'] != null) {
      firstPhoto = json['photo_url'].toString();
    }

    String? resolvedOwnerName = json['owner_name']?.toString();
    final ownerProfile = json['public_profiles'] ?? json['owner'];
    if (resolvedOwnerName == null && ownerProfile is Map<String, dynamic>) {
      resolvedOwnerName = ownerProfile['full_name']?.toString();
    }

    return OfferItemSummary(
      id: (json['id'] ?? '').toString(),
      ownerId: (json['owner_id'] ?? '').toString(),
      ownerName: resolvedOwnerName,
      title: (json['title'] ?? '').toString(),
      category: (json['category'] ?? 'fashion').toString(),
      transactionModes: modes,
      estimatedValue: (json['estimated_value'] as num?)?.toInt() ?? 0,
      weightKg: (json['weight_kg'] as num?)?.toDouble() ?? 1.0,
      isBulky: json['is_bulky'] as bool? ?? false,
      logisticsType: (json['logistics_type'] ?? 'ekspedisi').toString(),
      surveyScore: (json['survey_score'] as num?)?.toInt() ?? 0,
      photoUrl: firstPhoto,
      cityLabel: (json['city_label'] ?? 'Singaraja, Buleleng').toString(),
      status: (json['status'] ?? 'available').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'owner_id': ownerId,
      if (ownerName != null) 'owner_name': ownerName,
      'title': title,
      'category': category,
      'transaction_modes': transactionModes,
      'estimated_value': estimatedValue,
      'weight_kg': weightKg,
      'is_bulky': isBulky,
      'logistics_type': logisticsType,
      'survey_score': surveyScore,
      'photo_urls': photoUrl != null ? [photoUrl] : <String>[],
      'city_label': cityLabel,
      'status': status,
    };
  }
}
