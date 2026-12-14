/// Aturan bisnis terpusat SWARA (V1) sesuai `docs/PRD.md`.
///
/// Diletakkan di `lib/core/utils/` agar seluruh modul (Auth, Listing, Explore,
/// Transaksi) memakai perhitungan yang 100% konsisten dan mudah diuji.
class BusinessRules {
  BusinessRules._();

  /// Batas maksimal estimasi transaksi untuk pengguna berusia di bawah 17 tahun.
  static const int maxUnder17TransactionValue = 500000;

  /// Ambang persentase selisih nilai barter yang memicu peringatan ketimpangan.
  static const double valueGapWarningThreshold = 20.0;

  /// Batas berat (kg) yang otomatis mengklasifikasikan barang ke logistik COD.
  static const double codWeightThresholdKg = 5.0;

  /// Durasi auto-cancel (48 jam) dan auto-complete (72 jam).
  static const Duration autoCancelDuration = Duration(hours: 48);
  static const Duration autoCompleteDuration = Duration(hours: 72);

  /// Mengecek apakah tanggal lahir termasuk di bawah 17 tahun pada tanggal acuan.
  static bool isUnder17(DateTime birthDate, {DateTime? now}) {
    final today = now ?? DateTime.now();
    int age = today.year - birthDate.year;
    final hasHadBirthdayThisYear =
        today.month > birthDate.month ||
        (today.month == birthDate.month && today.day >= birthDate.day);
    if (!hasHadBirthdayThisYear) {
      age--;
    }
    return age < 17;
  }

  /// Mengecek apakah nominal transaksi masih diizinkan untuk pengguna < 17 tahun.
  static bool isAllowedForAge({
    required bool isUnder17User,
    required int transactionValue,
  }) {
    if (!isUnder17User) return true;
    return transactionValue <= maxUnder17TransactionValue;
  }

  /// Klasifikasi otomatis metode logistik (`'cod'` vs `'ekspedisi'`).
  ///
  /// Barang besar (`isBulky == true`) atau berat > 5 kg otomatis memakai `'cod'`
  /// (melewati Escrow); barang kecil-menengah otomatis `'ekspedisi'` (wajib Escrow).
  static String determineLogisticsType({
    required double weightKg,
    required bool isBulky,
  }) {
    if (isBulky || weightKg > codWeightThresholdKg) {
      return 'cod';
    }
    return 'ekspedisi';
  }

  /// Menghitung persentase ketimpangan nilai antara dua barang barter.
  static double calculateValueGapPercent({
    required int offeredValue,
    required int targetValue,
  }) {
    final maxVal = offeredValue > targetValue ? offeredValue : targetValue;
    if (maxVal <= 0) return 0;
    final diff = (offeredValue - targetValue).abs();
    return (diff / maxVal) * 100.0;
  }

  /// Bernilai `true` jika selisih nilai barter melebihi ambang 20%.
  static bool hasSignificantValueGap({
    required int offeredValue,
    required int targetValue,
  }) {
    return calculateValueGapPercent(
          offeredValue: offeredValue,
          targetValue: targetValue,
        ) >
        valueGapWarningThreshold;
  }

  /// Label ramah pengguna untuk 4 kategori resmi SWARA.
  static String categoryLabel(String categoryKey) {
    switch (categoryKey) {
      case 'fashion':
        return 'Fashion';
      case 'elektronik':
        return 'Elektronik Ringan';
      case 'rumah_tangga':
        return 'Perlengkapan Rumah Tangga';
      case 'hobi':
        return 'Hobi';
      default:
        return categoryKey;
    }
  }

  /// Label ramah pengguna untuk mode transaksi SWARA.
  static String transactionModeLabel(String modeKey) {
    switch (modeKey) {
      case 'barter':
        return 'Barter';
      case 'tukar_tambah':
        return 'Tukar Tambah';
      case 'beli':
        return 'Preloved';
      default:
        return modeKey;
    }
  }
}
