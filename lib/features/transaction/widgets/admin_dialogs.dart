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
}) {
  return showDialog<AdminDisputeDecisionPayload>(
    context: context,
    builder: (_) => _AdminDisputeDecisionDialog(
      initialResolution: initialResolution,
    ),
  );
}

class _AdminDisputeDecisionDialog extends StatefulWidget {
  const _AdminDisputeDecisionDialog({required this.initialResolution});

  final String initialResolution;

  @override
  State<_AdminDisputeDecisionDialog> createState() =>
      _AdminDisputeDecisionDialogState();
}

class _AdminDisputeDecisionDialogState
    extends State<_AdminDisputeDecisionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isRefund = widget.initialResolution == DisputeStatus.resolvedRefund;
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
      title: Text(
        isRefund ? 'Putuskan Refund Dana?' : 'Putuskan Cairkan Escrow?',
        style: textTheme.titleLarge,
      ),
      content: Form(
        key: _formKey,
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
              controller: _noteController,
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
          onPressed: () => Navigator.of(context).pop(),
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
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(
                AdminDisputeDecisionPayload(
                  resolution: widget.initialResolution,
                  adminNote: _noteController.text.trim(),
                ),
              );
            }
          },
          child: Text(isRefund ? 'Ya, Putuskan Refund' : 'Ya, Cairkan Escrow'),
        ),
      ],
    );
  }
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
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _AdminReasonDialog(
      title: title,
      fieldLabel: fieldLabel,
      hintText: hintText,
      submitLabel: submitLabel,
    ),
  );
}

class _AdminReasonDialog extends StatefulWidget {
  const _AdminReasonDialog({
    required this.title,
    required this.fieldLabel,
    required this.hintText,
    required this.submitLabel,
  });

  final String title;
  final String fieldLabel;
  final String hintText;
  final String submitLabel;

  @override
  State<_AdminReasonDialog> createState() => _AdminReasonDialogState();
}

class _AdminReasonDialogState extends State<_AdminReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
      title: Text(widget.title, style: textTheme.titleLarge),
      content: Form(
        key: _formKey,
        child: SwaraTextField(
          label: widget.fieldLabel,
          controller: _reasonController,
          hintText: widget.hintText,
          maxLines: 3,
          prefixIcon: Icons.edit_note_rounded,
          validator: (value) {
            final text = value?.trim() ?? '';
            if (text.isEmpty) {
              return '${widget.fieldLabel} wajib diisi.';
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: AppColors.surface,
          ),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(_reasonController.text.trim());
            }
          },
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}
