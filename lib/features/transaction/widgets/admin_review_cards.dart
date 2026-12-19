import 'package:flutter/material.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/admin_models.dart';

/// Kartu peninjauan pengajuan verifikasi identitas (KYC) pengguna oleh Admin (T15).
class AdminKycCard extends StatelessWidget {
  const AdminKycCard({
    super.key,
    required this.submission,
    required this.isProcessing,
    required this.hasAnyProcessing,
    required this.onApprove,
    required this.onReject,
  });

  final AdminKycSubmission submission;
  final bool isProcessing;
  final bool hasAnyProcessing;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              SwaraBadge(
                label: submission.statusLabel,
                tone: _statusTone(submission.kycStatus),
                icon: _statusIcon(submission.kycStatus),
              ),
              SwaraBadge(
                label: submission.docTypeLabel,
                tone: submission.isUnder17
                    ? SwaraBadgeTone.warning
                    : SwaraBadgeTone.primary,
                icon: Icons.badge_rounded,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(submission.fullName, style: textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            submission.isUnder17
                ? '${submission.cityLabel} · Batas transaksi ≤ Rp 500.000'
                : '${submission.cityLabel} · Pengguna ≥ 17 tahun',
            style: textTheme.bodySmall,
          ),
          if ((submission.birthDate != null &&
                  submission.birthDate!.isNotEmpty) ||
              (submission.phone != null && submission.phone!.isNotEmpty) ||
              (submission.fullAddress != null &&
                  submission.fullAddress!.isNotEmpty)) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: AppSpacing.inputRadius,
                border: Border.all(color: AppColors.border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (submission.birthDate != null &&
                      submission.birthDate!.isNotEmpty)
                    Text(
                      'Tanggal Lahir: ${submission.birthDate}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  if (submission.phone != null && submission.phone!.isNotEmpty)
                    Text(
                      'No. HP: ${submission.phone}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  if (submission.fullAddress != null &&
                      submission.fullAddress!.isNotEmpty)
                    Text(
                      'Alamat: ${submission.fullAddress}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (submission.hasDocUrl) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Dokumen Identitas KYC', style: textTheme.labelMedium),
                Text(
                  'Ketuk untuk perbesar',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            GestureDetector(
              onTap: () {
                showDialog<void>(
                  context: context,
                  builder: (dialogContext) => Dialog(
                    backgroundColor: Colors.black,
                    insetPadding: const EdgeInsets.all(AppSpacing.md),
                    child: Stack(
                      children: [
                        InteractiveViewer(
                          minScale: 0.8,
                          maxScale: 4.0,
                          child: Center(
                            child: Image.network(
                              submission.kycDocUrl!,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        Positioned(
                          top: AppSpacing.sm,
                          right: AppSpacing.sm,
                          child: IconButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: ClipRRect(
                borderRadius: AppSpacing.inputRadius,
                child: Image.network(
                  submission.kycDocUrl!,
                  height: 156,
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
                          Icons.lock_outline_rounded,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Dokumen terunggah di bucket privat kyc-docs.',
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (submission.isPending) ...[
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: SwaraButton(
                    label: 'Tolak',
                    variant: SwaraButtonVariant.danger,
                    icon: Icons.close_rounded,
                    isLoading: isProcessing,
                    onPressed: hasAnyProcessing ? null : onReject,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  flex: 2,
                  child: SwaraButton(
                    label: 'Setujui KYC',
                    icon: Icons.verified_user_rounded,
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

  SwaraBadgeTone _statusTone(String status) {
    switch (status) {
      case KycStatus.pending:
        return SwaraBadgeTone.warning;
      case KycStatus.verified:
        return SwaraBadgeTone.success;
      case KycStatus.rejected:
        return SwaraBadgeTone.error;
      default:
        return SwaraBadgeTone.neutral;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case KycStatus.pending:
        return Icons.schedule_rounded;
      case KycStatus.verified:
        return Icons.verified_rounded;
      case KycStatus.rejected:
        return Icons.cancel_rounded;
      default:
        return Icons.info_outline_rounded;
    }
  }
}

/// Kartu moderasi listing barang oleh Admin Escrow (T15).
class AdminModerationCard extends StatelessWidget {
  const AdminModerationCard({
    super.key,
    required this.item,
    required this.isProcessing,
    required this.hasAnyProcessing,
    required this.onHide,
    required this.onRestore,
  });

  final AdminModerationItem item;
  final bool isProcessing;
  final bool hasAnyProcessing;
  final VoidCallback onHide;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              SwaraBadge(
                label: item.statusLabel,
                tone: _statusTone(item.status),
                icon: _statusIcon(item.status),
              ),
              SwaraBadge(
                label: item.categoryLabel,
                tone: SwaraBadgeTone.primary,
              ),
              SwaraBadge(
                label: 'Survey ${item.surveyScore}%',
                tone: SwaraBadgeTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          InkWell(
            onTap:
                item.id.isNotEmpty &&
                    AppRoutes.routes.containsKey(AppRoutes.itemDetail)
                ? () {
                    Navigator.of(context).pushNamed(
                      AppRoutes.itemDetail,
                      arguments: item.id,
                    );
                  }
                : null,
            borderRadius: AppSpacing.inputRadius,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ItemThumbnail(photoUrl: item.firstPhotoUrl),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.formatEstimated(item.estimatedValue),
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pemilik: ${item.ownerName ?? item.ownerId} · ${item.cityLabel}',
                        style: textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (item.minusNote.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Catatan minus: ${item.minusNote}',
              style: textTheme.bodySmall?.copyWith(color: AppColors.textPrimary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (item.isAvailable)
            SwaraButton(
              label: 'Nonaktifkan Listing Melanggar',
              variant: SwaraButtonVariant.danger,
              icon: Icons.visibility_off_rounded,
              isLoading: isProcessing,
              onPressed: hasAnyProcessing ? null : onHide,
            )
          else if (item.isHidden)
            SwaraButton(
              label: 'Aktifkan Kembali Listing',
              variant: SwaraButtonVariant.secondary,
              icon: Icons.visibility_rounded,
              isLoading: isProcessing,
              onPressed: hasAnyProcessing ? null : onRestore,
            )
          else
            Text(
              'Listing terkunci oleh transaksi aktif (${item.statusLabel}) dan tidak dapat dimoderasi langsung.',
              style: textTheme.bodySmall,
            ),
        ],
      ),
    );
  }

  SwaraBadgeTone _statusTone(String status) {
    switch (status) {
      case ModerationItemStatus.available:
        return SwaraBadgeTone.success;
      case ModerationItemStatus.reserved:
        return SwaraBadgeTone.primary;
      case ModerationItemStatus.hidden:
        return SwaraBadgeTone.error;
      default:
        return SwaraBadgeTone.neutral;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case ModerationItemStatus.available:
        return Icons.check_circle_rounded;
      case ModerationItemStatus.reserved:
        return Icons.lock_rounded;
      case ModerationItemStatus.hidden:
        return Icons.visibility_off_rounded;
      default:
        return Icons.inventory_2_rounded;
    }
  }
}

class _ItemThumbnail extends StatelessWidget {
  const _ItemThumbnail({this.photoUrl});

  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppSpacing.inputRadius,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: AppSpacing.inputRadius,
          border: Border.all(color: AppColors.border, width: 1),
        ),
        child: photoUrl != null && photoUrl!.isNotEmpty
            ? Image.network(
                photoUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.inventory_2_rounded,
                  color: AppColors.textSecondary,
                ),
              )
            : const Icon(
                Icons.inventory_2_rounded,
                color: AppColors.textSecondary,
              ),
      ),
    );
  }
}
