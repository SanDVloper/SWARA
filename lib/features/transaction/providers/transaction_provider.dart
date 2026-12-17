import 'package:flutter/foundation.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/features/transaction/models/offer_item_summary.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/repositories/transaction_repository.dart';

/// Provider modul transaksi (`ChangeNotifier`) untuk mengelola state form
/// pengajuan Beli, Barter, dan Tukar Tambah (`T12`).
class TransactionProvider extends ChangeNotifier {
  TransactionProvider({TransactionRepository? repository})
    : _repository = repository ?? TransactionRepository();

  final TransactionRepository _repository;

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _submitErrorMessage;

  OfferItemSummary? _targetItem;
  List<OfferItemSummary> _myAvailableItems = [];
  bool _isUnder17 = false;

  String _selectedType = OfferType.barter;
  OfferItemSummary? _selectedOfferedItem;
  int _cashTopup = 0;
  OfferModel? _lastCreatedOffer;

  // --- Getters state UI ---
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  String? get submitErrorMessage => _submitErrorMessage;
  bool get isUsingFallback => _repository.isUsingFallback;

  OfferItemSummary? get targetItem => _targetItem;
  List<OfferItemSummary> get myAvailableItems =>
      List.unmodifiable(_myAvailableItems);
  bool get isUnder17 => _isUnder17;
  bool get isTargetEmpty => !_isLoading && _errorMessage == null && _targetItem == null;

  String get selectedType => _selectedType;
  OfferItemSummary? get selectedOfferedItem => _selectedOfferedItem;
  int get cashTopup => _cashTopup;
  OfferModel? get lastCreatedOffer => _lastCreatedOffer;

  /// Daftar mode transaksi yang diizinkan oleh barang target.
  List<String> get supportedModes {
    final target = _targetItem;
    if (target == null) return const [];
    final modes = OfferType.all.where(target.supportsMode).toList();
    return modes.isEmpty ? const [OfferType.barter] : modes;
  }

  /// Menentukan logistik otomatis (`'ekspedisi'` vs `'cod'`) dari barang terlibat.
  String get effectiveLogisticsType {
    final target = _targetItem;
    if (target == null) return 'ekspedisi';

    final targetLogistics = BusinessRules.determineLogisticsType(
      weightKg: target.weightKg,
      isBulky: target.isBulky,
    );
    final offered = _selectedOfferedItem;
    final offeredLogistics = (_selectedType == OfferType.beli || offered == null)
        ? 'ekspedisi'
        : BusinessRules.determineLogisticsType(
            weightKg: offered.weightKg,
            isBulky: offered.isBulky,
          );

    return (targetLogistics == 'cod' || offeredLogistics == 'cod')
        ? 'cod'
        : 'ekspedisi';
  }

  /// Menghitung persentase selisih estimasi nilai pada mode `barter` / `tukar_tambah`.
  double get valueGapPercent {
    final target = _targetItem;
    final offered = _selectedOfferedItem;
    if (target == null || offered == null || _selectedType == OfferType.beli) {
      return 0;
    }
    return BusinessRules.calculateValueGapPercent(
      offeredValue: offered.estimatedValue,
      targetValue: target.estimatedValue,
    );
  }

  /// Peringatan non-blocking jika ketimpangan nilai barter melebihi 20%.
  bool get hasValueGapWarning {
    final target = _targetItem;
    final offered = _selectedOfferedItem;
    if (target == null || offered == null || _selectedType == OfferType.beli) {
      return false;
    }
    return BusinessRules.hasSignificantValueGap(
      offeredValue: offered.estimatedValue,
      targetValue: target.estimatedValue,
    );
  }

  /// Nilai transaksi efektif untuk pengecekan batas usia `< 17` tahun.
  int get effectiveTransactionValue {
    final targetValue = _targetItem?.estimatedValue ?? 0;
    final offeredValue = _selectedOfferedItem?.estimatedValue ?? 0;

    switch (_selectedType) {
      case OfferType.beli:
        return _cashTopup > 0 ? _cashTopup : targetValue;
      case OfferType.barter:
        return offeredValue > targetValue ? offeredValue : targetValue;
      case OfferType.tukarTambah:
        final combinedOffer = offeredValue + _cashTopup;
        return combinedOffer > targetValue ? combinedOffer : targetValue;
      default:
        return targetValue;
    }
  }

  /// Bernilai `true` jika user `< 17` tahun mencoba transaksi di atas Rp 500.000.
  bool get isBlockedByUnder17Limit {
    return !BusinessRules.isAllowedForAge(
      isUnder17User: _isUnder17,
      transactionValue: effectiveTransactionValue,
    );
  }

  /// Pesan pemblokiran batas usia `< 17` tahun dalam Bahasa Indonesia.
  String? get under17LimitMessage {
    if (!isBlockedByUnder17Limit) return null;
    final maxLabel = CurrencyFormatter.formatRupiah(
      BusinessRules.maxUnder17TransactionValue,
    );
    return 'Pengguna di bawah 17 tahun dibatasi maksimal nilai transaksi $maxLabel.';
  }

