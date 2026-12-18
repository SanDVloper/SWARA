import 'package:flutter/material.dart';
import 'package:swara/features/auth_profile/screens/about_team_screen.dart';
import 'package:swara/features/auth_profile/screens/auth_gate.dart';
import 'package:swara/features/auth_profile/screens/kyc_screen.dart';
import 'package:swara/features/auth_profile/screens/login_screen.dart';
import 'package:swara/features/auth_profile/screens/register_screen.dart';
import 'package:swara/features/transaction/screens/admin_panel_screen.dart';
import 'package:swara/features/transaction/screens/escrow_screen.dart';
import 'package:swara/features/transaction/screens/transaction_list_screen.dart';

/// Daftar nama rute terpusat SWARA agar navigasi antar 5 modul seragam.
class AppRoutes {
  AppRoutes._();

  static const String home = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String kyc = '/kyc';
  static const String map = '/map';
  static const String itemDetail = '/item-detail';
  static const String createOffer = '/create-offer';
  static const String transactions = '/transactions';
  static const String escrowPayment = '/escrow-payment';
  static const String chatRoom = '/chat-room';
  static const String mockCall = '/mock-call';
  static const String notifications = '/notifications';
  static const String adminPanel = '/admin-panel';
  static const String about = '/about';

  static Map<String, WidgetBuilder> get routes => {
        home: (_) => const AuthGate(),
        login: (_) => const LoginScreen(),
        register: (_) => const RegisterScreen(),
        kyc: (_) => const KycScreen(),
        transactions: (_) => const TransactionListScreen(),
        escrowPayment: (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          String? offerId;
          if (args is String) {
            offerId = args;
          } else if (args is Map) {
            offerId = args['offerId']?.toString();
          }
          return EscrowScreen(offerId: offerId);
        },
        adminPanel: (_) => const AdminPanelScreen(),
        about: (_) => const AboutTeamScreen(),
      };
}
