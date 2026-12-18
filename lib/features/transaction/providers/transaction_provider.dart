import 'package:flutter/foundation.dart';
import 'package:swara/features/transaction/models/dispute_model.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/repositories/transaction_repository.dart';

/// Tab arah penawaran pada halaman daftar transaksi (T13).
enum TransactionOfferTab { incoming, outgoing }

/// Filter ringkas status penawaran & transaksi berjalan (T13 -> T14).
enum TransactionStatusFilter { all, pending, active, finished }

/// Provider state manajemen modul Transaksi (T13 Reserved + T14 Escrow & COD).
///
/// State daftar penawaran (T13) dan state detail Escrow/COD (T14) dipisahkan
/// agar pesan umpan balik maupun loading tidak saling menimpa saat navigasi.
class TransactionProvider extends ChangeNotifier {
  TransactionProvider({TransactionRepository? repository})
      : _repository = repository ?? TransactionRepository();

  final TransactionRepository _repository;

  // --- State Daftar Penawaran & Penguncian (T13) ---
  bool _isLoading = false;
  String? _errorMessage;
  String? _processingListOfferId;
  String? _listActionMessage;
  String? _listActionErrorMessage;
  AcceptOfferResult? _lastAcceptResult;
  TransactionOfferTab _activeTab = TransactionOfferTab.incoming;
  TransactionStatusFilter _statusFilter = TransactionStatusFilter.all;
  List<OfferModel> _offers = const [];

  // --- State Detail Escrow & COD (T14) ---
  OfferModel? _activeOffer;
  DisputeModel? _activeDispute;
  bool _isDetailLoading = false;
  bool _isDetailSubmitting = false;
  String? _detailErrorMessage;
  String? _detailActionMessage;
  String? _detailActionErrorMessage;
  String _selectedPaymentMethod = PaymentChannel.qris;

  // Getters T13 (List)
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get processingOfferId => _processingListOfferId;
  String? get actionMessage => _listActionMessage;
  String? get actionErrorMessage => _listActionErrorMessage;
  AcceptOfferResult? get lastAcceptResult => _lastAcceptResult;
  TransactionOfferTab get activeTab => _activeTab;
  TransactionStatusFilter get statusFilter => _statusFilter;

  // Getters T14 (Detail Escrow & COD)
  OfferModel? get activeOffer => _activeOffer;
  DisputeModel? get activeDispute => _activeDispute;
  bool get isDetailLoading => _isDetailLoading;
  bool get isDetailSubmitting => _isDetailSubmitting;
  String? get detailErrorMessage => _detailErrorMessage;
  String? get detailActionMessage => _detailActionMessage;
  String? get detailActionErrorMessage => _detailActionErrorMessage;
  String get selectedPaymentMethod => _selectedPaymentMethod;

  String? get currentUserId => _repository.currentUserId;

  bool isProcessingOffer(String offerId) => _processingListOfferId == offerId;

  /// Penawaran masuk ke barang milik pengguna aktif.
  List<OfferModel> get incomingOffers {
    final userId = currentUserId;
    if (userId == null) return const [];
    return _offers.where((offer) => offer.targetOwnerId == userId).toList();
  }

  /// Penawaran yang diajukan pengguna aktif ke barang lain.
  List<OfferModel> get outgoingOffers {
    final userId = currentUserId;
    if (userId == null) return const [];
    return _offers.where((offer) => offer.proposerId == userId).toList();
  }

  /// Penawaran sesuai tab & filter status aktif pada `TransactionListScreen`.
  List<OfferModel> get visibleOffers {
    final baseList = _activeTab == TransactionOfferTab.incoming
        ? incomingOffers
        : outgoingOffers;

    return switch (_statusFilter) {
      TransactionStatusFilter.all => baseList,
      TransactionStatusFilter.pending =>
        baseList.where((o) => o.isPending).toList(),
      TransactionStatusFilter.active => baseList
          .where(
            (o) =>
                o.isAccepted || o.isInEscrow || o.isShipped || o.isDisputed,
          )
          .toList(),
      TransactionStatusFilter.finished => baseList
          .where(
            (o) =>
                o.isCompleted ||
                o.isRejected ||
                o.isCancelledReserved ||
                o.isAutoCancelled,
          )
          .toList(),
    };
  }

  int get pendingIncomingCount =>
      incomingOffers.where((offer) => offer.isPending).length;

  void selectTab(TransactionOfferTab tab) {
    if (_activeTab == tab) return;
    _activeTab = tab;
    notifyListeners();
  }

  void selectStatusFilter(TransactionStatusFilter filter) {
    if (_statusFilter == filter) return;
    _statusFilter = filter;
    notifyListeners();
  }

  void selectPaymentMethod(String method) {
    if (!PaymentChannel.all.contains(method) || _selectedPaymentMethod == method) {
      return;
    }
    _selectedPaymentMethod = method;
    notifyListeners();
  }

  /// Memuat ulang seluruh penawaran milik pengguna dari Repository (T13).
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

