import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_theme.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';

/// Root widget aplikasi **SWARA (Switch for All Product Era)**.
class SwaraApp extends StatelessWidget {
  const SwaraApp({super.key, this.authProvider});

  /// Opsional untuk injeksi `AuthProvider` pada pengujian widget test.
  final AuthProvider? authProvider;

  @override
  Widget build(BuildContext context) {
    final materialApp = MaterialApp(
      title: 'SWARA',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: AppRoutes.home,
      routes: AppRoutes.routes,
    );

    return MultiProvider(
      providers: [
        if (authProvider != null)
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider!)
        else
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => AuthProvider()..initialize(),
          ),
      ],
      child: materialApp,
    );
  }
}
