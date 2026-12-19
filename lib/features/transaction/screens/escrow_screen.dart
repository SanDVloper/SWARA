import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/communication/screens/chat_room_screen.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/providers/transaction_provider.dart';
import 'package:swara/features/transaction/widgets/escrow_dialogs.dart';
import 'package:swara/features/transaction/widgets/escrow_payment_panel.dart';
import 'package:swara/features/transaction/widgets/escrow_status_cards.dart';
import 'package:swara/features/transaction/widgets/escrow_stepper_card.dart';
import 'package:swara/features/transaction/widgets/transaction_feedback_banner.dart';

/// Halaman pelacak Escrow, simulasi pembayaran digital (QRIS/OVO/Transfer),
/// alur COD (*bypass* Escrow), tenggat otomatis, dan pengajuan sengketa (T14).
class EscrowScreen extends StatelessWidget {
  const EscrowScreen({
    super.key,
    this.offerId,
    this.provider,
  });

  final String? offerId;
  final TransactionProvider? provider;

  @override
  Widget build(BuildContext context) {
    if (provider != null) {
      return ChangeNotifierProvider<TransactionProvider>.value(
        value: provider!,
        child: _EscrowView(offerId: offerId),
      );
    }

    TransactionProvider? existingProvider;
    try {
      existingProvider = Provider.of<TransactionProvider>(context, listen: false);
    } on ProviderNotFoundException {
      existingProvider = null;
    }

    if (existingProvider != null) {
      return _EscrowView(offerId: offerId);
    }

    return ChangeNotifierProvider<TransactionProvider>(
      create: (_) => TransactionProvider(),
      child: _EscrowView(offerId: offerId),
    );
  }
}

class _EscrowView extends StatefulWidget {
  const _EscrowView({this.offerId});

  final String? offerId;

  @override
  State<_EscrowView> createState() => _EscrowViewState();
}

