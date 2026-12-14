import 'package:flutter/material.dart';
import 'package:swara/app.dart';
import 'package:swara/core/config/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initialize();
  runApp(const SwaraApp());
}