  /// Memuat barang target, daftar barang `available` milik user, dan status `< 17`.
  Future<void> loadCreateOfferData({
    OfferItemSummary? targetItem,
    String? targetItemId,
    bool? overrideUnder17,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _submitErrorMessage = null;
    _lastCreatedOffer = null;
    notifyListeners();

    try {
      OfferItemSummary? resolvedTarget = targetItem;
      if (resolvedTarget == null && targetItemId != null) {
        resolvedTarget = await _repository.getTargetItemById(targetItemId);
      } else if (resolvedTarget == null && _repository.isUsingFallback) {
        resolvedTarget = _repository.getDummyTargetItem();
      }

      final myItems = await _repository.getMyAvailableItems();
      final under17 =
          overrideUnder17 ?? await _repository.isCurrentUserUnder17();

      _targetItem = resolvedTarget;
      _myAvailableItems = myItems;
      _isUnder17 = under17;

      final availableModes = supportedModes;
      _selectedType = availableModes.isNotEmpty
          ? availableModes.first
          : OfferType.barter;

      _selectedOfferedItem =
          (_selectedType != OfferType.beli && _myAvailableItems.isNotEmpty)
          ? _myAvailableItems.first
          : null;
      _syncDefaultCashTopup();
    } catch (_) {
      _errorMessage =
          'Gagal memuat data pengajuan penawaran. Periksa koneksi lalu coba lagi.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Mengganti mode transaksi (`beli`, `barter`, atau `tukar_tambah`).
  void selectType(String type) {
    if (!supportedModes.contains(type) || _selectedType == type) return;
    _selectedType = type;
    _submitErrorMessage = null;

    if (type == OfferType.beli) {
      _selectedOfferedItem = null;
    } else if (_selectedOfferedItem == null && _myAvailableItems.isNotEmpty) {
      _selectedOfferedItem = _myAvailableItems.first;
    }

    _syncDefaultCashTopup();
    notifyListeners();
  }

  /// Memilih barang milik sendiri yang akan diajukan (mendukung penawaran ganda).
  void selectOfferedItem(OfferItemSummary? item) {
    _selectedOfferedItem = item;
    _submitErrorMessage = null;
    if (_selectedType == OfferType.tukarTambah) {
      _syncDefaultCashTopup();
    }
    notifyListeners();
  }

  /// Memperbarui nominal tunai (`cash_topup`) dari input form.
  void setCashTopup(int amount) {
    final normalized = amount < 0 ? 0 : amount;
    if (_cashTopup == normalized) return;
    _cashTopup = normalized;
    _submitErrorMessage = null;
    notifyListeners();
  }

  /// Mengubah string angka dari `TextFormField` menjadi nominal `cashTopup`.
  void setCashTopupFromText(String rawValue) {
    final digitsOnly = rawValue.replaceAll(RegExp(r'[^0-9]'), '');
    final parsed = int.tryParse(digitsOnly) ?? 0;
    setCashTopup(parsed);
  }

  /// Memvalidasi aturan bisnis lalu mengirim penawaran baru ke Repository.
  Future<bool> submitOffer() async {
    _submitErrorMessage = _validateBeforeSubmit();
    if (_submitErrorMessage != null) {
      notifyListeners();
      return false;
    }

    final target = _targetItem!;
    _isSubmitting = true;
    notifyListeners();

    try {
      final created = await _repository.createOffer(
        targetItem: target,
        type: _selectedType,
        offeredItem: _selectedType == OfferType.beli
            ? null
            : _selectedOfferedItem,
        cashTopup: _selectedType == OfferType.barter ? 0 : _cashTopup,
      );
      _lastCreatedOffer = created;
      _submitErrorMessage = null;
      return true;
    } catch (_) {
      _submitErrorMessage =
          'Gagal mengirim penawaran ke server. Silakan coba lagi.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  void clearSubmitError() {
    if (_submitErrorMessage == null) return;
    _submitErrorMessage = null;
    notifyListeners();
  }

  void _syncDefaultCashTopup() {
    final targetValue = _targetItem?.estimatedValue ?? 0;
    if (_selectedType == OfferType.beli) {
      _cashTopup = targetValue;
    } else if (_selectedType == OfferType.barter) {
      _cashTopup = 0;
    } else if (_selectedType == OfferType.tukarTambah) {
      final offeredValue = _selectedOfferedItem?.estimatedValue ?? 0;
      final diff = targetValue - offeredValue;
      _cashTopup = diff > 0 ? diff : 0;
    }
  }

  String? _validateBeforeSubmit() {
    final target = _targetItem;
    if (target == null) {
      return 'Data barang target tidak ditemukan.';
    }
    if (!target.isAvailable) {
      return 'Barang target sudah berstatus reserved atau tidak tersedia.';
    }
    if (target.ownerId == _repository.getCurrentUserId()) {
      return 'Kamu tidak dapat mengajukan penawaran untuk barang milik sendiri.';
    }
    if (!target.supportsMode(_selectedType)) {
      return 'Barang target tidak mendukung mode transaksi ini.';
    }

    if (_selectedType != OfferType.beli) {
      final offered = _selectedOfferedItem;
      if (offered == null) {
        return 'Pilih salah satu barang milikmu yang berstatus available.';
      }
      if (!offered.isAvailable) {
        return 'Barang yang kamu pilih sudah berstatus reserved.';
      }
    }

    if (_selectedType == OfferType.beli && _cashTopup <= 0) {
      return 'Nominal penawaran beli harus lebih dari Rp 0.';
    }
    if (_selectedType == OfferType.tukarTambah && _cashTopup <= 0) {
      return 'Nominal tambah tunai harus lebih dari Rp 0 untuk Tukar Tambah.';
    }

    if (isBlockedByUnder17Limit) {
      return under17LimitMessage;
    }

    return null;
  }
}
