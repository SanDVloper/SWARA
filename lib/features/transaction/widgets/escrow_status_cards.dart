import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/dispute_model.dart';
import 'package:swara/features/transaction/models/offer_model.dart';

/// Kartu informasi tenggat otomatis (2×24 jam auto-cancel / 3×24 jam auto-complete)
/// lengkap dengan tombol simulasi uji tenggat.
class EscrowDeadlineCard extends StatelessWidget {
  const EscrowDeadlineCard({
    super.key,
    required this.offer,
    required this.isProcessing,
    required this.onSimulateExpired,
  });

  final OfferModel offer;
  final bool isProcessing;
  final VoidCallback onSimulateExpired;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canSimulate =
        (offer.isAccepted || offer.isInEscrow || offer.isShipped) &&
        !isProcessing;

    final String deadlineTitle;
    final DateTime? targetTime;
    if (offer.isShipped) {
      deadlineTitle = 'Tenggat Auto-Complete (3×24 Jam)';
      targetTime = offer.autoCompleteAt;
    } else {
      deadlineTitle = 'Tenggat Auto-Cancel (2×24 Jam)';
      targetTime = offer.autoCancelAt;
    }

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.timer_outlined,
                size: 18,
                color: AppColors.warning,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(deadlineTitle, style: textTheme.titleSmall),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            targetTime != null
                ? 'Batas waktu: ${_formatDateTime(targetTime)}'
                : 'Belum ada batas waktu aktif pada tahap ini.',
            style: textTheme.bodySmall,
          ),
          if (canSimulate) ...[
            const SizedBox(height: AppSpacing.md),
            SwaraButton(
              label: 'Simulasi Lewat Tenggat',
              variant: SwaraButtonVariant.secondary,
              icon: Icons.fast_forward_rounded,
              onPressed: onSimulateExpired,
            ),
          ],
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final month = months[local.month - 1];
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day} $month ${local.year}, $hour:$minute';
  }
}

/// Kartu status sengketa yang menampilkan alasan, catatan Admin, dan bukti foto.
class EscrowDisputeCard extends StatelessWidget {
  const EscrowDisputeCard({super.key, this.dispute});

  final DisputeModel? dispute;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SwaraCard(
      backgroundColor: AppColors.errorSoft,
      borderColor: AppColors.errorBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.gavel_rounded,
                color: AppColors.error,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  dispute?.statusLabel ?? 'Sengketa Sedang Ditinjau Admin Escrow',
                  style: textTheme.titleSmall?.copyWith(color: AppColors.error),
                ),
              ),
            ],
          ),
          if (dispute != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Alasan keluhan: ${dispute!.reason}',
              style: textTheme.bodySmall?.copyWith(color: AppColors.textPrimary),
            ),
            if (dispute!.adminNote != null &&
                dispute!.adminNote!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Catatan Admin: ${dispute!.adminNote}',
                style: textTheme.bodySmall,
              ),
            ],
            if (dispute!.hasEvidencePhoto) ...[
              const SizedBox(height: AppSpacing.md),
              Text('Foto Bukti Keluhan', style: textTheme.labelMedium),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: AppSpacing.inputRadius,
                child: Image.network(
                  dispute!.evidencePhotoUrl!,
                  height: 150,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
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
                            'Foto bukti terlampir gagal dimuat dari penyimpanan.',
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Kumpulan tombol aksi transaksi sesuai tahap aktif (kirim, selesai, komplain, batal).
class EscrowActionsSection extends StatelessWidget {
  const EscrowActionsSection({
    super.key,
    required this.offer,
    required this.currentUserId,
    required this.isProcessing,
    required this.onMarkShipped,
    required this.onConfirmCompleted,
    required this.onOpenDispute,
    required this.onCancelTransaction,
  });

  final OfferModel offer;
  final String? currentUserId;
  final bool isProcessing;
  final VoidCallback onMarkShipped;
  final VoidCallback onConfirmCompleted;
  final VoidCallback onOpenDispute;
  final VoidCallback onCancelTransaction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isProposer =
        currentUserId != null && offer.proposerId == currentUserId;
    final isTargetOwner =
        currentUserId != null && offer.targetOwnerId == currentUserId;
    final isBeli = offer.type == OfferType.beli;

    // Pada mode Beli, hanya penjual (targetOwner) yang menandai dikirim,
    // dan hanya pembeli (proposer) yang mengonfirmasi barang diterima.
    final canMarkShipped =
        offer.isEscrow && offer.isInEscrow && (!isBeli || isTargetOwner);
    final waitingSellerShip =
        offer.isEscrow && offer.isInEscrow && isBeli && isProposer;

    final canConfirmCompleted =
        (offer.isCod && offer.isAccepted) ||
        (offer.isEscrow && offer.isShipped && (!isBeli || isProposer));
    final waitingBuyerConfirm =
        offer.isEscrow && offer.isShipped && isBeli && isTargetOwner;

    final canDispute =
        offer.isInEscrow ||
        offer.isShipped ||
        (offer.isCod && offer.isAccepted);
    final canCancel =
        offer.isAccepted || (offer.isEscrow && offer.isInEscrow);

    if (!canMarkShipped &&
        !waitingSellerShip &&
        !canConfirmCompleted &&
        !waitingBuyerConfirm &&
        !canDispute &&
        !canCancel) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (waitingSellerShip) ...[
          SwaraCard(
            backgroundColor: AppColors.primarySoft,
            borderColor: AppColors.primaryBorder,
            child: Text(
              'Dana Escrow sudah aman. Menunggu penjual mengirim barang dan memperbarui status pengiriman.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else if (waitingBuyerConfirm) ...[
          SwaraCard(
            backgroundColor: AppColors.primarySoft,
            borderColor: AppColors.primaryBorder,
            child: Text(
              'Barang sedang dalam pengiriman. Menunggu pembeli mengonfirmasi penerimaan agar dana Escrow dilepaskan.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (canMarkShipped) ...[
          SwaraButton(
            label: 'Tandai Barang Dikirim',
            icon: Icons.local_shipping_rounded,
            isLoading: isProcessing,
            onPressed: isProcessing ? null : onMarkShipped,
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else if (canConfirmCompleted) ...[
          SwaraButton(
            label: offer.isCod
                ? 'Konfirmasi Serah Terima COD Selesai'
                : 'Konfirmasi Barang Diterima & Selesai',
            icon: Icons.check_circle_rounded,
            isLoading: isProcessing,
            onPressed: isProcessing ? null : onConfirmCompleted,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (canDispute) ...[
          SwaraButton(
            label: 'Ajukan Komplain / Sengketa',
            variant: SwaraButtonVariant.danger,
            icon: Icons.report_problem_rounded,
            onPressed: isProcessing ? null : onOpenDispute,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (canCancel)
          SwaraButton(
            label: 'Batalkan Transaksi',
            variant: SwaraButtonVariant.secondary,
            icon: Icons.cancel_outlined,
            onPressed: isProcessing ? null : onCancelTransaction,
          ),
      ],
    );
  }
}
