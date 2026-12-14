import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_button.dart';

/// Pembungkus wajib untuk 4 kondisi UI (Loading, Empty, Error, Content)
/// dengan transisi `AnimatedSwitcher` 220ms sesuai `docs/DESIGN_SYSTEM.md`.
class SwaraStateView extends StatelessWidget {
  const SwaraStateView({
    super.key,
    required this.isLoading,
    required this.isEmpty,
    required this.child,
    this.errorMessage,
    this.onRetry,
    this.emptyIcon = Icons.inventory_2_rounded,
    this.emptyTitle = 'Belum ada data',
    this.emptySubtitle = 'Data yang kamu cari akan tampil di sini.',
    this.loadingBuilder,
  });

  final bool isLoading;
  final bool isEmpty;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final WidgetBuilder? loadingBuilder;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    final Key stateKey;

    if (isLoading) {
      stateKey = const ValueKey('loading');
      body = loadingBuilder != null
          ? loadingBuilder!(context)
          : const _DefaultSkeletonList();
    } else if (errorMessage != null && errorMessage!.isNotEmpty) {
      stateKey = const ValueKey('error');
      body = _MessageState(
        icon: Icons.wifi_off_rounded,
        iconColor: AppColors.error,
        iconBg: AppColors.errorSoft,
        title: 'Terjadi Kendala Koneksi',
        subtitle: errorMessage!,
        action: onRetry != null
            ? SwaraButton(
                label: 'Coba Lagi',
                icon: Icons.refresh_rounded,
                isFullWidth: false,
                onPressed: onRetry,
              )
            : null,
      );
    } else if (isEmpty) {
      stateKey = const ValueKey('empty');
      body = _MessageState(
        icon: emptyIcon,
        iconColor: AppColors.primary,
        iconBg: AppColors.primarySoft,
        title: emptyTitle,
        subtitle: emptySubtitle,
      );
    } else {
      stateKey = const ValueKey('content');
      body = child;
    }

    return AnimatedSwitcher(
      duration: AppSpacing.animNormal,
      switchInCurve: AppSpacing.animCurve,
      switchOutCurve: AppSpacing.animCurve,
      child: KeyedSubtree(key: stateKey, child: body),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: AppSpacing.cardRadius,
              ),
              child: Icon(icon, size: 28, color: iconColor),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xs + 2),
            Text(
              subtitle,
              style: textTheme.bodySmall?.copyWith(fontSize: 13),
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[
              const SizedBox(height: AppSpacing.lg),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class _DefaultSkeletonList extends StatelessWidget {
  const _DefaultSkeletonList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: AppSpacing.pagePadding,
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (_, _) => Container(
        height: 92,
        decoration: BoxDecoration(
          color: AppColors.skeleton,
          borderRadius: AppSpacing.cardRadius,
        ),
      ),
    );
  }
}
