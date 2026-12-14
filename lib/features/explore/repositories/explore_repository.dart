import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/features/explore/models/explore_filter.dart';
import 'package:swara/features/explore/models/explore_item.dart';
import 'package:swara/features/explore/models/public_owner_profile.dart';

/// Hasil resolusi lokasi GPS pengguna beserta status fallback jika izin ditolak.
class LocationResult {
  const LocationResult({
    required this.lat,
    required this.lng,
    required this.isFallback,
    required this.statusMessage,
  });

  final double lat;
  final double lng;
  final bool isFallback;
  final String statusMessage;
}

/// Lapisan Repository untuk modul Explore (T06–T08).
///
/// Satu-satunya tempat di modul `explore` yang berkomunikasi langsung dengan
/// Supabase (`public.items`), `Geolocator` (GPS), dan `SharedPreferences`.
class ExploreRepository {
  static const String _filterPrefsKey = 'swara_explore_last_filter';

  /// Koordinat default (Singaraja, Buleleng) jika GPS tidak aktif / izin ditolak.
  static const double defaultLat = -8.1120;
  static const double defaultLng = 115.0882;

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

  /// Mendapatkan posisi GPS pengguna dengan penanganan izin dan fallback otomatis
  /// ke Singaraja, Buleleng jika layanan GPS mati atau izin lokasi ditolak.
  Future<LocationResult> resolveUserLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult(
          lat: defaultLat,
          lng: defaultLng,
          isFallback: true,
          statusMessage:
              'Layanan GPS tidak aktif. Menampilkan area default (Singaraja, Buleleng).',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const LocationResult(
          lat: defaultLat,
          lng: defaultLng,
          isFallback: true,
          statusMessage:
              'Izin lokasi ditolak. Menampilkan area default (Singaraja, Buleleng).',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(
          lat: defaultLat,
          lng: defaultLng,
          isFallback: true,
          statusMessage:
              'Izin lokasi ditolak permanen. Aktifkan di Pengaturan untuk jarak akurat.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );

      return LocationResult(
        lat: position.latitude,
        lng: position.longitude,
        isFallback: false,
        statusMessage: 'Lokasi GPS aktif.',
      );
    } catch (_) {
      return const LocationResult(
        lat: defaultLat,
        lng: defaultLng,
        isFallback: true,
        statusMessage:
            'Gagal membaca GPS. Menampilkan area default (Singaraja, Buleleng).',
      );
    }
  }

  /// Menghitung estimasi jarak (dalam kilometer) antara dua koordinat.
  double calculateDistanceKm({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) {
    final meters = Geolocator.distanceBetween(fromLat, fromLng, toLat, toLng);
    return meters / 1000.0;
  }

  /// Mengambil detail terbaru 1 barang berdasarkan `id` dari tabel `public.items`.
  Future<ExploreItem?> fetchItemById(String itemId) async {
    if (!SupabaseConfig.isConfigured) {
      throw Exception(
        'Koneksi Supabase belum aktif. Pastikan file .env sudah diisi dengan benar.',
      );
    }

    final response = await SupabaseConfig.client
        .from('items')
        .select()
        .eq('id', itemId)
        .maybeSingle();

    if (response == null) return null;
    return ExploreItem.fromJson(response);
  }

  /// Mengambil profil publik pemilik barang dari view `public.public_profiles`
  /// (menjamin TTL, alamat lengkap, no. HP & dokumen KYC tidak pernah diambil).
  Future<PublicOwnerProfile?> fetchPublicOwnerProfile(String ownerId) async {
    if (!SupabaseConfig.isConfigured || ownerId.isEmpty) return null;

    final response = await SupabaseConfig.client
        .from('public_profiles')
        .select('id, full_name, city_label, kyc_status')
        .eq('id', ownerId)
        .maybeSingle();

    if (response == null) return null;
    return PublicOwnerProfile.fromJson(response);
  }
}
