import 'package:flutter/material.dart';
import 'package:swara/features/auth_profile/screens/about_team_screen.dart';
import 'package:swara/features/auth_profile/screens/auth_gate.dart';
import 'package:swara/features/auth_profile/screens/kyc_screen.dart';
import 'package:swara/features/auth_profile/screens/login_screen.dart';
import 'package:swara/features/auth_profile/screens/register_screen.dart';
import 'package:swara/features/communication/screens/chat_room_screen.dart';
import 'package:swara/features/communication/screens/notifications_screen.dart';
import 'package:swara/features/communication/screens/voice_call_screen.dart';
import 'package:swara/features/explore/models/explore_item.dart';
import 'package:swara/features/explore/screens/item_detail_screen.dart';
import 'package:swara/features/explore/screens/map_screen.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/screens/admin_panel_screen.dart';
import 'package:swara/features/transaction/screens/create_offer_screen.dart';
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
        map: (_) => const MapScreen(),
        itemDetail: (_) => const ItemDetailScreen(),
        createOffer: (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          if (args is OfferItemSummary) {
            return CreateOfferScreen(targetItem: args);
          }
          if (args is ExploreItem) {
            return CreateOfferScreen(
              targetItem: OfferItemSummary(
                id: args.id,
                ownerId: args.ownerId,
                title: args.title,
                category: args.category,
                transactionModes: args.transactionModes,
                estimatedValue: args.estimatedValue,
                weightKg: args.weightKg,
                isBulky: args.isBulky,
                logisticsType: args.logisticsType,
                surveyScore: args.surveyScore,
                cityLabel: args.cityLabel,
                status: args.status,
                photoUrls: args.photoUrls,
              ),
            );
          }
          if (args is String) {
            return CreateOfferScreen(targetItemId: args);
          }
          if (args is Map) {
            final item = args['targetItem'];
            return CreateOfferScreen(
              targetItem: item is OfferItemSummary ? item : null,
              targetItemId: args['targetItemId']?.toString(),
            );
          }
          return const CreateOfferScreen();
        },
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
        chatRoom: (_) => const ChatRoomScreen(),
        mockCall: (_) => const VoiceCallScreen(),
        notifications: (_) => const NotificationsScreen(),
        adminPanel: (_) => const AdminPanelScreen(),
        about: (_) => const AboutTeamScreen(),
      };
}
