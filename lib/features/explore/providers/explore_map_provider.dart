import 'package:flutter/foundation.dart';
import 'package:swara/features/explore/models/explore_filter.dart';
import 'package:swara/features/explore/models/explore_item.dart';
import 'package:swara/features/explore/repositories/explore_repository.dart';

/// Provider state untuk Peta Lokasi Lokal berbasis GPS — Task T07 (PIC: Guntur).
///
/// Mengelola posisi pengguna (GPS atau fallback Singaraja), daftar barang
/// `available` yang memiliki koordinat, perhitungan jarak, dan marker terpilih.
class ExploreMapProvider extends ChangeNotifier {
  ExploreMapProvider({ExploreRepository? repository})
    : _repository = repository ?? ExploreRepository();

  final ExploreRepository _repository;

  List<ExploreItem> _items = const [];
  LocationResult _userLocation = const LocationResult(
    lat: ExploreRepository.defaultLat,
    lng: ExploreRepository.defaultLng,
    isFallback: true,
    statusMessage: 'Memuat lokasi...',
  );
  ExploreItem? _selectedItem;
  bool _isLoading = false;
  String? _errorMessage;

  List<ExploreItem> get items => _items;
  LocationResult get userLocation => _userLocation;
  ExploreItem? get selectedItem => _selectedItem;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isEmpty => !_isLoading && _errorMessage == null && _items.isEmpty;

  /// Memuat posisi GPS (dengan fallback) dan daftar barang `available` untuk peta.
  Future<void> loadMapData() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _userLocation = await _repository.resolveUserLocation();

      final rawItems = await _repository.fetchAvailableItems(
        const ExploreFilter(),
      );

      final mapped = rawItems
          .where((item) => item.lat != null && item.lng != null)
          .map((item) {
            final distance = _repository.calculateDistanceKm(
              fromLat: _userLocation.lat,
              fromLng: _userLocation.lng,
              toLat: item.lat!,
              toLng: item.lng!,
            );
            return item.copyWith(distanceKm: distance);
          })
          .toList();

      mapped.sort(
        (a, b) => (a.distanceKm ?? 9999).compareTo(b.distanceKm ?? 9999),
      );

      _items = mapped;
      _selectedItem = mapped.isNotEmpty ? mapped.first : null;
    } catch (e) {
      _errorMessage = _friendlyErrorMessage(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Memilih barang dari marker peta untuk ditampilkan pada kartu pratinjau bawah.
  void selectItem(ExploreItem? item) {
    _selectedItem = item;
    notifyListeners();
  }

  String _friendlyErrorMessage(Object error) {
    final text = error.toString();
    if (text.contains('Koneksi Supabase belum aktif')) {
      return 'Koneksi Supabase belum aktif. Periksa file .env terlebih dahulu.';
    }
    if (text.contains('SocketException') || text.contains('Failed host lookup')) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet kamu.';
    }
    return 'Gagal memuat peta barang. Silakan coba lagi.';
  }
}
