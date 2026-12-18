import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_theme.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';
import 'package:swara/features/communication/providers/call_provider.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';
import 'package:swara/features/communication/providers/notification_provider.dart';
import 'package:swara/features/explore/providers/explore_map_provider.dart';
import 'package:swara/features/explore/providers/explore_provider.dart';
import 'package:swara/features/explore/providers/item_detail_provider.dart';
import 'package:swara/features/listing/providers/listing_provider.dart';
import 'package:swara/features/transaction/providers/transaction_provider.dart';

/// Root widget aplikasi **SWARA (Switch for All Product Era)**.
class SwaraApp extends StatelessWidget {
  const SwaraApp({super.key, this.authProvider});

  /// Opsional untuk injeksi `AuthProvider` pada pengujian widget test.
  final AuthProvider? authProvider;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        if (authProvider != null)
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider!)
        else
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => AuthProvider()..initialize(),
          ),
        ChangeNotifierProvider<ExploreProvider>(
          create: (_) => ExploreProvider(),
        ),
        ChangeNotifierProvider<ExploreMapProvider>(
          create: (_) => ExploreMapProvider(),
        ),
        ChangeNotifierProvider<ItemDetailProvider>(
          create: (_) => ItemDetailProvider(),
        ),
        ChangeNotifierProvider<ListingProvider>(
          create: (_) => ListingProvider(),
        ),
        ChangeNotifierProvider<TransactionProvider>(
          create: (_) => TransactionProvider(),
        ),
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
