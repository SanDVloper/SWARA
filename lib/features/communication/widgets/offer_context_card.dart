import 'package:flutter/material.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';

/// Helper terpusat untuk label dan tone badge mode transaksi & status penawaran
/// agar konsisten antara `ChatListScreen` dan `OfferContextCard`.
class OfferBadgeHelper {
  OfferBadgeHelper._();

  static SwaraBadgeTone modeTone(String offerType) {
    switch (offerType) {
      case 'barter':
        return SwaraBadgeTone.accent;
      case 'tukar_tambah':
        return SwaraBadgeTone.primary;
      default:
        return SwaraBadgeTone.neutral;
    }
  }

  static (String label, SwaraBadgeTone tone) statusMeta(String status) {
    switch (status) {
      case 'pending':
        return ('Menunggu', SwaraBadgeTone.warning);
      case 'accepted':
        return ('Disetujui · Reserved', SwaraBadgeTone.primary);
      case 'in_escrow':
        return ('Escrow Aktif', SwaraBadgeTone.primary);
      case 'shipped':
        return ('Dalam Pengiriman', SwaraBadgeTone.primary);
      case 'completed':
      case 'auto_completed':
        return ('Selesai', SwaraBadgeTone.success);
      case 'disputed':
        return ('Sengketa', SwaraBadgeTone.error);
      case 'cancelled_reserved':
        return ('Batal · Reserved', SwaraBadgeTone.error);
      case 'rejected':
      case 'auto_cancelled':
        return ('Dibatalkan', SwaraBadgeTone.error);
      default:
        return (status, SwaraBadgeTone.neutral);
    }
  }
}

/// Kartu konteks penawaran Barter / Tukar Tambah / Preloved di bagian atas
/// `ChatRoomScreen`.
///
/// Menggunakan `SwaraCard`, `SwaraBadge`, `CurrencyFormatter`, dan aturan
/// ketimpangan nilai >20% dari `BusinessRules`.
class OfferContextCard extends StatefulWidget {
  const OfferContextCard({super.key, required this.thread});

  final ChatThreadModel thread;

  @override
  State<OfferContextCard> createState() => _OfferContextCardState();
}

class _OfferContextCardState extends State<OfferContextCard> {
  bool _isExpanded = true;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final thread = widget.thread;
    final (statusLabel, statusTone) = thread.isCodCompleted
        ? ('COD Selesai', SwaraBadgeTone.success)
        : OfferBadgeHelper.statusMeta(thread.offerStatus);

    final hasGapWarning = _checkValueGap(thread);
    final gapPercent = _resolveGapPercent(thread);

