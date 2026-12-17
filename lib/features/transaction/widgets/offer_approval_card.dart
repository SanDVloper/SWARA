import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/offer_model.dart';

/// Kartu penawaran transaksi untuk menampilkan detail barter/tukar tambah/beli,
/// status penguncian `reserved`, serta tombol persetujuan atau penolakan.
class OfferApprovalCard extends StatelessWidget {
  const OfferApprovalCard({
    super.key,
    required this.offer,
    required this.isIncoming,
    required this.isProcessing,
    required this.hasAnyProcessing,
    this.onApprove,
    this.onReject,
  });

  final OfferModel offer;
  final bool isIncoming;
  final bool isProcessing;
  final bool hasAnyProcessing;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final counterpartyName = isIncoming
        ? (offer.proposerName ?? 'Pengaju Penawaran')
        : (offer.targetOwnerName ?? 'Pemilik Barang');
    final counterpartyCity = isIncoming
        ? offer.proposerCity
        : offer.targetOwnerCity;

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris 1: Pill mode transaksi, logistik, dan status penawaran
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              SwaraBadge(
                label: offer.typeLabel,
                tone: _modeBadgeTone(offer.type),
                icon: Icons.swap_horiz_rounded,
              ),
              SwaraBadge(
                label: offer.logisticsLabel,
                tone: offer.logisticsType == 'cod'
                    ? SwaraBadgeTone.neutral
                    : SwaraBadgeTone.primary,
                icon: offer.logisticsType == 'cod'
                    ? Icons.handshake_rounded
                    : Icons.verified_user_rounded,
              ),
              SwaraBadge(
                label: offer.statusLabel,
                tone: _statusBadgeTone(offer.status),
                icon: _statusIcon(offer.status),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Informasi pihak lawan transaksi (nama & kota publik saja)
          Row(
            children: [
              const Icon(
                Icons.person_outline_rounded,
                size: 16,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  counterpartyCity != null && counterpartyCity.isNotEmpty
                      ? '$counterpartyName · $counterpartyCity'
                      : counterpartyName,
                  style: textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Barang target
          _ItemSummaryRow(
            roleLabel: isIncoming ? 'Barang Kamu' : 'Barang Target',
            item: offer.targetItem,
            fallbackId: offer.targetItemId,
          ),

          // Barang yang ditawarkan (jika barter / tukar tambah)
          if (offer.offeredItem != null || offer.offeredItemId != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _ItemSummaryRow(
              roleLabel: isIncoming ? 'Barang Diajukan' : 'Barang Kamu',
              item: offer.offeredItem,
              fallbackId: offer.offeredItemId ?? '-',
            ),
          ],

          // Tambahan dana / harga beli jika > 0
          if (offer.cashTopup > 0) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  offer.type == 'beli' ? 'Nominal Pembelian' : 'Tambahan Tunai',
                  style: textTheme.bodySmall,
                ),
                Text(
                  CurrencyFormatter.formatRupiah(offer.cashTopup),
                  style: textTheme.titleSmall?.copyWith(color: AppColors.primary),
                ),
              ],
            ),
          ],

          // Peringatan ketimpangan nilai > 20%
          if (offer.hasSignificantValueGap) ...[
            const SizedBox(height: AppSpacing.md),
            _NoticeBox(
              icon: Icons.warning_amber_rounded,
              message:
                  'Selisih estimasi nilai ${offer.valueGapPercent.toStringAsFixed(0)}% (>20%). Pastikan sudah sepakat sebelum menyetujui.',
              backgroundColor: AppColors.warningSoft,
              borderColor: AppColors.warningBorder,
              iconColor: AppColors.warning,
            ),
          ],

