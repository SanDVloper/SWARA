import 'dart:typed_data';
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
  String? lastSubmittedDocType;
  String? lastSubmittedPath;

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

  @override
  Future<UserProfile> submitKyc({
    required Uint8List documentBytes,
    required String fileExtension,
    required String docType,
    required String fullAddress,
    required String phone,
  }) async {
    final current = initialUser!;
    final storagePath = '${current.id}/kyc_${docType}_12345.$fileExtension';
    lastSubmittedDocType = docType;
    lastSubmittedPath = storagePath;

    initialUser = current.copyWith(
      kycStatus: 'pending',
      kycDocType: docType,
      kycDocUrl: storagePath,
      fullAddress: fullAddress.trim(),
      phone: phone.trim(),
    );
    return initialUser!;
  }

  @override
  Future<String?> createKycDocumentSignedUrl(String storagePath) async => null;

  @override
  Future<UserProfile> updateProfile({
    required String fullName,
    required String cityLabel,
    String? phone,
    String? fullAddress,
  }) async {
    initialUser = initialUser!.copyWith(
      fullName: fullName.trim(),
      cityLabel: cityLabel.trim(),
      phone: phone?.trim(),
      fullAddress: fullAddress?.trim(),
    );
    return initialUser!;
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

  group('AuthProvider (Auth, KYC & Profil)', () {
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

    test('submitKyc mengirim jenis dokumen sesuai usia (<17 Kartu Pelajar) & ubah status ke pending', () async {
      final repo = _FakeAuthRepository(
        initialUser: UserProfile(
          id: 'uid-pelajar',
          fullName: 'Pelajar SMA',
          email: 'pelajar@swara.id',
          birthDate: DateTime(2011, 5, 10),
          isUnder17: true,
          cityLabel: 'Singaraja, Buleleng',
        ),
      );
      final provider = AuthProvider(repository: repo);
      await provider.initialize();

      final ok = await provider.submitKyc(
        documentBytes: Uint8List.fromList([1, 2, 3, 4]),
        fileExtension: 'jpg',
        fullAddress: 'Jl. Udayana No. 11, Singaraja',
        phone: '081234567890',
      );

      expect(ok, isTrue);
      expect(repo.lastSubmittedDocType, 'kartu_pelajar');
      expect(repo.lastSubmittedPath, startsWith('uid-pelajar/'));
      expect(provider.currentUser?.kycStatus, 'pending');
    });

    test('updateProfile memperbarui nama dan kota pengguna', () async {
      final repo = _FakeAuthRepository(
        initialUser: UserProfile(
          id: 'uid-1',
          fullName: 'Nama Lama',
          cityLabel: 'Singaraja',
        ),
      );
      final provider = AuthProvider(repository: repo);
      await provider.initialize();

      final ok = await provider.updateProfile(
        fullName: 'I Kadek Santa Buana Gotama',
        cityLabel: 'Singaraja, Buleleng',
        phone: '081234567890',
      );

      expect(ok, isTrue);
      expect(provider.currentUser?.fullName, 'I Kadek Santa Buana Gotama');
      expect(provider.currentUser?.cityLabel, 'Singaraja, Buleleng');
    });
  });

  group('AuthGate, Login, Register, KYC, Profile & About widget tests', () {
    testWidgets('AuthGate menampilkan LoginScreen saat belum login dan validasi form bekerja', (tester) async {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      await provider.initialize();

      await tester.pumpWidget(SwaraApp(authProvider: provider));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akunmu'), findsOneWidget);

      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Email wajib diisi.'), findsOneWidget);
      expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);

      await tester.tap(find.text('Daftar Sekarang'));
      await tester.pumpAndSettle();
      expect(find.text('Buat Akun SWARA'), findsOneWidget);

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

    testWidgets('ProfileScreen menampilkan status KYC, halaman KYC, About Tim (5 anggota) & Logout', (tester) async {
      final repo = _FakeAuthRepository(
        initialUser: UserProfile(
          id: 'u-1',
          fullName: 'I Kadek Santa Buana Gotama',
          email: 'santa@swara.id',
          role: 'admin',
          birthDate: DateTime(2005, 1, 1),
          isUnder17: false,
          cityLabel: 'Singaraja, Buleleng',
          kycStatus: 'unverified',
        ),
      );
      final provider = AuthProvider(repository: repo);
      await provider.initialize();

      await tester.pumpWidget(SwaraApp(authProvider: provider));
      await tester.pumpAndSettle();

      // Buka tab Profil
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('I Kadek Santa Buana Gotama'), findsOneWidget);
      expect(find.text('Belum KYC'), findsOneWidget);

      // Scroll agar menu navigasi Profil tampil di viewport
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('Panel Admin Escrow'), findsOneWidget);

      // Buka Halaman Verifikasi KYC & uji validasi tanpa foto
      final kycMenu = find.text('Verifikasi Identitas (KYC)');
      await tester.ensureVisible(kycMenu);
      await tester.pumpAndSettle();
      await tester.tap(kycMenu);
      await tester.pumpAndSettle();

      expect(find.text('Verifikasi KYC'), findsOneWidget);
      expect(find.text('Wajib: KTP'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      final submitKycBtn = find.widgetWithText(
        FilledButton,
        'Kirim Verifikasi KYC',
      );
      await tester.ensureVisible(submitKycBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitKycBtn);
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(
        find.text('Foto dokumen KYC wajib dipilih terlebih dahulu.'),
        findsOneWidget,
      );

      // Kembali ke Profil lalu buka Halaman About Tim (5 anggota)
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      final aboutMenu = find.text('Tentang Tim SWARA (About)');
      await tester.ensureVisible(aboutMenu);
      await tester.pumpAndSettle();
      await tester.tap(aboutMenu);
      await tester.pumpAndSettle();

      expect(find.text('Tentang Tim SWARA'), findsOneWidget);
      expect(find.text('I Kadek Santa Buana Gotama'), findsOneWidget);
      expect(find.text('NIM: 2415051019'), findsOneWidget);

      // Scroll untuk memastikan anggota terakhir tampil
      await tester.drag(find.byType(ListView), const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(find.text('Ni Kadek Intan Lestari'), findsOneWidget);
      expect(find.text('Putu Indra Mahardika'), findsOneWidget);
      expect(find.text('NIM: 2415051003'), findsOneWidget);

      // Kembali ke Profil dan uji Logout dengan dialog konfirmasi
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      final logoutBtn = find.text('Keluar dari Akun');
      await tester.ensureVisible(logoutBtn);
      await tester.pumpAndSettle();
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();

      expect(find.text('Keluar dari Akun?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akunmu'), findsOneWidget);
    });
  });
}