  /// Menyetujui 1 penawaran via RPC `accept_offer` sehingga barang terkunci `reserved` (T13).
  Future<AcceptOfferResult?> acceptOffer(String offerId) async {
    if (_processingListOfferId != null) return null;

    final offer = _findOfferById(offerId);
    if (offer != null && !offer.canBeApprovedBy(currentUserId)) {
      _listActionErrorMessage =
          'Penawaran tidak dapat disetujui karena status barang atau penawaran sudah berubah.';
      notifyListeners();
      return null;
    }

    _processingListOfferId = offerId;
    _listActionMessage = null;
    _listActionErrorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.acceptOffer(offerId);
      _lastAcceptResult = result;
      _listActionMessage = _buildReservedSuccessMessage(result);
      _offers = await _repository.fetchUserOffers();
      return result;
    } catch (e) {
      _listActionErrorMessage = _cleanErrorMessage(e);
      return null;
    } finally {
      _processingListOfferId = null;
      notifyListeners();
    }
  }

  /// Menolak penawaran masuk dengan alasan wajib (T13).
  Future<bool> rejectOffer({
    required String offerId,
    required String reason,
  }) async {
    if (_processingListOfferId != null) return false;

    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      _listActionErrorMessage = 'Alasan penolakan wajib diisi.';
      notifyListeners();
      return false;
    }

    _processingListOfferId = offerId;
    _listActionMessage = null;
    _listActionErrorMessage = null;
    notifyListeners();

    try {
      await _repository.rejectOffer(offerId: offerId, reason: trimmedReason);
      _listActionMessage =
          'Penawaran ditolak dan notifikasi telah dikirim ke pengaju.';
      _offers = await _repository.fetchUserOffers();
      return true;
    } catch (e) {
      _listActionErrorMessage = _cleanErrorMessage(e);
      return false;
    } finally {
      _processingListOfferId = null;
      notifyListeners();
    }
  }

  /// Memuat detail transaksi Escrow/COD & sengketa terbaru berdasarkan [offerId] (T14).
  Future<void> loadOfferDetail(String offerId) async {
    final trimmedId = offerId.trim();
    _isDetailLoading = true;
    _detailErrorMessage = null;
    _detailActionMessage = null;
    _detailActionErrorMessage = null;
    _activeOffer = null;
    _activeDispute = null;
    notifyListeners();

    if (trimmedId.isEmpty) {
      _isDetailLoading = false;
      notifyListeners();
      return;
    }

    try {
      final fetched = await _repository.fetchOfferById(trimmedId);
      _activeOffer = fetched;
      if (fetched != null) {
        _upsertOfferInList(fetched);
        if (fetched.paymentMethod != null &&
            PaymentChannel.all.contains(fetched.paymentMethod)) {
          _selectedPaymentMethod = fetched.paymentMethod!;
        } else {
          _selectedPaymentMethod = PaymentChannel.qris;
        }
        if (fetched.isDisputed) {
          _activeDispute = await _repository.fetchDisputeByOfferId(trimmedId);
        }
      }
    } catch (e) {
      _detailErrorMessage = _cleanErrorMessage(e);
    } finally {
      _isDetailLoading = false;
      notifyListeners();
    }
  }

  /// Mengubah metode antara Ekspedisi+Escrow dan COD sebelum ada setoran (T14).
  Future<bool> changeLogisticsMethod({
    required OfferModel offer,
    required String logisticsType,
  }) async {
    if (offer.logisticsType == logisticsType) return true;
    return _runDetailAction(
      action: () => _repository.updateLogisticsMethod(
        offer: offer,
        logisticsType: logisticsType,
      ),
      successMessageBuilder: (updated) => updated.isCod
          ? 'Metode transaksi diubah ke COD (melewati Escrow).'
          : 'Metode transaksi diubah ke Ekspedisi + Escrow.',
    );
  }

  /// Mensimulasikan pembayaran digital (QRIS/OVO/Transfer) ke Escrow (T14).
  Future<bool> payEscrowDeposit(OfferModel offer) {
    return _runDetailAction(
      action: () => _repository.submitEscrowPayment(
        offer: offer,
        paymentMethod: _selectedPaymentMethod,
      ),
      successMessageBuilder: (updated) => updated.isInEscrow
          ? 'Pembayaran via ${updated.paymentMethodLabel} berhasil. Dana kedua pihak terkunci di Escrow!'
          : 'Setoran via ${updated.paymentMethodLabel} tercatat. Menunggu setoran partner untuk mengunci Escrow.',
    );
  }

  /// Menandai barang sudah dikirim dan memulai tenggat auto-complete 3×24 jam (T14).
  Future<bool> markShipped(OfferModel offer) {
    return _runDetailAction(
      action: () => _repository.markOfferShipped(offer),
      successMessageBuilder: (_) =>
          'Pengiriman dicatat. Tenggat konfirmasi otomatis 3×24 jam dimulai.',
    );
  }

  /// Mengonfirmasi transaksi selesai (Escrow diterima / serah terima COD) (T14).
  Future<bool> confirmCompleted(OfferModel offer) {
    return _runDetailAction(
      action: () => _repository.confirmTransactionCompleted(offer),
      successMessageBuilder: (updated) => updated.isCod
          ? 'Serah terima COD dikonfirmasi selesai!'
          : 'Transaksi selesai dan dana Escrow telah dilepaskan.',
    );
  }

  /// Membatalkan transaksi aktif sebelum barang dikirim/diserahterimakan (T14).
  Future<bool> cancelTransaction({
    required OfferModel offer,
    required String reason,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      _detailActionErrorMessage = 'Alasan pembatalan wajib diisi.';
      notifyListeners();
      return false;
    }

    return _runDetailAction(
      action: () => _repository.cancelTransaction(
        offer: offer,
        reason: trimmedReason,
      ),
      successMessageBuilder: (_) => 'Transaksi berhasil dibatalkan.',
    );
  }

  /// Mengajukan komplain/sengketa untuk menahan pencairan Escrow hingga putusan Admin (T14).
  Future<bool> submitDispute({
    required OfferModel offer,
    required String reason,
    Uint8List? evidenceBytes,
    String? evidenceFileName,
  }) async {
    if (_isDetailSubmitting) return false;

    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      _detailActionErrorMessage = 'Alasan komplain/sengketa wajib diisi.';
      notifyListeners();
      return false;
    }

    _isDetailSubmitting = true;
    _detailActionMessage = null;
    _detailActionErrorMessage = null;
    notifyListeners();

    try {
      final dispute = await _repository.submitDispute(
        offer: offer,
        reason: trimmedReason,
        evidenceBytes: evidenceBytes,
        evidenceFileName: evidenceFileName,
      );
      _activeDispute = dispute;

      final refreshed = await _repository.fetchOfferById(offer.id) ??
          offer.copyWith(status: OfferStatus.disputed);
      _activeOffer = refreshed;
      _upsertOfferInList(refreshed);
      _detailActionMessage =
          'Komplain diajukan. Pencairan dana Escrow ditahan hingga diputus Admin Escrow.';
      return true;
    } catch (e) {
      _detailActionErrorMessage = _cleanErrorMessage(e);
      return false;
    } finally {
      _isDetailSubmitting = false;
      notifyListeners();
    }
  }

  /// Mensimulasikan lewat tenggat (2×24j auto-cancel / 3×24j auto-complete) (T14).
  Future<bool> simulateDeadlineExpired(OfferModel offer) async {
    if (_isDetailSubmitting) return false;

    _isDetailSubmitting = true;
    _detailActionMessage = null;
    _detailActionErrorMessage = null;
    notifyListeners();

    try {
      await _repository.simulateDeadlineExpired(offer);
      final refreshed = await _repository.fetchOfferById(offer.id);
      if (refreshed != null) {
        _activeOffer = refreshed;
        _upsertOfferInList(refreshed);
      }
      _offers = await _repository.fetchUserOffers();
      _detailActionMessage = offer.isShipped
          ? 'Simulasi tenggat 3×24 jam berhasil: transaksi berstatus Selesai Otomatis.'
          : 'Simulasi tenggat 2×24 jam berhasil: transaksi berstatus Batal Otomatis.';
      return true;
    } catch (e) {
      _detailActionErrorMessage = _cleanErrorMessage(e);
      return false;
    } finally {
      _isDetailSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> _runDetailAction({
    required Future<OfferModel> Function() action,
    required String Function(OfferModel updated) successMessageBuilder,
  }) async {
    if (_isDetailSubmitting) return false;

    _isDetailSubmitting = true;
    _detailActionMessage = null;
    _detailActionErrorMessage = null;
    notifyListeners();

    try {
      final updated = await action();
      _activeOffer = updated;
      _upsertOfferInList(updated);
      _detailActionMessage = successMessageBuilder(updated);
      return true;
    } catch (e) {
      _detailActionErrorMessage = _cleanErrorMessage(e);
      return false;
    } finally {
      _isDetailSubmitting = false;
      notifyListeners();
    }
  }

  void clearActionFeedback() {
    if (_listActionMessage == null &&
        _listActionErrorMessage == null &&
        _lastAcceptResult == null) {
      return;
    }
    _listActionMessage = null;
    _listActionErrorMessage = null;
    _lastAcceptResult = null;
    notifyListeners();
  }

  void clearDetailFeedback() {
    if (_detailActionMessage == null && _detailActionErrorMessage == null) {
      return;
    }
    _detailActionMessage = null;
    _detailActionErrorMessage = null;
    notifyListeners();
  }

  void _upsertOfferInList(OfferModel updated) {
    final index = _offers.indexWhere((item) => item.id == updated.id);
    if (index == -1) {
      _offers = [updated, ..._offers];
    } else {
      final next = List<OfferModel>.from(_offers);
      next[index] = updated;
      _offers = next;
    }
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
    const prefixes = [
      'Exception: ',
      'StateError: ',
      'Bad state: ',
      'Invalid argument(s): ',
    ];
    for (final prefix in prefixes) {
      if (text.startsWith(prefix)) {
        return text.substring(prefix.length);
      }
    }
    return text;
  }
}
