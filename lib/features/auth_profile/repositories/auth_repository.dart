import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/features/auth_profile/models/user_profile.dart';

/// Hasil proses registrasi akun baru.
class RegisterResult {
  const RegisterResult({
    this.profile,
    required this.requiresEmailConfirmation,
  });

  final UserProfile? profile;
  final bool requiresEmailConfirmation;
}

/// Exception khusus modul Auth dengan pesan ramah Bahasa Indonesia.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Lapisan Repository yang menangani seluruh akses Supabase Auth & tabel `profiles`.
///
/// Sesuai arsitektur `Screen -> Provider -> Repository`, hanya kelas ini yang
/// boleh berinteraksi langsung dengan `SupabaseConfig.client` untuk fitur Auth.
class AuthRepository {
  bool get isBackendReady => SupabaseConfig.isConfigured;

  SupabaseClient get _client {
    if (!SupabaseConfig.isConfigured) {
      throw const AuthFailure(
        'Koneksi Supabase belum aktif. Periksa file .env lalu muat ulang aplikasi.',
      );
    }
    return SupabaseConfig.client;
  }

  /// Stream perubahan status autentikasi dari Supabase Auth.
  Stream<AuthState> get onAuthStateChange {
    if (!isBackendReady) {
      return const Stream<AuthState>.empty();
    }
    return _client.auth.onAuthStateChange;
  }

  /// Mengambil profil pengguna yang sedang login dari tabel `public.profiles`.
  Future<UserProfile?> getCurrentProfile() async {
    if (!isBackendReady) return null;

    final authUser = _client.auth.currentUser;
    if (authUser == null) return null;

    try {
      final data = await _client
          .from('profiles')
          .select()
          .eq('id', authUser.id)
          .maybeSingle();

      if (data != null) {
        return UserProfile.fromJson(data, email: authUser.email);
      }

      // Fallback aman bila baris profiles belum sempat dibuat oleh trigger.
      final metadata = authUser.userMetadata ?? const <String, dynamic>{};
      final rawBirthDate = metadata['birth_date'] as String?;
      final parsedBirthDate =
          rawBirthDate != null ? DateTime.tryParse(rawBirthDate) : null;
      final isUnder17 = parsedBirthDate != null
          ? BusinessRules.isUnder17(parsedBirthDate)
          : false;

      final fallback = UserProfile(
        id: authUser.id,
        fullName: (metadata['full_name'] as String?)?.trim().isNotEmpty == true
            ? (metadata['full_name'] as String).trim()
            : (authUser.email?.split('@').first ?? 'Pengguna SWARA'),
        email: authUser.email,
        birthDate: parsedBirthDate,
        isUnder17: isUnder17,
        cityLabel:
            (metadata['city_label'] as String?)?.trim().isNotEmpty == true
            ? (metadata['city_label'] as String).trim()
            : 'Singaraja, Buleleng',
      );

      await _client.from('profiles').upsert(fallback.toJson());
      return fallback;
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthError(e.message));
    } on PostgrestException catch (e) {
      throw AuthFailure('Gagal memuat profil akun: ${e.message}');
    } catch (_) {
      throw const AuthFailure(
        'Gagal terhubung ke server. Periksa koneksi internet kamu.',
      );
    }
  }

  /// Login dengan email dan kata sandi melalui Supabase Auth.
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      if (response.user == null) {
        throw const AuthFailure('Gagal masuk. Silakan coba lagi.');
      }

      final profile = await getCurrentProfile();
      if (profile == null) {
        throw const AuthFailure('Profil akun tidak ditemukan.');
      }
      return profile;
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthError(e.message));
    } on PostgrestException catch (e) {
      throw AuthFailure('Gagal mengambil data profil: ${e.message}');
    } catch (_) {
      throw const AuthFailure(
        'Gagal terhubung ke server. Periksa koneksi internet kamu.',
      );
    }
  }

  /// Registrasi akun baru beserta tanggal lahir (TTL) dan deteksi usia `< 17 tahun`.
  Future<RegisterResult> signUp({
    required String fullName,
    required String email,
    required String password,
    required DateTime birthDate,
    required String cityLabel,
    String? phone,
    String? fullAddress,
  }) async {
    final cleanName = fullName.trim();
    final cleanEmail = email.trim();
    final cleanCity = cityLabel.trim();
    final cleanPhone = phone?.trim();
    final cleanAddress = fullAddress?.trim();
    final birthDateIso = UserProfile.formatBirthDateIso(birthDate);
    final isUnder17 = BusinessRules.isUnder17(birthDate);

    try {
      final response = await _client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: {
          'full_name': cleanName,
          'birth_date': birthDateIso,
          'city_label': cleanCity,
        },
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailure('Pendaftaran gagal. Silakan coba kembali.');
      }

      // Bila Supabase mengaktifkan konfirmasi email, session belum langsung tersedia.
      if (response.session == null) {
        return const RegisterResult(requiresEmailConfirmation: true);
      }

      // Pastikan data profil & `is_under_17` tersimpan lengkap di tabel `profiles`.
      final payload = <String, dynamic>{
        'id': user.id,
        'full_name': cleanName,
        'birth_date': birthDateIso,
        'is_under_17': isUnder17,
        'city_label': cleanCity,
        if (cleanPhone != null && cleanPhone.isNotEmpty) 'phone': cleanPhone,
        if (cleanAddress != null && cleanAddress.isNotEmpty)
          'full_address': cleanAddress,
      };

      final saved = await _client
          .from('profiles')
          .upsert(payload)
          .select()
          .single();

      return RegisterResult(
        profile: UserProfile.fromJson(saved, email: user.email),
        requiresEmailConfirmation: false,
      );
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthError(e.message));
    } on PostgrestException catch (e) {
      throw AuthFailure('Gagal menyimpan profil pengguna: ${e.message}');
    } catch (_) {
      throw const AuthFailure(
        'Gagal terhubung ke server. Periksa koneksi internet kamu.',
      );
    }
  }

  /// Keluar dari sesi Supabase Auth saat ini.
  Future<void> signOut() async {
    if (!isBackendReady) return;

    try {
      await _client.auth.signOut();
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthError(e.message));
    } catch (_) {
      throw const AuthFailure('Gagal keluar dari akun. Coba lagi.');
    }
  }

  String _mapAuthError(String rawMessage) {
    final lower = rawMessage.toLowerCase();
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid_credentials')) {
      return 'Email atau kata sandi salah. Periksa kembali data kamu.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already been registered')) {
      return 'Email ini sudah terdaftar. Silakan masuk atau gunakan email lain.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email belum dikonfirmasi. Cek kotak masuk atau folder spam email kamu.';
    }
    if (lower.contains('password should be at least') ||
        lower.contains('weak_password')) {
      return 'Kata sandi terlalu lemah. Gunakan minimal 6 karakter.';
    }
    if (lower.contains('invalid email') || lower.contains('unable to validate')) {
      return 'Format email tidak valid.';
    }
    if (lower.contains('rate limit') || lower.contains('too many requests')) {
      return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
    }
    return rawMessage;
  }
}
