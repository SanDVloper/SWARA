import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/widgets/swara_qris_card.dart';

/// Data hasil pengisian dialog komplain/sengketa.
class DisputeFormPayload {
  const DisputeFormPayload({
    required this.reason,
    this.evidenceBytes,
    this.evidenceFileName,
  });

  final String reason;
  final Uint8List? evidenceBytes;
  final String? evidenceFileName;
}

/// Dialog konfirmasi pembayaran simulasi ke Escrow.
Future<bool> showEscrowPaymentConfirmDialog(
  BuildContext context, {
  required String paymentMethod,
  required int amount,
  String? offerId,
}) async {
  final textTheme = Theme.of(context).textTheme;
  final methodLabel = PaymentChannel.label(paymentMethod);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
      title: Text('Konfirmasi Pembayaran Simulasi', style: textTheme.titleLarge),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Metode pembayaran: $methodLabel', style: textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Nominal jaminan/pembayaran: ${CurrencyFormatter.formatRupiah(amount)}',
              style: textTheme.titleMedium?.copyWith(color: AppColors.primary),
            ),
            if (paymentMethod == PaymentChannel.qris) ...[
              const SizedBox(height: AppSpacing.md),
              SwaraQrisCard(
                offerId: offerId ?? 'swara-escrow',
                amount: amount,
                compact: true,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Dana ditahan di Escrow SWARA hingga transaksi selesai atau diputus Admin Escrow.',
              style: textTheme.bodySmall,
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
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Bayar Sekarang'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Dialog konfirmasi penyelesaian transaksi Escrow atau COD.
Future<bool> showCompletionConfirmDialog(
  BuildContext context, {
  required bool isCod,
}) async {
  final textTheme = Theme.of(context).textTheme;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
      title: Text(
        isCod ? 'Selesaikan Serah Terima COD?' : 'Konfirmasi Barang Sesuai?',
        style: textTheme.titleLarge,
      ),
      content: Text(
        isCod
            ? 'Pastikan kondisi fisik barang sudah diperiksa sesuai Validation Survey sebelum menyelesaikan transaksi COD.'
            : 'Setelah dikonfirmasi selesai, dana Escrow akan dilepaskan dan transaksi ditutup.',
        style: textTheme.bodyMedium,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Belum'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Ya, Selesaikan'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Dialog konfirmasi simulasi lewat tenggat 2×24 jam / 3×24 jam.
Future<bool> showSimulateDeadlineDialog(
  BuildContext context, {
  required bool isShipped,
}) async {
  final textTheme = Theme.of(context).textTheme;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
      title: Text('Simulasi Lewat Tenggat?', style: textTheme.titleLarge),
      content: Text(
        isShipped
            ? 'Simulasi ini memajukan tenggat 3×24 jam agar sistem menjalankan auto-complete dan mengubah status transaksi menjadi Selesai Otomatis.'
            : 'Simulasi ini memajukan tenggat 2×24 jam agar sistem menjalankan auto-cancel dan mengembalikan barang ke status tersedia.',
        style: textTheme.bodyMedium,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Jalankan Simulasi'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Dialog formulir ajukan komplain/sengketa dengan dukungan kamera/galeri.
Future<DisputeFormPayload?> showDisputeFormDialog(BuildContext context) async {
  final formKey = GlobalKey<FormState>();
  final reasonController = TextEditingController();
  final picker = ImagePicker();
  Uint8List? pickedBytes;
  String? pickedFileName;
  String? pickerError;

  final submitted = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) {
        final textTheme = Theme.of(context).textTheme;

        Future<void> pickEvidence(ImageSource source) async {
          try {
            final file = await picker.pickImage(
              source: source,
              imageQuality: 80,
              maxWidth: 1280,
            );
            if (file == null) return;
            final bytes = await file.readAsBytes();
            setDialogState(() {
              pickedBytes = bytes;
              pickedFileName = file.name;
              pickerError = null;
            });
          } catch (_) {
            setDialogState(() {
              pickerError =
                  'Tidak dapat mengakses kamera/galeri. Coba pilih sumber lain.';
            });
          }
        }

        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
          title: Text('Ajukan Komplain / Sengketa', style: textTheme.titleLarge),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Jelaskan ketidaksesuaian barang dengan Validation Survey agar Admin Escrow menahan pencairan dana.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SwaraTextField(
                    label: 'Alasan Komplain',
                    controller: reasonController,
                    hintText: 'Contoh: Kondisi layar retak tidak sesuai survey',
                    maxLines: 3,
                    prefixIcon: Icons.report_problem_rounded,
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.isEmpty) {
                        return 'Alasan komplain wajib diisi.';
                      }
                      if (text.length < 10) {
                        return 'Jelaskan keluhan minimal 10 karakter.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Foto Bukti (Opsional)', style: textTheme.labelMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Expanded(
                        child: SwaraButton(
                          label: 'Kamera',
                          variant: SwaraButtonVariant.secondary,
                          icon: Icons.photo_camera_rounded,
                          onPressed: () => pickEvidence(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: SwaraButton(
                          label: 'Galeri',
                          variant: SwaraButtonVariant.secondary,
                          icon: Icons.photo_library_rounded,
                          onPressed: () => pickEvidence(ImageSource.gallery),
                        ),
                      ),
                    ],
                  ),
                  if (pickerError != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      pickerError!,
                      style: textTheme.bodySmall?.copyWith(color: AppColors.error),
                    ),
                  ],
                  if (pickedBytes != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    ClipRRect(
                      borderRadius: AppSpacing.inputRadius,
                      child: Image.memory(
                        pickedBytes!,
                        height: 110,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Lampiran: ${pickedFileName ?? 'foto_bukti.jpg'}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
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
              child: const Text('Kirim Komplain'),
            ),
          ],
        );
      },
    ),
  );

  final reason = reasonController.text.trim();
  reasonController.dispose();

  if (submitted != true) return null;
  return DisputeFormPayload(
    reason: reason,
    evidenceBytes: pickedBytes,
    evidenceFileName: pickedFileName,
  );
}

/// Dialog formulir pembatalan transaksi aktif dengan validasi alasan wajib.
Future<String?> showCancelTransactionDialog(BuildContext context) async {
  final formKey = GlobalKey<FormState>();
  final reasonController = TextEditingController();
  final textTheme = Theme.of(context).textTheme;

  final submitted = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
      title: Text('Batalkan Transaksi?', style: textTheme.titleLarge),
      content: Form(
        key: formKey,
        child: SwaraTextField(
          label: 'Alasan Pembatalan',
          controller: reasonController,
          hintText: 'Contoh: Jadwal COD tidak cocok',
          maxLines: 2,
          prefixIcon: Icons.cancel_outlined,
          validator: (value) {
            final text = value?.trim() ?? '';
            if (text.isEmpty) {
              return 'Alasan pembatalan wajib diisi.';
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
          child: const Text('Kembali'),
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
          child: const Text('Batalkan Transaksi'),
        ),
      ],
    ),
  );

  final reason = reasonController.text.trim();
  reasonController.dispose();
  if (submitted != true) return null;
  return reason;
}
