import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';

/// Banner penanda status transaksi **COD** di dalam `ChatRoomScreen`.
///
/// - Jika COD sudah selesai (`completed` / `auto_completed`): menampilkan banner
///   hijau **"COD Selesai"** dengan ikon centang (`Icons.check_circle_rounded`).
/// - Jika COD masih berlangsung (`pending` / `accepted` / `shipped`): menampilkan
///   indikator **"Menunggu COD"** beserta tombol konfirmasi **"Selesai COD"**
///   ketika transaksi sudah disetujui (`accepted` / `shipped`).
class CodStatusBanner extends StatelessWidget {
  const CodStatusBanner({
    super.key,
    required this.thread,
    required this.isUpdating,
    required this.onConfirmCodCompleted,
  });

  final ChatThreadModel thread;
  final bool isUpdating;
  final VoidCallback onConfirmCodCompleted;

  @override
  Widget build(BuildContext context) {
    if (!thread.isCod) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;

    if (thread.isCodCompleted) {
      return SwaraCard(
        key: const ValueKey('cod-completed-banner'),
        backgroundColor: AppColors.successSoft,
        borderColor: AppColors.successBorder,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              size: 22,
              color: AppColors.success,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'COD Selesai',
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      const SwaraBadge(
                        label: 'Terkonfirmasi',
                        tone: SwaraBadgeTone.success,
                        icon: Icons.check_circle_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Transaksi COD untuk barang ini telah tuntas.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (!thread.isCodOngoing) {
      return const SizedBox.shrink();
    }

    return SwaraCard(
      key: const ValueKey('cod-ongoing-banner'),
      backgroundColor: AppColors.warningSoft,
      borderColor: AppColors.warningBorder,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      child: Row(
        children: [
          const Icon(
            Icons.handshake_rounded,
            size: 20,
            color: AppColors.warning,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Menunggu COD',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  thread.canConfirmCod
                      ? 'Periksa barang saat bertemu, lalu konfirmasi jika sudah selesai.'
                      : 'Metode COD lokal (tanpa Escrow). Menunggu persetujuan penawaran.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (thread.canConfirmCod) ...[
            const SizedBox(width: AppSpacing.sm),
            FilledButton(
              onPressed: isUpdating ? null : onConfirmCodCompleted,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: AppColors.surface,
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs + 2,
                ),
              ),
              child: isUpdating
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.surface,
                      ),
                    )
                  : const Text('Selesai COD'),
            ),
          ],
        ],
      ),
    );
  }
}