          // Penjelasan status khusus T13 (Accepted -> Reserved / Cancelled Reserved)
          if (offer.isAccepted) ...[
            const SizedBox(height: AppSpacing.md),
            _NoticeBox(
              icon: Icons.lock_rounded,
              message:
                  'Barang terkunci (reserved). Penawaran ganda lain untuk barang ini otomatis dibatalkan. Lanjutkan proses dalam 48 jam.',
              backgroundColor: AppColors.primarySoft,
              borderColor: AppColors.primaryBorder,
              iconColor: AppColors.primary,
            ),
          ] else if (offer.isCancelledReserved) ...[
            const SizedBox(height: AppSpacing.md),
            const _NoticeBox(
              icon: Icons.block_rounded,
              message:
                  'Dibatalkan otomatis karena salah satu barang pada penawaran ini sudah disetujui dan terkunci (reserved) di transaksi lain.',
              backgroundColor: AppColors.errorSoft,
              borderColor: AppColors.errorBorder,
              iconColor: AppColors.error,
            ),
          ],

          // Tombol aksi persetujuan hanya untuk pemilik barang pada penawaran pending
          if (isIncoming && offer.isPending) ...[
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: SwaraButton(
                    label: 'Tolak',
                    variant: SwaraButtonVariant.secondary,
                    icon: Icons.close_rounded,
                    onPressed: hasAnyProcessing ? null : onReject,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  flex: 2,
                  child: SwaraButton(
                    label: 'Setujui & Kunci',
                    icon: Icons.lock_outline_rounded,
                    isLoading: isProcessing,
                    onPressed: hasAnyProcessing ? null : onApprove,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  SwaraBadgeTone _modeBadgeTone(String mode) {
    switch (mode) {
      case 'barter':
        return SwaraBadgeTone.accent;
      case 'tukar_tambah':
        return SwaraBadgeTone.primary;
      default:
        return SwaraBadgeTone.neutral;
    }
  }

  SwaraBadgeTone _statusBadgeTone(String status) {
    switch (status) {
      case 'pending':
        return SwaraBadgeTone.warning;
      case 'accepted':
      case 'completed':
      case 'auto_completed':
        return SwaraBadgeTone.success;
      case 'in_escrow':
      case 'shipped':
        return SwaraBadgeTone.primary;
      case 'rejected':
      case 'cancelled_reserved':
      case 'disputed':
      case 'auto_cancelled':
        return SwaraBadgeTone.error;
      default:
        return SwaraBadgeTone.neutral;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'pending':
        return Icons.schedule_rounded;
      case 'accepted':
        return Icons.lock_rounded;
      case 'cancelled_reserved':
        return Icons.lock_clock_rounded;
      case 'rejected':
        return Icons.cancel_rounded;
      case 'completed':
      case 'auto_completed':
        return Icons.check_circle_rounded;
      default:
        return Icons.info_outline_rounded;
    }
  }
}

class _ItemSummaryRow extends StatelessWidget {
  const _ItemSummaryRow({
    required this.roleLabel,
    required this.item,
    required this.fallbackId,
  });

  final String roleLabel;
  final OfferItemSummary? item;
  final String fallbackId;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final title = item?.title ?? 'Barang #$fallbackId';
    final isReserved = item?.isReserved ?? false;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppSpacing.inputRadius,
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppSpacing.inputRadius,
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: Icon(
              isReserved ? Icons.lock_rounded : Icons.inventory_2_rounded,
              size: 20,
              color: isReserved ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(roleLabel, style: textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (item != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    CurrencyFormatter.formatEstimated(item!.estimatedValue),
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (item != null)
            SwaraBadge(
              label: item!.isReserved
                  ? 'Reserved'
                  : (item!.isAvailable ? 'Tersedia' : item!.status),
              tone: item!.isReserved
                  ? SwaraBadgeTone.primary
                  : (item!.isAvailable
                      ? SwaraBadgeTone.success
                      : SwaraBadgeTone.neutral),
            ),
        ],
      ),
    );
  }
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({
    required this.icon,
    required this.message,
    required this.backgroundColor,
    required this.borderColor,
    required this.iconColor,
  });

  final IconData icon;
  final String message;
  final Color backgroundColor;
  final Color borderColor;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppSpacing.inputRadius,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodySmall?.copyWith(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
