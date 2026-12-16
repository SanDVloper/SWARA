import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/features/auth_profile/models/user_profile.dart';
import 'package:swara/features/auth_profile/repositories/auth_repository.dart';

/// Provider pengelola state autentikasi & profil aktif SWARA (`ChangeNotifier`).
///
/// Alur data: `Screen -> AuthProvider -> AuthRepository -> Supabase`.
class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? repository})
      : _repository = repository ?? AuthRepository();

  final AuthRepository _repository;

  StreamSubscription<AuthState>? _authSubscription;

  UserProfile? _currentUser;
  bool _isInitializing = true;
  bool _isLoading = false;
  String? _errorMessage;
  String? _infoMessage;

  UserProfile? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isInitializing => _isInitializing;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;
  bool get isBackendReady => _repository.isBackendReady;
  bool get isUnder17 => _currentUser?.isUnder17 ?? false;
  bool get isAdmin => _currentUser?.isAdmin ?? false;

  /// Memeriksa sesi login tersimpan saat aplikasi pertama kali dibuka.
  Future<void> initialize() async {
    _isInitializing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _repository.getCurrentProfile();
      _listenAuthStateChanges();
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Gagal memeriksa sesi login. Silakan coba lagi.';
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  void _listenAuthStateChanges() {
    _authSubscription?.cancel();
    _authSubscription = _repository.onAuthStateChange.listen((authState) async {
      if (authState.event == AuthChangeEvent.signedOut) {
        _currentUser = null;
        notifyListeners();
      } else if (authState.event == AuthChangeEvent.tokenRefreshed &&
          _currentUser == null) {
        await refreshProfile();
      }
    });
  }

  /// Memuat ulang profil terbaru dari tabel `profiles` (berguna setelah update KYC/profil).
  Future<void> refreshProfile() async {
    _errorMessage = null;
    try {
      _currentUser = await _repository.getCurrentProfile();
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
    }
    notifyListeners();
  }

  /// Masuk dengan email & kata sandi. Mengembalikan `true` jika berhasil.
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _setBusy(true);
    _errorMessage = null;
    _infoMessage = null;

    try {
      _currentUser = await _repository.signIn(
        email: email,
        password: password,
      );
      _setBusy(false);
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      _setBusy(false);
      return false;
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan saat masuk. Coba lagi.';
      _setBusy(false);
      return false;
    }
  }

  /// Mendaftarkan akun baru beserta tanggal lahir & deteksi otomatis `< 17 tahun`.
  ///
  /// Mengembalikan `true` jika registrasi berhasil (baik langsung login maupun
  /// menunggu konfirmasi email).
  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required DateTime birthDate,
    required String cityLabel,
    String? phone,
    String? fullAddress,
  }) async {
    _setBusy(true);
    _errorMessage = null;
    _infoMessage = null;

    try {
      final result = await _repository.signUp(
        fullName: fullName,
        email: email,
        password: password,
        birthDate: birthDate,
        cityLabel: cityLabel,
        phone: phone,
        fullAddress: fullAddress,
      );

      if (result.requiresEmailConfirmation) {
        _infoMessage =
            'Pendaftaran berhasil! Cek email kamu untuk konfirmasi, lalu masuk menggunakan akun tersebut.';
      } else {
        _currentUser = result.profile;
      }

      _setBusy(false);
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      _setBusy(false);
      return false;
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan saat mendaftar. Coba lagi.';
      _setBusy(false);
      return false;
    }
  }

  /// Keluar dari sesi akun saat ini.
  Future<void> logout() async {
    _setBusy(true);
    _errorMessage = null;
    _infoMessage = null;

    try {
      await _repository.signOut();
      _currentUser = null;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
    } finally {
      _setBusy(false);
    }
  }

  /// Mengirim dokumen KYC (`kartu_pelajar` untuk <17 tahun, `ktp` untuk >=17 tahun).
  Future<bool> submitKyc({
    required Uint8List documentBytes,
    required String fileExtension,
    required String fullAddress,
    required String phone,
  }) async {
    final user = _currentUser;
    if (user == null) {
      _errorMessage = 'Silakan masuk terlebih dahulu sebelum mengajukan KYC.';
      notifyListeners();
      return false;
    }

    _setBusy(true);
    _errorMessage = null;
    _infoMessage = null;

    try {
      _currentUser = await _repository.submitKyc(
        documentBytes: documentBytes,
        fileExtension: fileExtension,
        docType: user.requiredKycDocType,
        fullAddress: fullAddress,
        phone: phone,
      );
      _infoMessage =
          'Dokumen ${user.requiredKycDocLabel} berhasil diunggah! Status KYC kini Menunggu Verifikasi Admin.';
      _setBusy(false);
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      _setBusy(false);
      return false;
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan saat mengunggah dokumen KYC.';
      _setBusy(false);
      return false;
    }
  }

  /// Mengambil URL sementara untuk pratinjau dokumen KYC privat milik user.
  Future<String?> getKycDocumentPreviewUrl() async {
    final path = _currentUser?.kycDocUrl;
    if (path == null || path.isEmpty) return null;
    return _repository.createKycDocumentSignedUrl(path);
  }

  /// Memperbarui data profil pengguna.
  Future<bool> updateProfile({
    required String fullName,
    required String cityLabel,
    String? phone,
    String? fullAddress,
  }) async {
    _setBusy(true);
    _errorMessage = null;
    _infoMessage = null;

    try {
      _currentUser = await _repository.updateProfile(
        fullName: fullName,
        cityLabel: cityLabel,
        phone: phone,
        fullAddress: fullAddress,
      );
      _infoMessage = 'Profil berhasil diperbarui.';
      _setBusy(false);
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      _setBusy(false);
      return false;
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan saat memperbarui profil.';
      _setBusy(false);
      return false;
    }
  }

  void clearMessages() {
    if (_errorMessage == null && _infoMessage == null) return;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  void _setBusy(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
