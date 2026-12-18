import 'package:flutter/foundation.dart';
import 'package:swara/features/explore/models/explore_item.dart';
import 'package:swara/features/explore/models/public_owner_profile.dart';
import 'package:swara/features/explore/repositories/explore_repository.dart';

/// Provider state untuk Detail Barang Screen — Task T08 (PIC: Guntur).
///
/// Mengelola pemuatan detail barang terbaru & profil publik pemilik
/// (`public_profiles`) untuk menjamin privasi data pengguna.
class ItemDetailProvider extends ChangeNotifier {
  ItemDetailProvider({ExploreRepository? repository})
    : _repository = repository ?? ExploreRepository();

  final ExploreRepository _repository;

  ExploreItem? _item;
  PublicOwnerProfile? _ownerProfile;
  bool _isLoading = false;
  String? _errorMessage;

  ExploreItem? get item => _item;
  PublicOwnerProfile? get ownerProfile => _ownerProfile;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isEmpty => !_isLoading && _errorMessage == null && _item == null;

  /// Memuat detail barang (baik dari objek `ExploreItem` yang sudah dikirim
  /// dari Beranda/Peta maupun berdasarkan `itemId`) beserta profil publik pemilik.
  Future<void> loadDetail({
    ExploreItem? initialItem,
    String? itemId,
  }) async {
    final targetId = initialItem?.id ?? itemId ?? '';
    if (targetId.isEmpty) {
      _item = null;
      _ownerProfile = null;
      _isLoading = false;
      _errorMessage = null;
      notifyListeners();
      return;
    }

    // Tampilkan data awal langsung bila tersedia (transisi Hero lebih mulus),
    // atau masuk state loading bila hanya menerima itemId.
    _item = initialItem;
    _ownerProfile = null;
    _isLoading = initialItem == null;
    _errorMessage = null;
    notifyListeners();

    try {
      final freshItem = await _repository.fetchItemById(targetId);
      if (freshItem != null) {
        _item = freshItem.copyWith(distanceKm: initialItem?.distanceKm);
      }

      final ownerId = _item?.ownerId ?? '';
      if (ownerId.isNotEmpty) {
        _ownerProfile = await _repository.fetchPublicOwnerProfile(ownerId);
      }
    } catch (e) {
      // Jika sudah punya initialItem, tetap tampilkan konten tanpa gagal total.
      if (_item == null) {
        _errorMessage = _friendlyErrorMessage(e);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  String _friendlyErrorMessage(Object error) {
    final text = error.toString();
    if (text.contains('Koneksi Supabase belum aktif')) {
      return 'Koneksi Supabase belum aktif. Periksa file .env terlebih dahulu.';
    }
    if (text.contains('SocketException') || text.contains('Failed host lookup')) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet kamu.';
    }
    return 'Gagal memuat detail barang. Silakan coba lagi.';
  }
}
