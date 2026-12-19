import 'package:flutter/material.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/offer_model.dart';

/// Kartu ringkasan transaksi dan progress stepper Escrow / COD (T14).
class EscrowStepperCard extends StatelessWidget {
  const EscrowStepperCard({
    super.key,
    required this.offer,
    required this.currentUserId,
  });

  final OfferModel offer;
  final String? currentUserId;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final steps = offer.isCod
        ? const ['Reserved', 'Serah Terima COD', 'Selesai']
        : const ['Reserved', 'Escrow', 'Dikirim', 'Selesai'];

    final activeStep = _currentStepIndex(offer);
    final isInterrupted = offer.isDisputed || offer.isAutoCancelled;
    final counterpartyName = offer.proposerId == currentUserId
        ? (offer.targetOwnerName ?? 'Pemilik Barang')
        : (offer.proposerName ?? 'Pengaju Penawaran');

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              SwaraBadge(
                label: offer.typeLabel,
                tone: offer.type == OfferType.barter
                    ? SwaraBadgeTone.accent
                    : SwaraBadgeTone.primary,
                icon: Icons.swap_horiz_rounded,
              ),
              SwaraBadge(
                label: offer.logisticsLabel,
                tone: offer.isCod
                    ? SwaraBadgeTone.neutral
                    : SwaraBadgeTone.primary,
                icon: offer.isCod
                    ? Icons.handshake_rounded
                    : Icons.verified_user_rounded,
              ),
              SwaraBadge(
                label: offer.statusLabel,
                tone: _statusTone(offer.status),
                icon: _statusIcon(offer.status),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          InkWell(
            onTap:
                offer.targetItemId.isNotEmpty &&
                    AppRoutes.routes.containsKey(AppRoutes.itemDetail)
                ? () {
                    Navigator.of(context).pushNamed(
                      AppRoutes.itemDetail,
                      arguments: offer.targetItem ?? offer.targetItemId,
                    );
                  }
                : null,
            borderRadius: AppSpacing.inputRadius,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    offer.targetItem?.title ?? 'Barang Target',
                    style: textTheme.titleLarge,
                  ),
                ),
                if (offer.targetItemId.isNotEmpty &&
                    AppRoutes.routes.containsKey(AppRoutes.itemDetail))
                  const Icon(
                    Icons.open_in_new_rounded,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
              ],
            ),
          ),
          if (offer.offeredItem != null) ...[
            const SizedBox(height: AppSpacing.xs),
            InkWell(
              onTap: AppRoutes.routes.containsKey(AppRoutes.itemDetail)
                  ? () {
                      Navigator.of(context).pushNamed(
                        AppRoutes.itemDetail,
                        arguments: offer.offeredItem,
                      );
                    }
                  : null,
              borderRadius: AppSpacing.inputRadius,
              child: Text(
                'Ditukar dengan: ${offer.offeredItem!.title}',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Partner transaksi: $counterpartyName',
            style: textTheme.bodySmall,
          ),
          if (offer.cashTopup > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  offer.type == OfferType.beli
                      ? 'Harga Transaksi'
                      : 'Selisih Tukar Tambah',
                  style: textTheme.bodySmall,
                ),
                Text(
                  CurrencyFormatter.formatRupiah(offer.cashTopup),
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: List.generate(steps.length, (index) {
              final isReached = !isInterrupted && index <= activeStep;
              final isCurrent = !isInterrupted && index == activeStep;

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: index == steps.length - 1 ? 0 : AppSpacing.xs,
                  ),
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: AppSpacing.animNormal,
                        curve: AppSpacing.animCurve,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isInterrupted
                              ? AppColors.errorBorder
                              : (isReached
                                  ? AppColors.primary
                                  : AppColors.border),
                          borderRadius: AppSpacing.pillRadius,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs + 2),
                      Text(
                        steps[index],
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: isCurrent
                              ? AppColors.primary
                              : (isReached
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  int _currentStepIndex(OfferModel offer) {
    if (offer.isCod) {
      if (offer.isCompleted) return 2;
      if (offer.isAccepted) return 1;
      return 0;
    }
    if (offer.isCompleted) return 3;
    if (offer.isShipped) return 2;
    if (offer.isInEscrow) return 1;
    return 0;
  }

  SwaraBadgeTone _statusTone(String status) {
    switch (status) {
      case OfferStatus.accepted:
      case OfferStatus.inEscrow:
      case OfferStatus.shipped:
        return SwaraBadgeTone.primary;
      case OfferStatus.completed:
      case OfferStatus.autoCompleted:
        return SwaraBadgeTone.success;
      case OfferStatus.disputed:
      case OfferStatus.autoCancelled:
        return SwaraBadgeTone.error;
      default:
        return SwaraBadgeTone.neutral;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case OfferStatus.accepted:
        return Icons.lock_rounded;
      case OfferStatus.inEscrow:
        return Icons.account_balance_wallet_rounded;
      case OfferStatus.shipped:
        return Icons.local_shipping_rounded;
      case OfferStatus.completed:
      case OfferStatus.autoCompleted:
        return Icons.check_circle_rounded;
      case OfferStatus.disputed:
        return Icons.report_problem_rounded;
      case OfferStatus.autoCancelled:
        return Icons.cancel_rounded;
      default:
        return Icons.info_outline_rounded;
    }
  }
}
