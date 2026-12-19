import 'package:flutter/foundation.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/features/transaction/models/admin_models.dart';
import 'package:swara/features/transaction/models/dispute_model.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/repositories/transaction_repository.dart';

/// Tab arah penawaran pada halaman daftar transaksi (T13).
enum TransactionOfferTab { incoming, outgoing }

/// Filter ringkas status penawaran & transaksi berjalan (T13 -> T14).
enum TransactionStatusFilter { all, pending, active, finished }

/// Tab aktif pada Panel Admin Escrow (T15).
enum AdminPanelTab { disputes, kyc, moderation }

/// Provider state manajemen modul Transaksi (T13 Reserved, T14 Escrow & COD, T15 Admin).
///
/// State daftar penawaran (T13), detail Escrow/COD (T14), dan Panel Admin (T15)
/// dipisahkan agar pesan umpan balik maupun loading tidak saling menimpa.
class TransactionProvider extends ChangeNotifier {
  TransactionProvider({TransactionRepository? repository})
      : _repository = repository ?? TransactionRepository();

  final TransactionRepository _repository;

  // --- State Form Pengajuan Penawaran (T12) ---
  bool _isCreateLoading = false;
  bool _isSubmitting = false;
  String? _createErrorMessage;
  String? _submitErrorMessage;
  OfferItemSummary? _targetItem;
  List<OfferItemSummary> _myAvailableItems = [];
  bool _isUnder17 = false;
  String _selectedType = OfferType.barter;
  OfferItemSummary? _selectedOfferedItem;
  int _cashTopup = 0;
  String _selectedCreatePaymentMethod = PaymentChannel.qris;
  OfferModel? _lastCreatedOffer;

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

  // --- State Panel Admin Escrow (T15) ---
  bool _isAdminLoading = false;
  bool _isAdminAuthorized = false;
  String? _adminErrorMessage;
  String? _adminProcessingId;
  String? _adminActionMessage;
  String? _adminActionErrorMessage;
  AdminPanelTab _adminTab = AdminPanelTab.disputes;
  List<DisputeModel> _adminDisputes = const [];
  List<AdminKycSubmission> _adminKycQueue = const [];
  List<AdminModerationItem> _adminModerationItems = const [];

  // Getters T12 (Form Pengajuan Penawaran)
  bool get isCreateLoading => _isCreateLoading;
  bool get isSubmitting => _isSubmitting;
  String? get createErrorMessage => _createErrorMessage;
  String? get submitErrorMessage => _submitErrorMessage;
  bool get isUsingFallback => _repository.isUsingFallback;
  OfferItemSummary? get targetItem => _targetItem;
  List<OfferItemSummary> get myAvailableItems =>
      List.unmodifiable(_myAvailableItems);
  bool get isUnder17 => _isUnder17;
  bool get isTargetEmpty =>
      !_isCreateLoading && _createErrorMessage == null && _targetItem == null;
  String get selectedType => _selectedType;
  OfferItemSummary? get selectedOfferedItem => _selectedOfferedItem;
  int get cashTopup => _cashTopup;
  String get selectedCreatePaymentMethod => _selectedCreatePaymentMethod;
  OfferModel? get lastCreatedOffer => _lastCreatedOffer;

  List<String> get supportedModes {
    final target = _targetItem;
    if (target == null) return const [];
    final modes = OfferType.all.where(target.supportsMode).toList();
    return modes.isEmpty ? const [OfferType.barter] : modes;
  }

  String get effectiveLogisticsType {
    final target = _targetItem;
    if (target == null) return LogisticsType.ekspedisi;

    final targetLogistics = BusinessRules.determineLogisticsType(
      weightKg: target.weightKg,
      isBulky: target.isBulky,
    );
    final offered = _selectedOfferedItem;
    final offeredLogistics =
        (_selectedType == OfferType.beli || offered == null)
            ? LogisticsType.ekspedisi
            : BusinessRules.determineLogisticsType(
                weightKg: offered.weightKg,
                isBulky: offered.isBulky,
              );

    return (targetLogistics == LogisticsType.cod ||
            offeredLogistics == LogisticsType.cod)
        ? LogisticsType.cod
        : LogisticsType.ekspedisi;
  }

