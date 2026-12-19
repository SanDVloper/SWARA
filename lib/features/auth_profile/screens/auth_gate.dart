import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/main_shell.dart';
import 'package:swara/core/widgets/swara_splash_screen.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';
import 'package:swara/features/auth_profile/screens/login_screen.dart';
import 'package:swara/features/auth_profile/screens/profile_screen.dart';
import 'package:swara/features/communication/providers/call_provider.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';
import 'package:swara/features/communication/providers/notification_provider.dart';
import 'package:swara/features/communication/screens/chat_list_screen.dart';
import 'package:swara/features/explore/providers/explore_provider.dart';
import 'package:swara/features/explore/screens/home_explore_screen.dart';
import 'package:swara/features/listing/providers/listing_provider.dart';
import 'package:swara/features/listing/screens/my_items_screen.dart';
import 'package:swara/features/transaction/providers/transaction_provider.dart';
import 'package:swara/features/transaction/screens/transaction_list_screen.dart';

/// Gerbang autentikasi utama SWARA sesuai `docs/ARCHITECTURE.md`:
/// - Sedang memeriksa sesi -> Loading state (`SwaraStateView`)
/// - Belum login -> `LoginScreen`
/// - Sudah login -> `MainShell` (5 tab navigasi lengkap dari 5 modul tim)
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _wasAuthenticated = false;
  String? _lastUserId;
  bool _bumperFinished = false;

  void _resetAllSessionProviders() {
    void safeRun(void Function() action) {
      try {
        action();
      } on ProviderNotFoundException {
        // Aman ketika AuthGate diuji secara terisolasi tanpa MultiProvider penuh.
      }
    }

    safeRun(() => unawaited(context.read<NotificationProvider>().resetSessionState()));
    safeRun(() => unawaited(context.read<CommunicationProvider>().resetSessionState()));
    safeRun(() {
      final call = context.read<CallProvider>();
      call.stopListeningIncomingCalls();
      call.resetToIdle();
    });
    safeRun(() => context.read<TransactionProvider>().resetSessionState());
    safeRun(() => context.read<ListingProvider>().resetSessionState());
    safeRun(() => context.read<ExploreProvider>().resetSessionState());
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        final currentUid = auth.currentUser?.id;
        final loggedOut = _wasAuthenticated && !auth.isAuthenticated;
        final switchedAccount =
            auth.isAuthenticated &&
            _lastUserId != null &&
            currentUid != null &&
            _lastUserId != currentUid;

        if (loggedOut || switchedAccount) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _resetAllSessionProviders();
          });
        }
        _wasAuthenticated = auth.isAuthenticated;
        _lastUserId = auth.isAuthenticated ? currentUid : null;

        final showSplash = auth.isInitializing || !_bumperFinished;

        return AnimatedSwitcher(
          duration: AppSpacing.animNormal,
          switchInCurve: AppSpacing.animCurve,
          switchOutCurve: AppSpacing.animCurve,
          child: showSplash
              ? SwaraSplashScreen(
                  key: const ValueKey('swara-splash'),
                  isCheckingSession: auth.isInitializing,
                  onBumperComplete: () {
                    if (mounted && !_bumperFinished) {
                      setState(() => _bumperFinished = true);
                    }
                  },
                )
              : (auth.isAuthenticated
                    ? const MainShell(
                        key: ValueKey('main-shell'),
                        exploreTab: HomeExploreScreen(),
                        uploadTab: MyItemsScreen(),
                        transactionsTab: TransactionListScreen(),
                        chatTab: ChatListScreen(),
                        profileTab: ProfileScreen(),
                      )
                    : const LoginScreen(key: ValueKey('login-screen'))),
        );
      },
    );
  }
}
