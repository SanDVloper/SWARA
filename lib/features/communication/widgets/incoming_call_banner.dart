import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';

/// Banner/overlay panggilan suara masuk yang tampil di atas `ChatRoomScreen`
/// ketika lawan bicara mengirim sinyal `call_offer` pada channel `call:<offer_id>`.
class IncomingCallBanner extends StatelessWidget {
  const IncomingCallBanner({
    super.key,
    required this.callerName,
    required this.itemTitle,
    required this.onAccept,
    required this.onReject,
  });

  final String callerName;
  final String itemTitle;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SwaraCard(
      backgroundColor: AppColors.primarySoft,
      borderColor: AppColors.primaryBorder,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: AppSpacing.inputRadius,
                ),
                child: const Icon(
                  Icons.ring_volume_rounded,
                  size: 20,
                  color: AppColors.surface,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      callerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Panggilan suara masuk · $itemTitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: SwaraButton(
                  label: 'Tolak',
                  icon: Icons.call_end_rounded,
                  variant: SwaraButtonVariant.danger,
                  onPressed: onReject,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onAccept,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: AppColors.surface,
                  ),
                  icon: const Icon(Icons.call_rounded, size: 18),
                  label: const Text('Terima'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