  double get valueGapPercent {
    final target = _targetItem;
    final offered = _selectedOfferedItem;
    if (target == null || offered == null || _selectedType == OfferType.beli) {
      return 0;
    }
    final combinedOffered =
        offered.estimatedValue +
        (_selectedType == OfferType.tukarTambah ? _cashTopup : 0);
    return BusinessRules.calculateValueGapPercent(
      offeredValue: combinedOffered,
      targetValue: target.estimatedValue,
    );
  }

  bool get hasValueGapWarning {
    final target = _targetItem;
    final offered = _selectedOfferedItem;
    if (target == null || offered == null || _selectedType == OfferType.beli) {
      return false;
    }
    final combinedOffered =
        offered.estimatedValue +
        (_selectedType == OfferType.tukarTambah ? _cashTopup : 0);
    return BusinessRules.hasSignificantValueGap(
      offeredValue: combinedOffered,
      targetValue: target.estimatedValue,
    );
  }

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

  bool get isBlockedByUnder17Limit {
    return !BusinessRules.isAllowedForAge(
      isUnder17User: _isUnder17,
      transactionValue: effectiveTransactionValue,
    );
  }

  String? get under17LimitMessage {
    if (!isBlockedByUnder17Limit) return null;
    final maxLabel = CurrencyFormatter.formatRupiah(
      BusinessRules.maxUnder17TransactionValue,
    );
    return 'Pengguna di bawah 17 tahun dibatasi maksimal nilai transaksi $maxLabel.';
  }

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

  // Getters T15 (Admin Escrow)
  bool get isAdminLoading => _isAdminLoading;
  bool get isAdminAuthorized => _isAdminAuthorized;
  String? get adminErrorMessage => _adminErrorMessage;
  String? get adminProcessingId => _adminProcessingId;
  String? get adminActionMessage => _adminActionMessage;
  String? get adminActionErrorMessage => _adminActionErrorMessage;
  AdminPanelTab get adminTab => _adminTab;
  List<DisputeModel> get adminDisputes => List.unmodifiable(_adminDisputes);
  List<AdminKycSubmission> get adminKycQueue =>
      List.unmodifiable(_adminKycQueue);
  List<AdminModerationItem> get adminModerationItems =>
      List.unmodifiable(_adminModerationItems);

  int get openDisputeCount => _adminDisputes.where((d) => d.isOpen).length;
  int get pendingKycCount => _adminKycQueue.where((k) => k.isPending).length;
  int get hiddenItemsCount =>
      _adminModerationItems.where((i) => i.isHidden).length;

  bool get isAdminTabEmpty => switch (_adminTab) {
        AdminPanelTab.disputes => _adminDisputes.isEmpty,
        AdminPanelTab.kyc => _adminKycQueue.isEmpty,
        AdminPanelTab.moderation => _adminModerationItems.isEmpty,
      };

