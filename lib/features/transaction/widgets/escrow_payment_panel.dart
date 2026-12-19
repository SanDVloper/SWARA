import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/widgets/swara_qris_card.dart';
import 'package:swara/features/transaction/widgets/transaction_option_tile.dart';

/// Kartu pemilih metode transaksi Ekspedisi + Escrow vs COD (bypass Escrow).
class LogisticsMethodCard extends StatelessWidget {
  const LogisticsMethodCard({
    super.key,
    required this.offer,
    required this.isProcessing,
    required this.onSelectMethod,
  });

  final OfferModel offer;
  final bool isProcessing;
  final ValueChanged<String> onSelectMethod;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canSwitch = offer.canChangeLogisticsMethod && !isProcessing;

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Metode Transaksi', style: textTheme.titleMedium),
              SwaraBadge(
                label: canSwitch ? 'Dapat Dipilih' : 'Terkunci',
                tone: canSwitch
                    ? SwaraBadgeTone.primary
                    : SwaraBadgeTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            offer.mustUseCod
                ? 'Barang > 5 kg atau berukuran besar otomatis memakai COD (melewati Escrow).'
                : (canSwitch
                    ? 'Pilih pengiriman Ekspedisi + Escrow atau serah terima lokal COD sebelum ada setoran.'
                    : 'Metode transaksi terkunci setelah ada setoran atau status berlanjut.'),
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TransactionOptionTile(
                  title: 'Escrow',
                  subtitle: 'Ekspedisi Aman',
                  icon: Icons.verified_user_rounded,
                  isSelected: offer.isEscrow,
                  isEnabled: canSwitch && !offer.mustUseCod,
                  onTap: () => onSelectMethod(LogisticsType.ekspedisi),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TransactionOptionTile(
                  title: 'COD',
                  subtitle: 'Bypass Escrow',
                  icon: Icons.handshake_rounded,
                  isSelected: offer.isCod,
                  isEnabled: canSwitch,
                  onTap: () => onSelectMethod(LogisticsType.cod),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Panel informasi transaksi COD yang melewati sistem penahanan dana Escrow.
class CodBypassPanel extends StatelessWidget {
  const CodBypassPanel({super.key, required this.offer});

  final OfferModel offer;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isCompleted = offer.isCompleted;
    final isCancelled =
        offer.isAutoCancelled || offer.isRejected || offer.isCancelledReserved;
    final isDisputed = offer.isDisputed;

    final Color accentColor;
    final Color bgColor;
    final Color borderColor;
    final IconData icon;
    final String title;
    final String description;

    if (isCompleted) {
      accentColor = AppColors.success;
      bgColor = AppColors.successSoft;
      borderColor = AppColors.successBorder;
      icon = Icons.check_circle_rounded;
      title = 'COD Selesai · Transaksi Terkonfirmasi';
      description =
          'Serah terima barang secara langsung (COD) telah dikonfirmasi selesai. Transaksi ditutup.';
    } else if (isDisputed) {
      accentColor = AppColors.error;
      bgColor = AppColors.errorSoft;
      borderColor = AppColors.errorBorder;
      icon = Icons.report_problem_rounded;
      title = 'COD Dalam Sengketa';
      description =
          'Transaksi COD sedang ditinjau Admin Escrow berdasarkan laporan dan bukti yang diajukan.';
    } else if (isCancelled) {
      accentColor = AppColors.error;
      bgColor = AppColors.errorSoft;
      borderColor = AppColors.errorBorder;
      icon = Icons.cancel_rounded;
      title = 'Transaksi COD Dibatalkan';
      description =
          'Transaksi COD ini telah dibatalkan dan tidak lagi aktif.';
    } else {
      accentColor = AppColors.primary;
      bgColor = AppColors.primarySoft;
      borderColor = AppColors.primaryBorder;
      icon = Icons.handshake_rounded;
      title = 'COD Aktif · Melewati Sistem Escrow';
      description =
          'Tidak ada penahanan dana Escrow pada transaksi COD. Koordinasikan titik temu aman, periksa kondisi fisik barang sesuai Validation Survey, lalu konfirmasi selesai.';
    }

    return SwaraCard(
      backgroundColor: bgColor,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: textTheme.titleMedium?.copyWith(color: accentColor),
                ),
              ),
              if (isCompleted)
                const SwaraBadge(
                  label: 'COD Selesai',
                  tone: SwaraBadgeTone.success,
                  icon: Icons.check_circle_rounded,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            description,
            style: textTheme.bodySmall?.copyWith(color: AppColors.textPrimary),
          ),
          if (offer.cashTopup > 0) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isCompleted
                      ? 'Total dibayar saat COD'
                      : 'Dibayar langsung saat COD',
                  style: textTheme.bodySmall,
                ),
                Text(
                  CurrencyFormatter.formatRupiah(offer.cashTopup),
                  style: textTheme.titleSmall?.copyWith(color: accentColor),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Panel rincian jaminan Escrow dan pilihan pembayaran digital simulasi
/// (QRIS, OVO, Transfer Bank).
class EscrowDepositPanel extends StatelessWidget {
  const EscrowDepositPanel({
    super.key,
    required this.offer,
    required this.currentUserId,
    required this.selectedPaymentMethod,
    required this.isProcessing,
    required this.onSelectPaymentMethod,
    required this.onPayEscrow,
  });

  final OfferModel offer;
  final String? currentUserId;
  final String selectedPaymentMethod;
  final bool isProcessing;
  final ValueChanged<String> onSelectPaymentMethod;
  final VoidCallback onPayEscrow;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final proposerDeposit = offer.effectiveProposerDeposit;
    final targetDeposit = offer.effectiveTargetDeposit;
    final userNeedsToPay =
        offer.isAccepted && !offer.hasUserPaid(currentUserId);

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Rincian Jaminan Escrow', style: textTheme.titleMedium),
              SwaraBadge(
                label: offer.isBothEscrowPaid ? 'Lengkap' : 'Menunggu Setoran',
                tone: offer.isBothEscrowPaid
                    ? SwaraBadgeTone.success
                    : SwaraBadgeTone.warning,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(_escrowExplanation(offer.type), style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          _DepositPartyRow(
            partyLabel: offer.proposerId == currentUserId
                ? 'Setoran Kamu (Pengaju)'
                : 'Setoran Pengaju',
            amount: proposerDeposit,
            isPaid: offer.isProposerPaymentSatisfied,
          ),
          const SizedBox(height: AppSpacing.sm),
          _DepositPartyRow(
            partyLabel: offer.targetOwnerId == currentUserId
                ? 'Setoran Kamu (Pemilik Target)'
                : 'Setoran Pemilik Target',
            amount: targetDeposit,
            isPaid: offer.isTargetPaymentSatisfied,
            noDepositText:
                offer.type == OfferType.beli ? 'Tidak perlu setoran' : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (offer.paymentMethod != null && offer.paymentMethod!.isNotEmpty)
            Text(
              offer.isBothEscrowPaid
                  ? 'Kanal pembayaran dipakai: ${offer.paymentMethodLabel}'
                  : 'Kanal pembayaran dipilih: ${offer.paymentMethodLabel} (QRIS · OVO · Transfer)',
              style: textTheme.bodySmall,
            )
          else
            Text(
              'Kanal pembayaran Escrow didukung: QRIS · OVO · Transfer Bank',
              style: textTheme.bodySmall,
            ),
          if (userNeedsToPay) ...[
            const Divider(height: AppSpacing.xl),
            Text('Simulasi Pembayaran Digital', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TransactionOptionTile(
                    title: 'QRIS',
                    subtitle: 'Instan',
                    icon: Icons.qr_code_2_rounded,
                    isSelected: selectedPaymentMethod == PaymentChannel.qris,
                    isEnabled: !isProcessing,
                    onTap: () => onSelectPaymentMethod(PaymentChannel.qris),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TransactionOptionTile(
                    title: 'OVO',
                    subtitle: 'E-Wallet',
                    icon: Icons.account_balance_wallet_rounded,
                    isSelected: selectedPaymentMethod == PaymentChannel.ovo,
                    isEnabled: !isProcessing,
                    onTap: () => onSelectPaymentMethod(PaymentChannel.ovo),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TransactionOptionTile(
                    title: 'Transfer',
                    subtitle: 'Bank VA',
                    icon: Icons.account_balance_rounded,
                    isSelected:
                        selectedPaymentMethod == PaymentChannel.transfer,
                    isEnabled: !isProcessing,
                    onTap: () => onSelectPaymentMethod(PaymentChannel.transfer),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            PaymentChannelInstructionCard(
              paymentMethod: selectedPaymentMethod,
              offerId: offer.id,
              amount: offer.depositForUser(currentUserId),
            ),
            const SizedBox(height: AppSpacing.md),
            SwaraButton(
              label: selectedPaymentMethod == PaymentChannel.qris
                  ? 'Konfirmasi Sudah Bayar QRIS (Simulasi)'
                  : 'Bayar & Setor ke Escrow (Simulasi)',
              icon: Icons.lock_outline_rounded,
              isLoading: isProcessing,
              onPressed: isProcessing ? null : onPayEscrow,
            ),
          ],
        ],
      ),
    );
  }

  String _escrowExplanation(String type) {
    switch (type) {
      case OfferType.barter:
        return 'Mode Barter menahan jaminan 20% dari kedua pihak sampai kedua barang dikonfirmasi tiba dengan aman.';
      case OfferType.tukarTambah:
        return 'Mode Tukar Tambah menahan jaminan kedua pihak ditambah selisih nilai tunai dari pengaju.';
      default:
        return 'Mode Preloved menahan dana pembelian di Escrow sampai barang diterima sesuai Validation Survey.';
    }
  }
}

class _DepositPartyRow extends StatelessWidget {
  const _DepositPartyRow({
    required this.partyLabel,
    required this.amount,
    required this.isPaid,
    this.noDepositText,
  });

  final String partyLabel;
  final int amount;
  final bool isPaid;
  final String? noDepositText;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppSpacing.inputRadius,
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(partyLabel, style: textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  amount == 0 && noDepositText != null
                      ? noDepositText!
                      : CurrencyFormatter.formatRupiah(amount),
                  style: textTheme.titleSmall,
                ),
              ],
            ),
          ),
          SwaraBadge(
            label: isPaid ? 'Lunas' : 'Belum Bayar',
            tone: isPaid ? SwaraBadgeTone.success : SwaraBadgeTone.warning,
            icon: isPaid ? Icons.check_circle_rounded : Icons.schedule_rounded,
          ),
        ],
      ),
    );
  }
}
