import 'package:intl/intl.dart';

/// Utilitas format mata uang Rupiah untuk tampilan harga dan estimasi nilai SWARA.
class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _rupiah = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  /// Contoh: `280000` -> `"Rp 280.000"`
  static String formatRupiah(num amount) => _rupiah.format(amount);

  /// Contoh: `280000` -> `"Est. Rp 280.000"`
  static String formatEstimated(num amount) => 'Est. ${_rupiah.format(amount)}';
}
