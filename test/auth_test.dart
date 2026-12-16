import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/app.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/features/auth_profile/models/user_profile.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';
import 'package:swara/features/auth_profile/repositories/auth_repository.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository({this.initialUser, this.requireEmailConfirm = false});

  UserProfile? initialUser;
  final bool requireEmailConfirm;
  UserProfile? lastRegisteredProfile;

  @override
  bool get isBackendReady => true;

  @override
  Stream<AuthState> get onAuthStateChange => const Stream<AuthState>.empty();

  @override
  Future<UserProfile?> getCurrentProfile() async => initialUser;

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    if (password != 'rahasia123') {
      throw const AuthFailure(
        'Email atau kata sandi salah. Periksa kembali data kamu.',
      );
    }
    initialUser = UserProfile(
      id: 'user-1',
      fullName: 'I Kadek Santa Buana',
      email: email.trim(),
      birthDate: DateTime(2005, 5, 10),
      isUnder17: false,
      cityLabel: 'Singaraja, Buleleng',
    );
    return initialUser!;
  }

  @override
  Future<RegisterResult> signUp({
    required String fullName,
    required String email,
    required String password,
    required DateTime birthDate,
    required String cityLabel,
    String? phone,
    String? fullAddress,
  }) async {
    final isUnder17 = BusinessRules.isUnder17(birthDate);
    final profile = UserProfile(
      id: 'user-new',
      fullName: fullName.trim(),
      email: email.trim(),
      birthDate: birthDate,
      isUnder17: isUnder17,
      cityLabel: cityLabel.trim(),
      phone: phone?.trim(),
      fullAddress: fullAddress?.trim(),
    );
    lastRegisteredProfile = profile;

    if (requireEmailConfirm) {
      return const RegisterResult(requiresEmailConfirmation: true);
    }
    initialUser = profile;
    return RegisterResult(
      profile: profile,
      requiresEmailConfirmation: false,
    );
  }

  @override
  Future<void> signOut() async {
    initialUser = null;
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('UserProfile model', () {
    test('fromJson dan toJson memetakan field profil & is_under_17 akurat', () {
      final profile = UserProfile.fromJson({
        'id': 'uuid-1',
        'full_name': 'Siswa SMA',
        'role': 'user',
        'birth_date': '2011-08-17',
        'is_under_17': true,
        'city_label': 'Singaraja, Buleleng',
        'kyc_status': 'unverified',
      }, email: 'siswa@swara.id');

      expect(profile.isUnder17, isTrue);
      expect(profile.requiredKycDocType, 'kartu_pelajar');
      expect(profile.requiredKycDocLabel, 'Kartu Pelajar / KIA');
      expect(profile.toJson()['birth_date'], '2011-08-17');
      expect(profile.toJson()['is_under_17'], isTrue);
    });
  });

  group('AuthProvider (Screen -> Provider -> Repository)', () {
    test('register mendeteksi usia <17 tahun dan menyimpan isUnder17 = true', () async {
      final repo = _FakeAuthRepository();
      final provider = AuthProvider(repository: repo);
      await provider.initialize();

      final under17BirthDate = DateTime(DateTime.now().year - 15, 6, 15);
      final ok = await provider.register(
        fullName: 'Pelajar Muda',
        email: 'pelajar@swara.id',
        password: 'password123',
        birthDate: under17BirthDate,
        cityLabel: 'Singaraja, Buleleng',
      );

      expect(ok, isTrue);
      expect(provider.isAuthenticated, isTrue);
      expect(provider.isUnder17, isTrue);
      expect(repo.lastRegisteredProfile?.isUnder17, isTrue);
      expect(provider.currentUser?.requiredKycDocType, 'kartu_pelajar');
    });

    test('register dengan konfirmasi email menampilkan infoMessage', () async {
      final repo = _FakeAuthRepository(requireEmailConfirm: true);
      final provider = AuthProvider(repository: repo);
      await provider.initialize();

      final adultBirthDate = DateTime(2005, 5, 10);
      final ok = await provider.register(
        fullName: 'Mahasiswa Dewasa',
        email: 'dewasa@swara.id',
        password: 'password123',
        birthDate: adultBirthDate,
        cityLabel: 'Singaraja, Buleleng',
      );

      expect(ok, isTrue);
      expect(provider.isAuthenticated, isFalse);
      expect(provider.infoMessage, isNotNull);
      expect(repo.lastRegisteredProfile?.isUnder17, isFalse);
    });

    test('login gagal menampilkan pesan error, login sukses & logout mengubah sesi', () async {
      final repo = _FakeAuthRepository();
      final provider = AuthProvider(repository: repo);
      await provider.initialize();

      final fail = await provider.login(
        email: 'santa@swara.id',
        password: 'salah',
      );
      expect(fail, isFalse);
      expect(provider.errorMessage, isNotNull);
      expect(provider.isAuthenticated, isFalse);

      final success = await provider.login(
        email: 'santa@swara.id',
        password: 'rahasia123',
      );
      expect(success, isTrue);
      expect(provider.isAuthenticated, isTrue);
      expect(provider.isUnder17, isFalse);

      await provider.logout();
      expect(provider.isAuthenticated, isFalse);
    });
  });

  group('AuthGate, LoginScreen & RegisterScreen widget tests', () {
    testWidgets('AuthGate menampilkan LoginScreen saat belum login dan validasi form bekerja', (tester) async {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      await provider.initialize();

      await tester.pumpWidget(SwaraApp(authProvider: provider));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akunmu'), findsOneWidget);

      // Submit kosong -> validasi Bahasa Indonesia tampil
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Email wajib diisi.'), findsOneWidget);
      expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);

      // Navigasi ke halaman Daftar Akun
      await tester.tap(find.text('Daftar Sekarang'));
      await tester.pumpAndSettle();
      expect(find.text('Buat Akun SWARA'), findsOneWidget);

      // Submit form daftar kosong -> validasi tanggal lahir tampil
      final submitButton = find.widgetWithText(FilledButton, 'Daftar Akun');
      await tester.ensureVisible(submitButton);
      await tester.pumpAndSettle();
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(
        find.text('Tanggal lahir wajib dipilih untuk verifikasi usia.'),
        findsOneWidget,
      );
    });

    testWidgets('AuthGate menampilkan MainShell saat sudah login dan mendukung Logout', (tester) async {
      final repo = _FakeAuthRepository(
        initialUser: UserProfile(
          id: 'u-1',
          fullName: 'I Kadek Santa Buana Gotama',
          email: 'santa@swara.id',
          birthDate: DateTime(2005, 1, 1),
          isUnder17: false,
          cityLabel: 'Singaraja, Buleleng',
        ),
      );
      final provider = AuthProvider(repository: repo);
      await provider.initialize();

      await tester.pumpWidget(SwaraApp(authProvider: provider));
      await tester.pumpAndSettle();

      expect(find.text('SWARA'), findsOneWidget);
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);

      // Buka tab Profil dan klik Keluar
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('I Kadek Santa Buana Gotama'), findsOneWidget);
      expect(find.text('Keluar dari Akun'), findsOneWidget);

      await tester.tap(find.text('Keluar dari Akun'));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akunmu'), findsOneWidget);
    });
  });
}
