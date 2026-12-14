import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/features/explore/models/explore_filter.dart';
import 'package:swara/features/explore/models/explore_item.dart';

/// Lapisan Repository untuk modul Explore (T06–T08).
///
/// Satu-satunya tempat di modul `explore` yang berkomunikasi langsung dengan
/// Supabase (`public.items`) dan `SharedPreferences` (cache preferensi filter).
class ExploreRepository {
  static const String _filterPrefsKey = 'swara_explore_last_filter';

  /// Mengambil daftar barang berstatus `'available'` dari Supabase sesuai filter.
  Future<List<ExploreItem>> fetchAvailableItems(ExploreFilter filter) async {
    if (!SupabaseConfig.isConfigured) {
      throw Exception(
        'Koneksi Supabase belum aktif. Pastikan file .env sudah diisi dengan benar.',
      );
    }

    var query = SupabaseConfig.client
        .from('items')
        .select()
        .eq('status', 'available');

    if (filter.category != null && filter.category!.isNotEmpty) {
      query = query.eq('category', filter.category!);
    }

    if (filter.transactionMode != null && filter.transactionMode!.isNotEmpty) {
      query = query.contains('transaction_modes', [filter.transactionMode!]);
    }

    if (filter.minPrice != null) {
      query = query.gte('estimated_value', filter.minPrice!);
    }

    if (filter.maxPrice != null) {
      query = query.lte('estimated_value', filter.maxPrice!);
    }

    final city = filter.cityQuery.trim();
    if (city.isNotEmpty) {
      query = query.ilike('city_label', '%$city%');
    }

    final search = filter.searchQuery.trim();
    if (search.isNotEmpty) {
      query = query.ilike('title', '%$search%');
    }

    final response = await query.order('created_at', ascending: false);
    final rows = List<Map<String, dynamic>>.from(response);

    return rows.map(ExploreItem.fromJson).toList();
  }

  /// Menyimpan preferensi filter terakhir secara lokal di `SharedPreferences`.
  Future<void> saveFilter(ExploreFilter filter) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_filterPrefsKey, jsonEncode(filter.toJson()));
    } catch (_) {
      // Abaikan jika penyimpanan lokal sedang tidak tersedia.
    }
  }

  /// Membaca preferensi filter terakhir dari `SharedPreferences`.
  Future<ExploreFilter> loadSavedFilter() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_filterPrefsKey);
      if (raw == null || raw.isEmpty) return const ExploreFilter();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ExploreFilter.fromJson(decoded);
      }
    } catch (_) {
      // Gunakan filter default jika cache lokal rusak.
    }
    return const ExploreFilter();
  }
}
