import 'package:flutter/material.dart';
import 'package:swara/core/widgets/main_shell.dart';
import 'package:swara/features/communication/screens/chat_list_screen.dart';
import 'package:swara/features/communication/screens/chat_room_screen.dart';
import 'package:swara/features/communication/screens/notifications_screen.dart';
import 'package:swara/features/communication/screens/voice_call_screen.dart';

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
        home: (_) => const MainShell(chatTab: ChatListScreen()),
        chatRoom: (_) => const ChatRoomScreen(),
        mockCall: (_) => const VoiceCallScreen(),
        notifications: (_) => const NotificationsScreen(),
      };
}
