import 'package:flutter/foundation.dart';
import 'package:swara/features/explore/models/explore_filter.dart';
import 'package:swara/features/explore/models/explore_item.dart';
import 'package:swara/features/explore/repositories/explore_repository.dart';

/// Provider state untuk Beranda / Explore Screen (T06).
///
/// Mengelola alur `Screen -> Provider -> Repository` termasuk state
/// Loading, Empty, Error, dan Success.
class ExploreProvider extends ChangeNotifier {
  ExploreProvider({ExploreRepository? repository})
    : _repository = repository ?? ExploreRepository();

  final ExploreRepository _repository;

  List<ExploreItem> _items = const [];
  ExploreFilter _filter = const ExploreFilter();
  bool _isLoading = false;
  bool _hasInitialized = false;
  String? _errorMessage;

  List<ExploreItem> get items => _items;
  ExploreFilter get filter => _filter;
  bool get isLoading => _isLoading;
  bool get hasInitialized => _hasInitialized;
  String? get errorMessage => _errorMessage;
  bool get isEmpty => !_isLoading && _errorMessage == null && _items.isEmpty;

  /// Memuat filter tersimpan (sekali di awal) lalu mengambil data barang dari Supabase.
  Future<void> initialize() async {
    if (_hasInitialized) return;
    _hasInitialized = true;
    _filter = await _repository.loadSavedFilter();
    await loadItems();
  }

  /// Mengambil daftar barang `available` sesuai filter aktif saat ini.
  Future<void> loadItems() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _items = await _repository.fetchAvailableItems(_filter);
    } catch (e) {
      _errorMessage = _friendlyErrorMessage(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Memperbarui kata kunci pencarian judul barang.
  Future<void> updateSearchQuery(String query) async {
    if (_filter.searchQuery == query) return;
    _filter = _filter.copyWith(searchQuery: query);
    await _repository.saveFilter(_filter);
    await loadItems();
  }

  /// Memilih kategori barang (`null` berarti "Semua").
  Future<void> selectCategory(String? category) async {
    if (_filter.category == category) return;
    _filter = _filter.copyWith(
      category: category,
      clearCategory: category == null,
    );
    await _repository.saveFilter(_filter);
    await loadItems();
  }

  /// Menerapkan filter lengkap dari BottomSheet Filter (mode, harga, lokasi).
  Future<void> applyFilter(ExploreFilter newFilter) async {
    _filter = newFilter;
    await _repository.saveFilter(_filter);
    await loadItems();
  }

  /// Mengatur ulang seluruh filter ke kondisi awal.
  Future<void> resetFilter() async {
    _filter = const ExploreFilter();
    await _repository.saveFilter(_filter);
    await loadItems();
  }

  /// Membersihkan state feed saat logout agar sesi berikutnya memuat ulang data segar.
  void resetSessionState() {
    _items = const [];
    _filter = const ExploreFilter();
    _isLoading = false;
    _hasInitialized = false;
    _errorMessage = null;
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
    return 'Gagal memuat daftar barang. Silakan coba lagi beberapa saat lagi.';
  }
}
