import 'package:flutter/foundation.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/repositories/transaction_repository.dart';

/// Filter tab aktif pada halaman daftar penawaran & transaksi.
enum TransactionOfferTab { incoming, outgoing }

/// Provider state manajemen modul Transaksi (T13: Persetujuan & Penguncian Reserved).
///
/// Menghubungkan Screen dengan [TransactionRepository] tanpa membiarkan
/// Screen menyentuh Supabase secara langsung.
class TransactionProvider extends ChangeNotifier {
  TransactionProvider({
    TransactionRepository? repository,
    this._currentUserIdOverride,
  }) : _repository = repository ?? TransactionRepository();

  final TransactionRepository _repository;
  final String? _currentUserIdOverride;

  bool _isLoading = false;
  String? _errorMessage;
  String? _processingOfferId;
  String? _actionMessage;
  String? _actionErrorMessage;
  AcceptOfferResult? _lastAcceptResult;
  TransactionOfferTab _activeTab = TransactionOfferTab.incoming;
  List<OfferModel> _offers = const [];

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get processingOfferId => _processingOfferId;
  String? get actionMessage => _actionMessage;
  String? get actionErrorMessage => _actionErrorMessage;
  AcceptOfferResult? get lastAcceptResult => _lastAcceptResult;
  TransactionOfferTab get activeTab => _activeTab;

  String? get currentUserId =>
      _currentUserIdOverride ?? _repository.currentUserId;

  bool isProcessingOffer(String offerId) => _processingOfferId == offerId;

  /// Daftar penawaran yang masuk ke barang milik pengguna aktif.
  List<OfferModel> get incomingOffers {
    final userId = currentUserId;
    if (userId == null) return const [];
    return _offers.where((offer) => offer.targetOwnerId == userId).toList();
  }

  /// Daftar penawaran yang diajukan oleh pengguna aktif ke barang orang lain.
  List<OfferModel> get outgoingOffers {
    final userId = currentUserId;
    if (userId == null) return const [];
    return _offers.where((offer) => offer.proposerId == userId).toList();
  }

  /// Daftar penawaran yang tampil sesuai tab aktif.
  List<OfferModel> get visibleOffers => _activeTab == TransactionOfferTab.incoming
      ? incomingOffers
      : outgoingOffers;

  int get pendingIncomingCount =>
      incomingOffers.where((offer) => offer.isPending).length;

  /// Mengganti tab antara Penawaran Masuk dan Penawaran Terkirim.
  void selectTab(TransactionOfferTab tab) {
    if (_activeTab == tab) return;
    _activeTab = tab;
    notifyListeners();
  }

  /// Memuat ulang seluruh penawaran milik pengguna dari Repository.
  Future<void> loadOffers() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _offers = await _repository.fetchUserOffers();
    } catch (e) {
      _errorMessage = _cleanErrorMessage(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Menyetujui 1 penawaran sehingga kedua barang terkunci `reserved` dan
  /// penawaran ganda lainnya otomatis berubah menjadi `cancelled_reserved`.
  Future<AcceptOfferResult?> acceptOffer(String offerId) async {
    if (_processingOfferId != null) return null;

    final offer = _findOfferById(offerId);
    if (offer != null && !offer.canBeApprovedBy(currentUserId)) {
      _actionErrorMessage =
          'Penawaran tidak dapat disetujui karena status barang atau penawaran sudah berubah.';
      notifyListeners();
      return null;
    }

    _processingOfferId = offerId;
    _actionMessage = null;
    _actionErrorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.acceptOffer(offerId);
      _lastAcceptResult = result;
      _actionMessage = _buildReservedSuccessMessage(result);

      // Sinkronkan ulang data dari server agar status `reserved` dan
      // `cancelled_reserved` pada penawaran ganda tampil akurat.
      _offers = await _repository.fetchUserOffers();
      return result;
    } catch (e) {
      _actionErrorMessage = _cleanErrorMessage(e);
      return null;
    } finally {
      _processingOfferId = null;
      notifyListeners();
    }
  }

  /// Menolak penawaran masuk dengan alasan yang jelas.
  Future<bool> rejectOffer({
    required String offerId,
    required String reason,
  }) async {
    if (_processingOfferId != null) return false;

    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      _actionErrorMessage = 'Alasan penolakan wajib diisi.';
      notifyListeners();
      return false;
    }

    _processingOfferId = offerId;
    _actionMessage = null;
    _actionErrorMessage = null;
    notifyListeners();

    try {
      await _repository.rejectOffer(offerId: offerId, reason: trimmedReason);
      _actionMessage =
          'Penawaran ditolak dan notifikasi telah dikirim ke pengaju.';
      _offers = await _repository.fetchUserOffers();
      return true;
    } catch (e) {
      _actionErrorMessage = _cleanErrorMessage(e);
      return false;
    } finally {
      _processingOfferId = null;
      notifyListeners();
    }
  }

  /// Menghapus pesan umpan balik aksi setelah dibaca pengguna.
  void clearActionFeedback() {
    if (_actionMessage == null &&
        _actionErrorMessage == null &&
        _lastAcceptResult == null) {
      return;
    }
    _actionMessage = null;
    _actionErrorMessage = null;
    _lastAcceptResult = null;
    notifyListeners();
  }

  OfferModel? _findOfferById(String offerId) {
    for (final offer in _offers) {
      if (offer.id == offerId) return offer;
    }
    return null;
  }

  String _buildReservedSuccessMessage(AcceptOfferResult result) {
    if (result.cancelledCompetingOffers > 0) {
      return 'Penawaran disetujui. Barang terkunci reserved dan '
          '${result.cancelledCompetingOffers} penawaran ganda lainnya otomatis dibatalkan.';
    }
    return 'Penawaran disetujui. Barang kini berstatus reserved selama 48 jam untuk lanjut proses.';
  }

  String _cleanErrorMessage(Object error) {
    final text = error.toString();
    const prefixes = ['Exception: ', 'StateError: ', 'Bad state: '];
    for (final prefix in prefixes) {
      if (text.startsWith(prefix)) {
        return text.substring(prefix.length);
      }
    }
    return text;
  }
}