class _EscrowViewState extends State<_EscrowView> {
  String get _normalizedOfferId => (widget.offerId ?? '').trim();
  bool get _hasOfferId => _normalizedOfferId.isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TransactionProvider>().loadOfferDetail(_normalizedOfferId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TransactionProvider>();
    final offer = provider.activeOffer;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Escrow & COD'),
        actions: [
          if (_hasOfferId &&
              offer != null &&
              AppRoutes.routes.containsKey(AppRoutes.chatRoom))
            IconButton(
              tooltip: 'Buka Chat Transaksi',
              icon: const Icon(Icons.chat_bubble_outline_rounded),
              onPressed: () {
                Navigator.of(context).pushNamed(
                  AppRoutes.chatRoom,
                  arguments: ChatRoomArgs(offerId: offer.id),
                );
              },
            ),
          if (_hasOfferId)
            IconButton(
              tooltip: 'Muat ulang transaksi',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: provider.isDetailLoading
                  ? null
                  : () => provider.loadOfferDetail(_normalizedOfferId),
            ),
        ],
      ),
      body: Column(
        children: [
          if (provider.detailActionMessage != null)
            TransactionFeedbackBanner(
              message: provider.detailActionMessage!,
              isError: false,
              onDismiss: provider.clearDetailFeedback,
            )
          else if (provider.detailActionErrorMessage != null)
            TransactionFeedbackBanner(
              message: provider.detailActionErrorMessage!,
              isError: true,
              onDismiss: provider.clearDetailFeedback,
            ),
          Expanded(
            child: SwaraStateView(
              isLoading: _hasOfferId && provider.isDetailLoading,
              errorMessage: _hasOfferId ? provider.detailErrorMessage : null,
              isEmpty: !_hasOfferId || offer == null,
              onRetry: _hasOfferId
                  ? () => provider.loadOfferDetail(_normalizedOfferId)
                  : null,
              emptyIcon: Icons.receipt_long_rounded,
              emptyTitle: _hasOfferId
                  ? 'Transaksi tidak ditemukan'
                  : 'Belum ada transaksi dipilih',
              emptySubtitle: _hasOfferId
                  ? 'Data transaksi tidak tersedia atau kamu bukan peserta transaksi ini.'
                  : 'Pilih transaksi berstatus Reserved/Disetujui dari daftar transaksi untuk memproses Escrow atau COD.',
              child: offer == null
                  ? const SizedBox.shrink()
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: () => provider.loadOfferDetail(offer.id),
                      child: ListView(
                        padding: AppSpacing.pagePadding,
                        children: [
                          EscrowStepperCard(
                            offer: offer,
                            currentUserId: provider.currentUserId,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          LogisticsMethodCard(
                            offer: offer,
                            isProcessing: provider.isDetailSubmitting,
                            onSelectMethod: (method) =>
                                provider.changeLogisticsMethod(
                                  offer: offer,
                                  logisticsType: method,
                                ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          if (offer.isCod)
                            CodBypassPanel(offer: offer)
                          else
                            EscrowDepositPanel(
                              offer: offer,
                              currentUserId: provider.currentUserId,
                              selectedPaymentMethod:
                                  provider.selectedPaymentMethod,
                              isProcessing: provider.isDetailSubmitting,
                              onSelectPaymentMethod:
                                  provider.selectPaymentMethod,
                              onPayEscrow: () => _handlePayEscrow(offer),
                            ),
                          if (_shouldShowDeadlineCard(offer)) ...[
                            const SizedBox(height: AppSpacing.md),
                            EscrowDeadlineCard(
                              offer: offer,
                              isProcessing: provider.isDetailSubmitting,
                              onSimulateExpired: () =>
                                  _handleSimulateExpired(offer),
                            ),
                          ],
                          if (offer.isDisputed ||
                              provider.activeDispute != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            EscrowDisputeCard(dispute: provider.activeDispute),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          EscrowActionsSection(
                            offer: offer,
                            currentUserId: provider.currentUserId,
                            isProcessing: provider.isDetailSubmitting,
                            onMarkShipped: () => provider.markShipped(offer),
                            onConfirmCompleted: () =>
                                _handleConfirmCompleted(offer),
                            onOpenDispute: () => _handleSubmitDispute(offer),
                            onCancelTransaction: () =>
                                _handleCancelTransaction(offer),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  bool _shouldShowDeadlineCard(OfferModel offer) {
    return offer.isAccepted || offer.isInEscrow || offer.isShipped;
  }

  Future<void> _handlePayEscrow(OfferModel offer) async {
    final provider = context.read<TransactionProvider>();
    final confirmed = await showEscrowPaymentConfirmDialog(
      context,
      paymentMethod: provider.selectedPaymentMethod,
      amount: offer.depositForUser(provider.currentUserId),
      offerId: offer.id,
    );
    if (!confirmed || !mounted) return;
    await provider.payEscrowDeposit(offer);
  }

  Future<void> _handleConfirmCompleted(OfferModel offer) async {
    final provider = context.read<TransactionProvider>();
    final confirmed = await showCompletionConfirmDialog(
      context,
      isCod: offer.isCod,
    );
    if (!confirmed || !mounted) return;
    await provider.confirmCompleted(offer);
  }

  Future<void> _handleSimulateExpired(OfferModel offer) async {
    final provider = context.read<TransactionProvider>();
    final confirmed = await showSimulateDeadlineDialog(
      context,
      isShipped: offer.isShipped,
    );
    if (!confirmed || !mounted) return;
    await provider.simulateDeadlineExpired(offer);
  }

  Future<void> _handleSubmitDispute(OfferModel offer) async {
    final provider = context.read<TransactionProvider>();
    final payload = await showDisputeFormDialog(context);
    if (payload == null || !mounted) return;
    await provider.submitDispute(
      offer: offer,
      reason: payload.reason,
      evidenceBytes: payload.evidenceBytes,
      evidenceFileName: payload.evidenceFileName,
    );
  }

  Future<void> _handleCancelTransaction(OfferModel offer) async {
    final provider = context.read<TransactionProvider>();
    final reason = await showCancelTransactionDialog(context);
    if (reason == null || !mounted) return;
    await provider.cancelTransaction(offer: offer, reason: reason);
  }
}
