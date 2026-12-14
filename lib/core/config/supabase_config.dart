import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Konfigurasi terpusat untuk inisialisasi dan akses Supabase Client.
///
/// Seluruh kredensial dibaca dari file `.env` (yang diabaikan oleh `.gitignore`),
/// sehingga tidak pernah ada API key atau URL rahasia yang ditulis langsung di kode.
class SupabaseConfig {
  SupabaseConfig._();

  static bool _isInitialized = false;

  /// Menandakan apakah kredensial Supabase pada `.env` sudah terisi valid
  /// dan `Supabase.initialize` berhasil dijalankan.
  static bool get isConfigured => _isInitialized;

  /// Mengambil instance `SupabaseClient` yang siap digunakan di lapisan Repository.
  static SupabaseClient get client {
    if (!_isInitialized) {
      throw StateError(
        'Supabase belum terinisialisasi. Pastikan file .env berisi '
        'SUPABASE_URL dan SUPABASE_ANON_KEY yang valid, lalu panggil '
        'SupabaseConfig.initialize() di main.dart.',
      );
    }
    return Supabase.instance.client;
  }

  /// Memuat `.env` dan menginisialisasi `Supabase`.
  ///
  /// Mengembalikan `true` jika berhasil terhubung, atau `false` jika `.env`
  /// belum diisi dengan nilai proyek Supabase asli.
  static Future<bool> initialize() async {
    if (_isInitialized) return true;

    try {
      await dotenv.load(fileName: '.env');
    } catch (e) {
      debugPrint('SWARA: File .env tidak ditemukan atau gagal dimuat ($e).');
      return false;
    }

    final url = dotenv.env['SUPABASE_URL']?.trim() ?? '';
    final key =
        (dotenv.env['SUPABASE_PUBLISHABLE_KEY'] ??
                dotenv.env['SUPABASE_ANON_KEY'] ??
                '')
            .trim();

    final hasValidUrl =
        url.startsWith('https://') && !url.contains('your-project-id');
    final hasValidKey =
        key.isNotEmpty && !key.contains('your-supabase-anon-key');

    if (!hasValidUrl || !hasValidKey) {
      debugPrint(
        'SWARA: SUPABASE_URL / SUPABASE_ANON_KEY di .env masih placeholder.',
      );
      return false;
    }

    await Supabase.initialize(url: url, publishableKey: key);
    _isInitialized = true;
    return true;
  }
}
