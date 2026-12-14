/// Model data barang etalase SWARA sesuai tabel `items` di Supabase.
class ItemModel {
  const ItemModel({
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
    this.lat,
    this.lng,
    this.status = 'available',
    this.createdAt,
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
  final Map<String, bool> surveyAnswers;
  final int surveyScore;
  final String minusNote;
  final List<String> photoUrls;
  final String cityLabel;
  final double? lat;
  final double? lng;
  final String status;
  final DateTime? createdAt;

  factory ItemModel.fromJson(Map<String, dynamic> json) {
    final rawAnswers = json['survey_answers'] as Map<String, dynamic>? ?? {};
    final parsedAnswers = rawAnswers.map(
      (key, value) => MapEntry(key, value == true),
    );

    return ItemModel(
      id: json['id']?.toString() ?? '',
      ownerId: json['owner_id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? 'fashion',
      transactionModes: (json['transaction_modes'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      estimatedValue: (json['estimated_value'] as num?)?.toInt() ?? 0,
      weightKg: (json['weight_kg'] as num?)?.toDouble() ?? 0.0,
      isBulky: json['is_bulky'] == true,
      logisticsType: json['logistics_type']?.toString() ?? 'ekspedisi',
      surveyAnswers: parsedAnswers,
      surveyScore: (json['survey_score'] as num?)?.toInt() ?? 0,
      minusNote: json['minus_note']?.toString() ?? '',
      photoUrls: (json['photo_urls'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      cityLabel: json['city_label']?.toString() ?? '',
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      status: json['status']?.toString() ?? 'available',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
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
    };
  }
}