    return SwaraCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header ringkas + tombol lipat/buka agar ruang chat tetap lega
          Row(
            children: [
              GestureDetector(
                onTap:
                    thread.targetItemId.isNotEmpty &&
                        AppRoutes.routes.containsKey(AppRoutes.itemDetail)
                    ? () {
                        Navigator.of(context).pushNamed(
                          AppRoutes.itemDetail,
                          arguments: thread.targetItemId,
                        );
                      }
                    : null,
                child: _ItemThumbnail(photoUrl: thread.targetItemPhotoUrl),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _isExpanded = !_isExpanded),
                  borderRadius: AppSpacing.inputRadius,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              thread.targetItemTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              thread.offerType == 'beli'
                                  ? CurrencyFormatter.formatRupiah(
                                      thread.targetItemValue,
                                    )
                                  : CurrencyFormatter.formatEstimated(
                                      thread.targetItemValue,
                                    ),
                              style: textTheme.titleSmall?.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Icon(
                        _isExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: AppColors.textSecondary,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Detail konteks penawaran (animasi ringan 220ms)
          AnimatedCrossFade(
            duration: AppSpacing.animNormal,
            sizeCurve: AppSpacing.animCurve,
            crossFadeState: _isExpanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                const SizedBox(height: AppSpacing.sm),

                // Badge mode transaksi, logistik, dan status
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs + 2,
                  children: [
                    SwaraBadge(
                      label: BusinessRules.transactionModeLabel(
                        thread.offerType,
                      ),
                      tone: OfferBadgeHelper.modeTone(thread.offerType),
                      icon: Icons.swap_horiz_rounded,
                    ),
                    SwaraBadge(
                      label: thread.isEscrow
                          ? 'Ekspedisi · Escrow'
                          : 'Lokal · COD',
                      tone: thread.isEscrow
                          ? SwaraBadgeTone.primary
                          : SwaraBadgeTone.neutral,
                      icon: thread.isEscrow
                          ? Icons.verified_user_rounded
                          : Icons.handshake_rounded,
                    ),
                    SwaraBadge(
                      label: statusLabel,
                      tone: statusTone,
                      icon: thread.isCodCompleted
                          ? Icons.check_circle_rounded
                          : null,
                    ),
                  ],
                ),

                // Info barang yang ditawarkan (Barter / Tukar Tambah)
                if (thread.offeredItemTitle != null &&
                    thread.offeredItemTitle!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.compare_arrows_rounded,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.xs + 2),
                      Expanded(
                        child: Text(
                          'Ditukar dengan: ${thread.offeredItemTitle}'
                          '${thread.offeredItemValue != null ? ' (${CurrencyFormatter.formatEstimated(thread.offeredItemValue!)})' : ''}',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                // Info tambahan tunai (Tukar Tambah)
                if (thread.offerType == 'tukar_tambah' &&
                    thread.cashTopup > 0) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      const Icon(
                        Icons.payments_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: AppSpacing.xs + 2),
                      Expanded(
                        child: Text(
                          'Tambahan tunai: ${CurrencyFormatter.formatRupiah(thread.cashTopup)}',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                // Peringatan ketimpangan nilai > 20% sesuai BusinessRules
                if (hasGapWarning) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft,
                      borderRadius: AppSpacing.inputRadius,
                      border: Border.all(
                        color: AppColors.warningBorder,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Selisih estimasi nilai sekitar ${gapPercent.toStringAsFixed(0)}% (>20%). '
                            'Pastikan kedua pihak sepakat sebelum lanjut transaksi.',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                // Pintasan cepat ke Detail Barang & Persetujuan/Escrow
                if (_hasQuickActions(thread)) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      if (thread.targetItemId.isNotEmpty &&
                          AppRoutes.routes.containsKey(AppRoutes.itemDetail))
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).pushNamed(
                              AppRoutes.itemDetail,
                              arguments: thread.targetItemId,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                          ),
                          icon: const Icon(
                            Icons.inventory_2_outlined,
                            size: 15,
                          ),
                          label: const Text('Detail Barang'),
                        ),
                      if (thread.offerStatus == 'pending' &&
                          AppRoutes.routes.containsKey(AppRoutes.transactions))
                        FilledButton.tonalIcon(
                          onPressed: () {
                            Navigator.of(
                              context,
                            ).pushNamed(AppRoutes.transactions);
                          },
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                          ),
                          icon: const Icon(Icons.fact_check_rounded, size: 15),
                          label: const Text('Persetujuan Transaksi'),
                        )
                      else if (_canOpenEscrow(thread) &&
                          AppRoutes.routes.containsKey(AppRoutes.escrowPayment))
                        FilledButton.tonalIcon(
                          onPressed: () {
                            Navigator.of(context).pushNamed(
                              AppRoutes.escrowPayment,
                              arguments: thread.offerId,
                            );
                          },
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                          ),
                          icon: Icon(
                            thread.isEscrow
                                ? Icons.qr_code_2_rounded
                                : Icons.handshake_rounded,
                            size: 15,
                          ),
                          label: Text(
                            thread.isEscrow && thread.offerStatus == 'accepted'
                                ? 'Bayar / Escrow'
                                : (thread.isEscrow
                                      ? 'Detail Escrow'
                                      : 'Detail COD'),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
            secondChild: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  bool _hasQuickActions(ChatThreadModel thread) {
    final canDetail =
        thread.targetItemId.isNotEmpty &&
        AppRoutes.routes.containsKey(AppRoutes.itemDetail);
    final canApprove =
        thread.offerStatus == 'pending' &&
        AppRoutes.routes.containsKey(AppRoutes.transactions);
    final canEscrow =
        _canOpenEscrow(thread) &&
        AppRoutes.routes.containsKey(AppRoutes.escrowPayment);
    return canDetail || canApprove || canEscrow;
  }

  bool _canOpenEscrow(ChatThreadModel thread) {
    return thread.offerId.isNotEmpty &&
        const {
          'accepted',
          'in_escrow',
          'shipped',
          'disputed',
          'completed',
          'auto_completed',
        }.contains(thread.offerStatus);
  }

  bool _checkValueGap(ChatThreadModel thread) {
    if (thread.offerType == 'beli') return false;
    if (thread.offeredItemValue != null && thread.offeredItemValue! > 0) {
      final combinedOffered =
          thread.offeredItemValue! +
          (thread.offerType == 'tukar_tambah' ? thread.cashTopup : 0);
      return BusinessRules.hasSignificantValueGap(
        offeredValue: combinedOffered,
        targetValue: thread.targetItemValue,
      );
    }
    return thread.valueGapPercent > BusinessRules.valueGapWarningThreshold;
  }

  double _resolveGapPercent(ChatThreadModel thread) {
    if (thread.offeredItemValue != null && thread.offeredItemValue! > 0) {
      final combinedOffered =
          thread.offeredItemValue! +
          (thread.offerType == 'tukar_tambah' ? thread.cashTopup : 0);
      return BusinessRules.calculateValueGapPercent(
        offeredValue: combinedOffered,
        targetValue: thread.targetItemValue,
      );
    }
    return thread.valueGapPercent;
  }
}

class _ItemThumbnail extends StatelessWidget {
  const _ItemThumbnail({this.photoUrl});

  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppSpacing.inputRadius,
        border: Border.all(color: AppColors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: photoUrl != null && photoUrl!.isNotEmpty
          ? Image.network(
              photoUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(
                Icons.inventory_2_rounded,
                size: 22,
                color: AppColors.textSecondary,
              ),
            )
          : const Icon(
              Icons.inventory_2_rounded,
              size: 22,
              color: AppColors.textSecondary,
            ),
    );
  }
}
