import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_theme.dart';
import 'package:swara/core/widgets/main_shell.dart';
import 'package:swara/features/explore/providers/explore_map_provider.dart';
import 'package:swara/features/explore/providers/explore_provider.dart';
import 'package:swara/features/explore/providers/item_detail_provider.dart';
import 'package:swara/features/explore/screens/home_explore_screen.dart';
import 'package:swara/features/explore/screens/item_detail_screen.dart';
import 'package:swara/features/explore/screens/map_screen.dart';

/// Root widget aplikasi **SWARA (Switch for All Product Era)**.
class SwaraApp extends StatelessWidget {
  const SwaraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ExploreProvider()),
        ChangeNotifierProvider(create: (_) => ExploreMapProvider()),
        ChangeNotifierProvider(create: (_) => ItemDetailProvider()),
      ],
      child: MaterialApp(
        title: 'SWARA',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        initialRoute: AppRoutes.home,
        routes: {
          ...AppRoutes.routes,
          AppRoutes.home: (_) => const MainShell(
            exploreTab: HomeExploreScreen(),
          ),
          AppRoutes.map: (_) => const MapScreen(),
          AppRoutes.itemDetail: (_) => const ItemDetailScreen(),
        },
      ),
    );
  }
}
