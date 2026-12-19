import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/offer_model.dart';

/// Kartu instruksi pembayaran digital dinamis sesuai kanal terpilih
/// (`QRIS`, `OVO`, atau `Transfer Bank`) pada `EscrowDepositPanel`.
class PaymentChannelInstructionCard extends StatelessWidget {
  const PaymentChannelInstructionCard({
    super.key,
    required this.paymentMethod,
    required this.offerId,
    required this.amount,
  });

  final String paymentMethod;
  final String offerId;
  final int amount;

  @override
  Widget build(BuildContext context) {
    switch (paymentMethod) {
      case PaymentChannel.ovo:
        return _CopyableChannelCard(
          badgeLabel: 'OVO · E-Wallet',
          title: 'SWARA Escrow (Simulasi)',
          accountLabel: 'Nomor OVO Tujuan',
          accountNumber: '0811-3800-9900',
          amount: amount,
          helperText:
              'Lakukan transfer OVO sesuai nominal di atas, lalu tekan tombol konfirmasi bayar simulasi.',
          icon: Icons.account_balance_wallet_rounded,
        );
      case PaymentChannel.transfer:
        final suffix = _numericSuffix(offerId);
        return _CopyableChannelCard(
          badgeLabel: 'Transfer Bank · VA',
          title: 'Virtual Account SWARA Escrow',
          accountLabel: 'Nomor Virtual Account',
          accountNumber: '8808-0024-$suffix',
          amount: amount,
          helperText:
              'Salin nomor Virtual Account di atas (simulasi), lalu tekan tombol konfirmasi bayar.',
          icon: Icons.account_balance_rounded,
        );
      default:
        return SwaraQrisCard(offerId: offerId, amount: amount);
    }
  }

  String _numericSuffix(String seed) {
    var hash = 17;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return (100000 + (hash % 900000)).toString();
  }
}

/// Widget visual kode **QRIS** (Quick Response Code Indonesian Standard)
/// deterministik berbasis `CustomPaint` untuk simulasi pembayaran Escrow SWARA.
class SwaraQrisCard extends StatelessWidget {
  const SwaraQrisCard({
    super.key,
    required this.offerId,
    required this.amount,
    this.compact = false,
  });

  final String offerId;
  final int amount;
  final bool compact;

  String get _referenceCode {
    final cleaned = offerId.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
    final shortId = cleaned.isEmpty
        ? 'DEMO01'
        : (cleaned.length > 8 ? cleaned.substring(0, 8) : cleaned);
    return 'SWARA-$shortId';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final qrSize = compact ? 148.0 : 176.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? AppSpacing.md : AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.primaryBorder, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: AppSpacing.pillRadius,
                    ),
                    child: Text(
                      'QRIS',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.surface,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'SWARA Escrow',
                    style: textTheme.titleSmall,
                  ),
                ],
              ),
              const SwaraBadge(
                label: 'Simulasi',
                tone: SwaraBadgeTone.primary,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppSpacing.inputRadius,
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: Semantics(
              label: 'Kode QRIS SWARA Escrow $_referenceCode',
              child: CustomPaint(
                key: const ValueKey('swara-qris-visual'),
                size: Size.square(qrSize),
                painter: _DeterministicQrPainter(
                  seed: 'SWARA-QRIS|$offerId|$amount',
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            CurrencyFormatter.formatRupiah(amount),
            style: textTheme.titleLarge?.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: 2),
          Text(
            'Ref: $_referenceCode',
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Pindai kode QRIS di atas dengan e-wallet atau mobile banking (Simulasi Escrow SWARA).',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _CopyableChannelCard extends StatelessWidget {
  const _CopyableChannelCard({
    required this.badgeLabel,
    required this.title,
    required this.accountLabel,
    required this.accountNumber,
    required this.amount,
    required this.helperText,
    required this.icon,
  });

  final String badgeLabel;
  final String title;
  final String accountLabel;
  final String accountNumber;
  final int amount;
  final String helperText;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(title, style: textTheme.titleSmall)),
              SwaraBadge(label: badgeLabel, tone: SwaraBadgeTone.primary),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(accountLabel, style: textTheme.bodySmall),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  accountNumber,
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.primary,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: accountNumber));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$accountLabel disalin.')),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text('Salin'),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Nominal Setoran', style: textTheme.bodySmall),
              Text(
                CurrencyFormatter.formatRupiah(amount),
                style: textTheme.titleSmall?.copyWith(color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(helperText, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Painter matriks QR 21×21 (Version 1 style) dengan pola finder standar di
/// 3 sudut, timing pattern, dan modul data deterministik dari [seed].
class _DeterministicQrPainter extends CustomPainter {
  const _DeterministicQrPainter({required this.seed});

  final String seed;
  static const int _gridSize = 21;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _gridSize;
    final darkPaint = Paint()..color = const Color(0xFF111827);
    final accentPaint = Paint()..color = AppColors.primary;

    final matrix = _buildMatrix();
    for (var row = 0; row < _gridSize; row++) {
      for (var col = 0; col < _gridSize; col++) {
        if (!matrix[row][col]) continue;
        final isCenterBadge =
            row >= 9 && row <= 11 && col >= 9 && col <= 11;
        canvas.drawRect(
          Rect.fromLTWH(col * cell, row * cell, cell + 0.35, cell + 0.35),
          isCenterBadge ? accentPaint : darkPaint,
        );
      }
    }
  }

  List<List<bool>> _buildMatrix() {
    final grid = List.generate(
      _gridSize,
      (_) => List<bool>.filled(_gridSize, false),
    );
    final reserved = List.generate(
      _gridSize,
      (_) => List<bool>.filled(_gridSize, false),
    );

    void drawFinder(int top, int left) {
      for (var r = -1; r <= 7; r++) {
        for (var c = -1; c <= 7; c++) {
          final rr = top + r;
          final cc = left + c;
          if (rr < 0 || rr >= _gridSize || cc < 0 || cc >= _gridSize) continue;
          reserved[rr][cc] = true;
          final inBorder = r == 0 || r == 6 || c == 0 || c == 6;
          final inCenter = r >= 2 && r <= 4 && c >= 2 && c <= 4;
          final inQuiet = r == -1 || r == 7 || c == -1 || c == 7;
          grid[rr][cc] = !inQuiet && (inBorder || inCenter);
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, _gridSize - 7);
    drawFinder(_gridSize - 7, 0);

    // Timing patterns
    for (var i = 8; i < _gridSize - 8; i++) {
      reserved[6][i] = true;
      reserved[i][6] = true;
      grid[6][i] = i.isEven;
      grid[i][6] = i.isEven;
    }

    // Center accent mark (3x3 ring)
    for (var r = 9; r <= 11; r++) {
      for (var c = 9; c <= 11; c++) {
        reserved[r][c] = true;
        grid[r][c] = !(r == 10 && c == 10);
      }
    }

    // Deterministic LCG fill for remaining data modules
    var state = 2166136261;
    for (final unit in seed.codeUnits) {
      state ^= unit;
      state = (state * 16777619) & 0x7fffffff;
    }

    for (var r = 0; r < _gridSize; r++) {
      for (var c = 0; c < _gridSize; c++) {
        if (reserved[r][c]) continue;
        state = (state * 1103515245 + 12345) & 0x7fffffff;
        grid[r][c] = ((state >> 16) & 1) == 1;
      }
    }

    return grid;
  }

  @override
  bool shouldRepaint(covariant _DeterministicQrPainter oldDelegate) {
    return oldDelegate.seed != seed;
  }
}
