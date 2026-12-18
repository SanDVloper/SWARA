import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/main_shell.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';
import 'package:swara/features/auth_profile/screens/login_screen.dart';
import 'package:swara/features/auth_profile/screens/profile_screen.dart';
import 'package:swara/features/communication/screens/chat_list_screen.dart';
import 'package:swara/features/explore/screens/home_explore_screen.dart';
import 'package:swara/features/listing/screens/my_items_screen.dart';

/// Gerbang autentikasi utama SWARA sesuai `docs/ARCHITECTURE.md`:
/// - Sedang memeriksa sesi -> Loading state (`SwaraStateView`)
/// - Belum login -> `LoginScreen`
/// - Sudah login -> `MainShell` (4 tab navigasi lengkap dari 5 modul tim)
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        if (auth.isInitializing) {
          return Scaffold(
            body: SafeArea(
              child: SwaraStateView(
                isLoading: true,
                isEmpty: false,
                child: const SizedBox.shrink(),
              ),
            ),
          );
        }

        return AnimatedSwitcher(
          duration: AppSpacing.animNormal,
          switchInCurve: AppSpacing.animCurve,
          switchOutCurve: AppSpacing.animCurve,
          child: auth.isAuthenticated
              ? const MainShell(
                  key: ValueKey('main-shell'),
                  exploreTab: HomeExploreScreen(),
                  uploadTab: MyItemsScreen(),
                  chatTab: ChatListScreen(),
                  profileTab: ProfileScreen(),
                )
              : const LoginScreen(key: ValueKey('login-screen')),
        );
      },
    );
  }
}
