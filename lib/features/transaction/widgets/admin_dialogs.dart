import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/dispute_model.dart';

/// Hasil dialog putusan sengketa Admin Escrow.
class AdminDisputeDecisionPayload {
  const AdminDisputeDecisionPayload({
    required this.resolution,
    required this.adminNote,
  });

  final String resolution;
  final String adminNote;
}

/// Dialog konfirmasi putusan sengketa Admin Escrow (`resolved_refund` / `resolved_release`).
Future<AdminDisputeDecisionPayload?> showAdminDisputeDecisionDialog(
  BuildContext context, {
  required String initialResolution,
}) async {
  final formKey = GlobalKey<FormState>();
  final noteController = TextEditingController();
  final isRefund = initialResolution == DisputeStatus.resolvedRefund;
  final textTheme = Theme.of(context).textTheme;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
      title: Text(
        isRefund ? 'Putuskan Refund Dana?' : 'Putuskan Cairkan Escrow?',
        style: textTheme.titleLarge,
      ),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isRefund
                  ? 'Transaksi dibatalkan, dana dikembalikan ke pembeli/pengaju, dan status barang kembali tersedia.'
                  : 'Transaksi dinyatakan selesai, dana Escrow dilepaskan ke pihak penerima.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            SwaraTextField(
              label: 'Catatan Putusan Admin',
              controller: noteController,
              hintText: isRefund
                  ? 'Contoh: Bukti foto menunjukkan kondisi tidak sesuai survey'
                  : 'Contoh: Kondisi barang sesuai deskripsi dan survey',
              maxLines: 3,
              prefixIcon: Icons.gavel_rounded,
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) {
                  return 'Catatan putusan wajib diisi.';
                }
                if (text.length < 5) {
                  return 'Tuliskan catatan minimal 5 karakter.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: isRefund
              ? FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: AppColors.surface,
                )
              : null,
          onPressed: () {
            if (formKey.currentState?.validate() ?? false) {
              Navigator.of(dialogContext).pop(true);
            }
          },
          child: Text(isRefund ? 'Ya, Putuskan Refund' : 'Ya, Cairkan Escrow'),
        ),
      ],
    ),
  );

  final note = noteController.text.trim();
  noteController.dispose();

  if (confirmed != true) return null;
  return AdminDisputeDecisionPayload(
    resolution: initialResolution,
    adminNote: note,
  );
}

/// Dialog konfirmasi sederhana untuk persetujuan KYC atau pemulihan listing.
Future<bool> showAdminConfirmDialog(
  BuildContext context, {
  required String title,
  required String description,
  required String confirmLabel,
}) async {
  final textTheme = Theme.of(context).textTheme;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
      title: Text(title, style: textTheme.titleLarge),
      content: Text(description, style: textTheme.bodyMedium),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Dialog input alasan wajib untuk penolakan KYC atau penonaktifan barang.
Future<String?> showAdminReasonDialog(
  BuildContext context, {
  required String title,
  required String fieldLabel,
  required String hintText,
  required String submitLabel,
}) async {
  final formKey = GlobalKey<FormState>();
  final reasonController = TextEditingController();
  final textTheme = Theme.of(context).textTheme;

  final submitted = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
      title: Text(title, style: textTheme.titleLarge),
      content: Form(
        key: formKey,
        child: SwaraTextField(
          label: fieldLabel,
          controller: reasonController,
          hintText: hintText,
          maxLines: 3,
          prefixIcon: Icons.edit_note_rounded,
          validator: (value) {
            final text = value?.trim() ?? '';
            if (text.isEmpty) {
              return '$fieldLabel wajib diisi.';
            }
            if (text.length < 5) {
              return 'Tuliskan alasan minimal 5 karakter.';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: AppColors.surface,
          ),
          onPressed: () {
            if (formKey.currentState?.validate() ?? false) {
              Navigator.of(dialogContext).pop(true);
            }
          },
          child: Text(submitLabel),
        ),
      ],
    ),
  );

  final reason = reasonController.text.trim();
  reasonController.dispose();
  if (submitted != true) return null;
  return reason;
}
