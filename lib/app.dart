import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_theme.dart';
import 'package:swara/features/communication/providers/call_provider.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';
import 'package:swara/features/communication/providers/notification_provider.dart';

/// Root widget aplikasi **SWARA (Switch for All Product Era)**.
class SwaraApp extends StatelessWidget {
  const SwaraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<CommunicationProvider>(
          create: (_) => CommunicationProvider(),
        ),
        ChangeNotifierProvider<CallProvider>(
          create: (_) => CallProvider(),
        ),
        ChangeNotifierProvider<NotificationProvider>(
          create: (_) => NotificationProvider(),
        ),
      ],
      child: MaterialApp(
        title: 'SWARA',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        initialRoute: AppRoutes.home,
        routes: AppRoutes.routes,
      ),
    );
  }
}