  bool isProcessingAdminItem(String id) => _adminProcessingId == id;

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
        if (fetched.isDisputed ||
            fetched.isCompleted ||
            fetched.isAutoCancelled) {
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

  // --- Metode Panel Admin Escrow (T15) ---

  void selectAdminTab(AdminPanelTab tab) {
    if (_adminTab == tab) return;
    _adminTab = tab;
    notifyListeners();
  }

  void clearAdminFeedback() {
    if (_adminActionMessage == null && _adminActionErrorMessage == null) {
      return;
    }
    _adminActionMessage = null;
    _adminActionErrorMessage = null;
    notifyListeners();
  }

  /// Memverifikasi peran `admin` lalu memuat antrean sengketa, KYC, dan moderasi (T15).
  Future<void> loadAdminPanel() async {
    _isAdminLoading = true;
    _adminErrorMessage = null;
    notifyListeners();

    try {
      final isAdmin = await _repository.isCurrentUserAdmin();
      _isAdminAuthorized = isAdmin;

      if (!isAdmin) {
        _adminDisputes = const [];
        _adminKycQueue = const [];
        _adminModerationItems = const [];
        return;
      }

      final results = await Future.wait([
        _repository.fetchAdminDisputes(),
        _repository.fetchAdminKycQueue(),
        _repository.fetchAdminModerationItems(),
      ]);

      _adminDisputes = results[0] as List<DisputeModel>;
      _adminKycQueue = results[1] as List<AdminKycSubmission>;
      _adminModerationItems = results[2] as List<AdminModerationItem>;
    } catch (e) {
      _adminErrorMessage = _cleanErrorMessage(e);
    } finally {
      _isAdminLoading = false;
      notifyListeners();
    }
  }

  /// Memutus sengketa Escrow (`resolved_refund` atau `resolved_release`) via RPC `resolve_dispute` (T15).
  Future<bool> resolveAdminDispute({
    required DisputeModel dispute,
    required String resolution,
    String adminNote = '',
  }) async {
    if (_adminProcessingId != null) return false;
    if (!dispute.isOpen) {
      _adminActionErrorMessage = 'Sengketa ini sudah memiliki putusan Admin.';
      notifyListeners();
      return false;
    }

    final trimmedNote = adminNote.trim();
    if (trimmedNote.length < 5) {
      _adminActionErrorMessage =
          'Catatan putusan Admin wajib diisi minimal 5 karakter.';
      notifyListeners();
      return false;
    }

    return _runAdminAction(
      targetId: dispute.id,
      action: () async {
        final result = await _repository.resolveDispute(
          disputeId: dispute.id,
          resolution: resolution,
          adminNote: trimmedNote,
        );
        final refreshed = await Future.wait([
          _repository.fetchAdminDisputes(),
          _repository.fetchAdminModerationItems(),
        ]);
        _adminDisputes = refreshed[0] as List<DisputeModel>;
        _adminModerationItems = refreshed[1] as List<AdminModerationItem>;
        return result.isRefund
            ? 'Sengketa diputus Refund ke pengaju/pembeli. Status transaksi diperbarui & notifikasi terkirim ke kedua pihak.'
            : 'Sengketa diputus Release Escrow. Dana dilepas & notifikasi terkirim ke kedua pihak.';
      },
    );
  }

  /// Menyetujui atau menolak pengajuan KYC pengguna (T15).
  Future<bool> reviewAdminKyc({
    required AdminKycSubmission submission,
    required String nextStatus,
    String note = '',
  }) async {
    if (_adminProcessingId != null) return false;

    final trimmedNote = note.trim();
    if (nextStatus == KycStatus.rejected && trimmedNote.length < 5) {
      _adminActionErrorMessage =
          'Alasan penolakan KYC wajib diisi minimal 5 karakter.';
      notifyListeners();
      return false;
    }

    return _runAdminAction(
      targetId: submission.id,
      action: () async {
        final updated = await _repository.reviewKycSubmission(
          submission: submission,
          nextStatus: nextStatus,
          note: trimmedNote,
        );
        _adminKycQueue = _adminKycQueue
            .map((item) => item.id == updated.id ? updated : item)
            .toList()
          ..sort((a, b) {
            if (a.isPending != b.isPending) return a.isPending ? -1 : 1;
            return 0;
          });
        return nextStatus == KycStatus.verified
            ? 'KYC ${submission.fullName} disetujui dan notifikasi telah dikirim.'
            : 'KYC ${submission.fullName} ditolak dan notifikasi telah dikirim.';
      },
    );
  }

  /// Menonaktifkan (`hidden`) atau memulihkan (`available`) listing barang (T15).
  Future<bool> moderateAdminItem({
    required AdminModerationItem item,
    required String nextStatus,
    String reason = '',
  }) async {
    if (_adminProcessingId != null) return false;

    final trimmedReason = reason.trim();
    if (nextStatus == ModerationItemStatus.hidden && trimmedReason.length < 5) {
      _adminActionErrorMessage =
          'Alasan penonaktifan barang wajib diisi minimal 5 karakter.';
      notifyListeners();
      return false;
    }

    return _runAdminAction(
      targetId: item.id,
      action: () async {
        final updated = await _repository.moderateItemStatus(
          item: item,
          nextStatus: nextStatus,
          reason: trimmedReason,
        );
        _adminModerationItems = _adminModerationItems
            .map((entry) => entry.id == updated.id ? updated : entry)
            .toList();
        return nextStatus == ModerationItemStatus.hidden
            ? 'Listing "${item.title}" dinonaktifkan & pemilik diberi notifikasi.'
            : 'Listing "${item.title}" diaktifkan kembali.';
      },
    );
  }

  Future<bool> _runAdminAction({
    required String targetId,
    required Future<String> Function() action,
  }) async {
    _adminProcessingId = targetId;
    _adminActionMessage = null;
    _adminActionErrorMessage = null;
    notifyListeners();

    try {
      _adminActionMessage = await action();
      return true;
    } catch (e) {
      _adminActionErrorMessage = _cleanErrorMessage(e);
      return false;
    } finally {
      _adminProcessingId = null;
      notifyListeners();
    }
  }

  // =========================================================================
  // Aksi Form Pengajuan Penawaran (T12)
  // =========================================================================

  /// Memuat barang target, daftar barang `available` milik user, dan status `< 17`.
  Future<void> loadCreateOfferData({
    OfferItemSummary? targetItem,
    String? targetItemId,
    bool? overrideUnder17,
  }) async {
    _isCreateLoading = true;
    _createErrorMessage = null;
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
      _createErrorMessage =
          'Gagal memuat data pengajuan penawaran. Periksa koneksi lalu coba lagi.';
    } finally {
      _isCreateLoading = false;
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

  /// Memilih preferensi metode pembayaran digital (QRIS/OVO/Transfer) pada form penawaran.
  void selectCreatePaymentMethod(String method) {
    if (!PaymentChannel.all.contains(method) ||
        _selectedCreatePaymentMethod == method) {
      return;
    }
    _selectedCreatePaymentMethod = method;
    _submitErrorMessage = null;
    notifyListeners();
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
        paymentMethod: effectiveLogisticsType == LogisticsType.ekspedisi
            ? _selectedCreatePaymentMethod
            : null,
      );
      _lastCreatedOffer = created;
      _upsertOfferInList(created);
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

  /// Membersihkan seluruh cache transaksi, Escrow, & data sensitif Admin saat logout.
  void resetSessionState() {
    _isCreateLoading = false;
    _isSubmitting = false;
    _createErrorMessage = null;
    _submitErrorMessage = null;
    _targetItem = null;
    _myAvailableItems = [];
    _isUnder17 = false;
    _selectedType = OfferType.barter;
    _selectedOfferedItem = null;
    _cashTopup = 0;
    _selectedCreatePaymentMethod = PaymentChannel.qris;
    _lastCreatedOffer = null;

    _isLoading = false;
    _errorMessage = null;
    _processingListOfferId = null;
    _listActionMessage = null;
    _listActionErrorMessage = null;
    _lastAcceptResult = null;
    _activeTab = TransactionOfferTab.incoming;
    _statusFilter = TransactionStatusFilter.all;
    _offers = const [];

    _activeOffer = null;
    _activeDispute = null;
    _isDetailLoading = false;
    _isDetailSubmitting = false;
    _detailErrorMessage = null;
    _detailActionMessage = null;
    _detailActionErrorMessage = null;
    _selectedPaymentMethod = PaymentChannel.qris;

    _isAdminLoading = false;
    _isAdminAuthorized = false;
    _adminErrorMessage = null;
    _adminProcessingId = null;
    _adminActionMessage = null;
    _adminActionErrorMessage = null;
    _adminTab = AdminPanelTab.disputes;
    _adminDisputes = const [];
    _adminKycQueue = const [];
    _adminModerationItems = const [];
    notifyListeners();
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
