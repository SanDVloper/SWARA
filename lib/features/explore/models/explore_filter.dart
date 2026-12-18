/// Model filter pencarian dan penyaringan barang pada layar Beranda / Explore (T06).
class ExploreFilter {
  const ExploreFilter({
    this.searchQuery = '',
    this.category,
    this.transactionMode,
    this.minPrice,
    this.maxPrice,
    this.cityQuery = '',
  });

  final String searchQuery;

  /// Salah satu dari `'fashion'`, `'elektronik'`, `'rumah_tangga'`, `'hobi'`, atau `null` (Semua).
  final String? category;

  /// Salah satu dari `'barter'`, `'tukar_tambah'`, `'beli'`, atau `null` (Semua).
  final String? transactionMode;

  final int? minPrice;
  final int? maxPrice;

  /// Kata kunci kota/kecamatan (mis. `"Singaraja"`).
  final String cityQuery;

  /// Jumlah filter tambahan di luar pencarian judul & chip kategori (untuk badge tombol filter).
  int get advancedFilterCount {
    int count = 0;
    if (transactionMode != null) count++;
    if (minPrice != null || maxPrice != null) count++;
    if (cityQuery.trim().isNotEmpty) count++;
    return count;
  }

  /// Menandakan apakah ada filter aktif (termasuk pencarian / kategori).
  bool get hasAnyFilter =>
      searchQuery.trim().isNotEmpty ||
      category != null ||
      advancedFilterCount > 0;

  ExploreFilter copyWith({
    String? searchQuery,
    String? category,
    bool clearCategory = false,
    String? transactionMode,
    bool clearTransactionMode = false,
    int? minPrice,
    bool clearMinPrice = false,
    int? maxPrice,
    bool clearMaxPrice = false,
    String? cityQuery,
  }) {
    return ExploreFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      category: clearCategory ? null : (category ?? this.category),
      transactionMode: clearTransactionMode
          ? null
          : (transactionMode ?? this.transactionMode),
      minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      cityQuery: cityQuery ?? this.cityQuery,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'searchQuery': searchQuery,
      'category': category,
      'transactionMode': transactionMode,
      'minPrice': minPrice,
      'maxPrice': maxPrice,
      'cityQuery': cityQuery,
    };
  }

  factory ExploreFilter.fromJson(Map<String, dynamic> json) {
    return ExploreFilter(
      searchQuery: (json['searchQuery'] ?? '').toString(),
      category: json['category'] as String?,
      transactionMode: json['transactionMode'] as String?,
      minPrice: (json['minPrice'] as num?)?.toInt(),
      maxPrice: (json['maxPrice'] as num?)?.toInt(),
      cityQuery: (json['cityQuery'] ?? '').toString(),
    );
  }
}
