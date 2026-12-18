import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/features/auth_profile/models/user_profile.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';
import 'package:swara/features/auth_profile/repositories/auth_repository.dart';

class _TestAuthenticatedAuthRepository extends AuthRepository {
  @override
  bool get isBackendReady => true;

  @override
  Stream<AuthState> get onAuthStateChange => const Stream<AuthState>.empty();

  @override
  Future<UserProfile?> getCurrentProfile() async => UserProfile(
        id: 'test-user-1',
        fullName: 'Pengguna Uji SWARA',
        email: 'uji@swara.id',
        birthDate: DateTime(2004, 1, 1),
        isUnder17: false,
        cityLabel: 'Singaraja, Buleleng',
      );
}

/// Membuat `AuthProvider` terautentikasi untuk widget test yang masuk langsung ke `MainShell`.
Future<AuthProvider> createTestAuthenticatedAuthProvider() async {
  final provider = AuthProvider(repository: _TestAuthenticatedAuthRepository());
  await provider.initialize();
  return provider;
}
