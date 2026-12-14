import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';

enum SwaraBadgeTone { primary, accent, neutral, success, warning, error }

/// Pill kecil untuk mode transaksi (`Barter`, `Tukar Tambah`, `Preloved`) dan status.
class SwaraBadge extends StatelessWidget {
  const SwaraBadge({
    super.key,
    required this.label,
    this.tone = SwaraBadgeTone.neutral,
    this.icon,
  });

  final String label;
  final SwaraBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (tone) {
      SwaraBadgeTone.primary => (
          AppColors.primarySoft,
          AppColors.primary,
          AppColors.primaryBorder,
        ),
      SwaraBadgeTone.accent => (
          AppColors.accentSoft,
          AppColors.accent,
          AppColors.accentBorder,
        ),
      SwaraBadgeTone.neutral => (
          AppColors.surfaceMuted,
          AppColors.textPrimary,
          AppColors.border,
        ),
      SwaraBadgeTone.success => (
          AppColors.successSoft,
          AppColors.success,
          AppColors.successBorder,
        ),
      SwaraBadgeTone.warning => (
          AppColors.warningSoft,
          AppColors.warning,
          AppColors.warningBorder,
        ),
      SwaraBadgeTone.error => (
          AppColors.errorSoft,
          AppColors.error,
          AppColors.errorBorder,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}
