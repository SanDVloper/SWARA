import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_pressable.dart';

/// Kartu permukaan datar (`elevation: 0`, border 1px `#E5E7EB`, radius `16`).
class SwaraCard extends StatelessWidget {
  const SwaraCard({
    super.key,
    required this.child,
    this.padding = AppSpacing.cardPadding,
    this.backgroundColor = AppColors.surface,
    this.borderColor = AppColors.border,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final container = AnimatedContainer(
      duration: AppSpacing.animNormal,
      curve: AppSpacing.animCurve,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Padding(padding: padding, child: child),
    );

    if (onTap == null) return container;
    return SwaraPressable(
      onTap: onTap,
      borderRadius: AppSpacing.cardRadius,
      child: container,
    );
  }
}
