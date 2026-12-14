import 'package:flutter/material.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_theme.dart';

/// Root widget aplikasi **SWARA (Switch for All Product Era)**.
class SwaraApp extends StatelessWidget {
  const SwaraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SWARA',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: AppRoutes.home,
      routes: AppRoutes.routes,
    );
  }
}
