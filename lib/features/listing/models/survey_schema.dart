import 'package:swara/core/utils/business_rules.dart';

/// Satu item pertanyaan pada Validation Survey.
class SurveyQuestion {
  const SurveyQuestion({
    required this.id,
    required this.question,
    this.isRequired = true,
  });

  final String id;
  final String question;
  final bool isRequired;
}

/// Skema Validation Survey dinamis per kategori barang SWARA (T09).
///
/// Menyediakan daftar pertanyaan sesuai 4 kategori resmi (`fashion`,
/// `elektronik`, `rumah_tangga`, `hobi`), perhitungan skor kondisi (0-100),
/// serta penentuan otomatis metode logistik (`ekspedisi` vs `cod`).
class SurveySchema {
  SurveySchema._();

  static const List<String> supportedCategories = [
    'fashion',
    'elektronik',
    'rumah_tangga',
    'hobi',
  ];

  static const Map<String, List<SurveyQuestion>> _questionsByCategory = {
    'fashion': [
      SurveyQuestion(
        id: 'no_stain_or_tear',
        question: 'Tidak ada noda permanen, robekan, atau lubang pada bahan',
      ),
      SurveyQuestion(
        id: 'zipper_button_ok',
        question: 'Resleting, kancing, dan jahitan utama masih berfungsi baik',
      ),
      SurveyQuestion(
        id: 'color_not_faded',
        question: 'Warna masih layak dan tidak pudar parah',
      ),
      SurveyQuestion(
        id: 'freshly_washed',
        question: 'Barang sudah dicuci bersih dan siap pakai',
      ),
    ],
    'elektronik': [
      SurveyQuestion(
        id: 'powers_on',
        question: 'Perangkat menyala normal tanpa mati mendadak',
      ),
      SurveyQuestion(
        id: 'ports_and_buttons_ok',
        question: 'Semua port pengisian daya, tombol, dan layar berfungsi',
      ),
      SurveyQuestion(
        id: 'battery_healthy',
        question: 'Baterai masih tahan normal (tidak kembung/bocor)',
      ),
      SurveyQuestion(
        id: 'no_water_damage',
        question: 'Belum pernah terkena air atau servis berat',
      ),
    ],
    'rumah_tangga': [
      SurveyQuestion(
        id: 'structure_sturdy',
        question: 'Struktur barang kokoh, tidak retak, dan tidak goyang',
      ),
      SurveyQuestion(
        id: 'functions_well',
        question: 'Fungsi utama berjalan normal sesuai kegunaan',
      ),
      SurveyQuestion(
        id: 'complete_parts',
        question: 'Komponen atau aksesoris utama masih lengkap',
      ),
      SurveyQuestion(
        id: 'clean_condition',
        question: 'Sudah dibersihkan dan bebas karat/jamur parah',
      ),
    ],
    'hobi': [
      SurveyQuestion(
        id: 'authentic_item',
        question: 'Barang asli/original sesuai keterangan (bukan tiruan)',
      ),
      SurveyQuestion(
        id: 'complete_accessories',
        question: 'Kelengkapan utama (kotak/part/buku panduan) masih ada',
      ),
      SurveyQuestion(
        id: 'playable_or_usable',
        question: 'Masih berfungsi baik untuk dimainkan atau dikoleksi',
      ),
      SurveyQuestion(
        id: 'no_major_defect',
        question: 'Tidak ada kerusakan besar yang mengganggu fungsi',
      ),
    ],
  };

  /// Mengembalikan daftar pertanyaan survey untuk [categoryKey].
  static List<SurveyQuestion> questionsFor(String categoryKey) {
    return _questionsByCategory[categoryKey] ?? const [];
  }

  /// Menghitung skor Validation Survey (0–100) dari jawaban checklist.
  static int calculateScore(
    String categoryKey,
    Map<String, bool> answers,
  ) {
    final questions = questionsFor(categoryKey);
    if (questions.isEmpty) return 0;

    int passedCount = 0;
    for (final q in questions) {
      if (answers[q.id] == true) {
        passedCount++;
      }
    }
    return ((passedCount / questions.length) * 100).round();
  }

  /// Menentukan metode logistik otomatis (`'cod'` vs `'ekspedisi'`).
  ///
  /// Berat > 5 kg atau barang berukuran besar (`isBulky == true`) otomatis
  /// memilih `'cod'`; selain itu memilih `'ekspedisi'`.
  static String determineLogistics({
    required double weightKg,
    required bool isBulky,
  }) {
    return BusinessRules.determineLogisticsType(
      weightKg: weightKg,
      isBulky: isBulky,
    );
  }
}
