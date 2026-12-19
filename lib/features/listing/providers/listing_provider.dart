import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:swara/features/listing/models/item_model.dart';
import 'package:swara/features/listing/models/survey_schema.dart';
import 'package:swara/features/listing/repositories/listing_repository.dart';

/// Provider untuk mengelola state Upload Barang & Etalase Saya.
class ListingProvider extends ChangeNotifier {
  ListingProvider({ListingRepository? repository})
      : _repository = repository ?? ListingRepository();

  final ListingRepository _repository;

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  List<ItemModel> _myItems = [];

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  List<ItemModel> get myItems => _myItems;

  /// Mengunggah foto dan menyimpan barang baru ke Supabase.
  Future<bool> submitItem({
    required String title,
    required String description,
    required String category,
    required List<String> transactionModes,
    required int estimatedValue,
    required double weightKg,
    required bool isBulky,
    required Map<String, bool> surveyAnswers,
    required String minusNote,
    required List<XFile> photos,
    required String cityLabel,
    double? lat,
    double? lng,
  }) async {
    final userId = _repository.currentUserId;
    if (userId == null) {
      _errorMessage = 'Sesi login tidak ditemukan. Silakan masuk kembali.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<String> uploadedUrls = [];
      for (final photo in photos) {
        final url = await _repository.uploadItemPhoto(photo, userId);
        uploadedUrls.add(url);
      }

      final logisticsType = SurveySchema.determineLogistics(
        weightKg: weightKg,
        isBulky: isBulky,
      );
      final surveyScore = SurveySchema.calculateScore(category, surveyAnswers);

      final item = ItemModel(
        id: '',
        ownerId: userId,
        title: title.trim(),
        description: description.trim(),
        category: category,
        transactionModes: transactionModes,
        estimatedValue: estimatedValue,
        weightKg: weightKg,
        isBulky: isBulky,
        logisticsType: logisticsType,
        surveyAnswers: surveyAnswers,
        surveyScore: surveyScore,
        minusNote: minusNote.trim(),
        photoUrls: uploadedUrls,
        cityLabel: cityLabel.trim(),
        lat: lat,
        lng: lng,
        status: 'available',
      );

      final created = await _repository.createItem(item);
      _myItems = [created, ..._myItems];
      await _repository.clearDraft();

      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Gagal mengunggah barang: $e';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  /// Menyimpan draft form ke SharedPreferences.
  Future<void> saveDraft(Map<String, dynamic> draft) async {
    await _repository.saveDraft(draft);
  }

  /// Memuat draft form dari SharedPreferences.
  Future<Map<String, dynamic>?> loadDraft() async {
    return _repository.loadDraft();
  }

  /// Memuat daftar barang milik pengguna saat ini.
  Future<void> loadMyItems() async {
    final userId = _repository.currentUserId;
    if (userId == null) {
      _errorMessage = 'Silakan login untuk melihat etalase Anda.';
      notifyListeners();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _myItems = await _repository.fetchMyItems(userId);
    } catch (e) {
      _errorMessage = 'Gagal memuat etalase barang: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Memperbarui barang (hanya jika status `available`).
  Future<bool> updateMyItem(
    ItemModel item,
    Map<String, dynamic> updates,
  ) async {
    if (item.status != 'available') {
      _errorMessage = item.status == 'completed'
          ? 'Barang yang sudah terjual tidak dapat diubah.'
          : 'Barang berstatus ${item.status} tidak dapat diubah.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.updateItem(item.id, updates);
      await loadMyItems();
      return true;
    } catch (e) {
      _errorMessage = 'Gagal memperbarui barang: $e';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Menghapus barang (hanya jika status `available`).
  Future<bool> deleteMyItem(ItemModel item) async {
    if (item.status != 'available') {
      _errorMessage = item.status == 'completed'
          ? 'Barang yang sudah terjual tidak dapat dihapus.'
          : 'Barang berstatus ${item.status} tidak dapat dihapus.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.deleteItem(item.id);
      _myItems.removeWhere((element) => element.id == item.id);
      return true;
    } catch (e) {
      _errorMessage = 'Gagal menghapus barang: $e';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Membersihkan daftar etalase saat pengguna logout agar tidak bocor ke akun lain.
  void resetSessionState() {
    _myItems = [];
    _isLoading = false;
    _isSubmitting = false;
    _errorMessage = null;
    notifyListeners();
  }
}
