/// Entity barang untuk modul Explore (T06–T08) yang dipetakan dari tabel `public.items`.
class ExploreItem {
  const ExploreItem({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.description,
    required this.category,
    required this.transactionModes,
    required this.estimatedValue,
    required this.weightKg,
    required this.isBulky,
    required this.logisticsType,
    required this.surveyAnswers,
    required this.surveyScore,
    required this.minusNote,
    required this.photoUrls,
    required this.cityLabel,
    required this.status,
    required this.createdAt,
    this.lat,
    this.lng,
    this.distanceKm,
  });

  final String id;
  final String ownerId;
  final String title;
  final String description;
  final String category;
  final List<String> transactionModes;
  final int estimatedValue;
  final double weightKg;
  final bool isBulky;
  final String logisticsType;
  final Map<String, dynamic> surveyAnswers;
  final int surveyScore;
  final String minusNote;
  final List<String> photoUrls;
  final String cityLabel;
  final double? lat;
  final double? lng;
  final String status;
  final DateTime createdAt;

  /// Estimasi jarak dari posisi pengguna (diisi saat fitur GPS aktif di T07).
  final double? distanceKm;

  /// Mode transaksi utama yang ditampilkan sebagai pill pada kartu produk.
  String get primaryMode =>
      transactionModes.isNotEmpty ? transactionModes.first : 'barter';

  /// URL foto pertama untuk thumbnail kartu produk.
  String? get primaryPhotoUrl => photoUrls.isNotEmpty ? photoUrls.first : null;

  /// Label lokasi ringkas (privasi terjaga: hanya kota/kecamatan + jarak opsional).
  String get displayLocation {
    if (distanceKm != null) {
      return '$cityLabel · ${distanceKm!.toStringAsFixed(1)} km';
    }
    return cityLabel;
  }

  factory ExploreItem.fromJson(Map<String, dynamic> json) {
    final rawModes = json['transaction_modes'];
    final modes = rawModes is List
        ? rawModes.map((e) => e.toString()).toList()
        : <String>['barter'];

    final rawPhotos = json['photo_urls'];
    final photos = rawPhotos is List
        ? rawPhotos.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    final rawSurvey = json['survey_answers'];
    final surveyMap = rawSurvey is Map
        ? Map<String, dynamic>.from(rawSurvey)
        : <String, dynamic>{};

    return ExploreItem(
      id: (json['id'] ?? '').toString(),
      ownerId: (json['owner_id'] ?? '').toString(),
      title: (json['title'] ?? 'Tanpa Judul').toString(),
      description: (json['description'] ?? '').toString(),
      category: (json['category'] ?? 'fashion').toString(),
      transactionModes: modes.isEmpty ? ['barter'] : modes,
      estimatedValue: (json['estimated_value'] as num?)?.toInt() ?? 0,
      weightKg: (json['weight_kg'] as num?)?.toDouble() ?? 1.0,
      isBulky: json['is_bulky'] == true,
      logisticsType: (json['logistics_type'] ?? 'ekspedisi').toString(),
      surveyAnswers: surveyMap,
      surveyScore: (json['survey_score'] as num?)?.toInt() ?? 0,
      minusNote: (json['minus_note'] ?? '').toString(),
      photoUrls: photos,
      cityLabel: (json['city_label'] ?? 'Singaraja, Buleleng').toString(),
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      status: (json['status'] ?? 'available').toString(),
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'owner_id': ownerId,
      'title': title,
      'description': description,
      'category': category,
      'transaction_modes': transactionModes,
      'estimated_value': estimatedValue,
      'weight_kg': weightKg,
      'is_bulky': isBulky,
      'logistics_type': logisticsType,
      'survey_answers': surveyAnswers,
      'survey_score': surveyScore,
      'minus_note': minusNote,
      'photo_urls': photoUrls,
      'city_label': cityLabel,
      'lat': lat,
      'lng': lng,
      'status': status,
      'created_at': createdAt.toIso8601String(),
    };
  }

  ExploreItem copyWith({double? distanceKm}) {
    return ExploreItem(
      id: id,
      ownerId: ownerId,
      title: title,
      description: description,
      category: category,
      transactionModes: transactionModes,
      estimatedValue: estimatedValue,
      weightKg: weightKg,
      isBulky: isBulky,
      logisticsType: logisticsType,
      surveyAnswers: surveyAnswers,
      surveyScore: surveyScore,
      minusNote: minusNote,
      photoUrls: photoUrls,
      cityLabel: cityLabel,
      lat: lat,
      lng: lng,
      status: status,
      createdAt: createdAt,
      distanceKm: distanceKm ?? this.distanceKm,
    );
  }
}
