import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/dispute_model.dart';

/// Kartu peninjauan dan putusan sengketa Escrow oleh Admin Escrow (T15).
class AdminDisputeCard extends StatelessWidget {
  const AdminDisputeCard({
    super.key,
    required this.dispute,
    required this.isProcessing,
    required this.hasAnyProcessing,
    required this.onRefund,
    required this.onRelease,
  });

  final DisputeModel dispute;
  final bool isProcessing;
  final bool hasAnyProcessing;
  final VoidCallback onRefund;
  final VoidCallback onRelease;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final offer = dispute.offer;

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              SwaraBadge(
                label: dispute.statusLabel,
                tone: _statusTone(dispute.status),
                icon: _statusIcon(dispute.status),
              ),
              if (offer != null) ...[
                SwaraBadge(
                  label: offer.typeLabel,
                  tone: SwaraBadgeTone.primary,
                ),
                SwaraBadge(
                  label: offer.logisticsLabel,
                  tone: offer.isCod
                      ? SwaraBadgeTone.neutral
                      : SwaraBadgeTone.accent,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            offer?.targetItem?.title ?? 'Transaksi #${dispute.offerId}',
            style: textTheme.titleMedium,
          ),
          if (offer?.offeredItem != null) ...[
            const SizedBox(height: 2),
            Text(
              'Barang ditukar: ${offer!.offeredItem!.title}',
              style: textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Pelapor: ${dispute.reporterName ?? dispute.reporterId}',
            style: textTheme.bodySmall,
          ),
          if (offer != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Peserta: ${offer.proposerName ?? 'Pengaju'} ↔ ${offer.targetOwnerName ?? 'Pemilik'}',
              style: textTheme.bodySmall,
            ),
            if (offer.effectiveProposerDeposit > 0 ||
                offer.effectiveTargetDeposit > 0) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: AppSpacing.inputRadius,
                  border: Border.all(color: AppColors.primaryBorder, width: 1),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Dana Ditahan Escrow',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      CurrencyFormatter.formatRupiah(
                        offer.effectiveProposerDeposit +
                            offer.effectiveTargetDeposit,
                      ),
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: AppSpacing.inputRadius,
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Alasan Keluhan', style: textTheme.labelMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(dispute.reason, style: textTheme.bodyMedium),
              ],
            ),
          ),
          if (dispute.hasEvidencePhoto) ...[
            const SizedBox(height: AppSpacing.md),
            Text('Foto Bukti Keluhan', style: textTheme.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: AppSpacing.inputRadius,
              child: Image.network(
                dispute.evidencePhotoUrl!,
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: AppSpacing.inputRadius,
                    border: Border.all(color: AppColors.border, width: 1),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.broken_image_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Foto bukti tidak dapat dimuat.',
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (dispute.adminNote != null && dispute.adminNote!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Catatan Putusan Admin: ${dispute.adminNote}',
              style: textTheme.bodySmall?.copyWith(color: AppColors.textPrimary),
            ),
          ],
          if (dispute.isOpen) ...[
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: SwaraButton(
                    label: 'Refund',
                    variant: SwaraButtonVariant.danger,
                    icon: Icons.undo_rounded,
                    isLoading: isProcessing,
                    onPressed: hasAnyProcessing ? null : onRefund,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: SwaraButton(
                    label: 'Cairkan Escrow',
                    icon: Icons.verified_rounded,
                    isLoading: isProcessing,
                    onPressed: hasAnyProcessing ? null : onRelease,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  SwaraBadgeTone _statusTone(String status) {
    switch (status) {
      case DisputeStatus.open:
        return SwaraBadgeTone.error;
      case DisputeStatus.resolvedRefund:
        return SwaraBadgeTone.warning;
      case DisputeStatus.resolvedRelease:
        return SwaraBadgeTone.success;
      default:
        return SwaraBadgeTone.neutral;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case DisputeStatus.open:
        return Icons.gavel_rounded;
      case DisputeStatus.resolvedRefund:
        return Icons.undo_rounded;
      case DisputeStatus.resolvedRelease:
        return Icons.check_circle_rounded;
      default:
        return Icons.info_outline_rounded;
    }
  }
}
