import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/communication/models/notification_model.dart';

/// Kartu satu item notifikasi pada `NotificationsScreen` (Task T18).
///
/// Mengikuti `docs/DESIGN_SYSTEM.md`: permukaan datar `SwaraCard`, token
/// `AppColors`, tipografi `Theme.of(context).textTheme`, ikon `Icons.*_rounded`,
/// serta indikator visual jelas untuk status belum dibaca.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
  });

  final NotificationModel notification;
  final VoidCallback onTap;

  static final DateFormat _timeFormat = DateFormat('HH:mm');
  static final DateFormat _dateFormat = DateFormat('dd MMM');

  String _formatTimestamp(DateTime dt) {
    final now = DateTime.now();
    final isSameDay =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    return isSameDay ? _timeFormat.format(dt) : _dateFormat.format(dt);
  }

  (IconData icon, Color iconColor, Color iconBg, SwaraBadgeTone badgeTone)
  _typeMeta(String type) {
    switch (type) {
      case NotificationType.chat:
        return (
          Icons.chat_bubble_rounded,
          AppColors.primary,
          AppColors.primarySoft,
          SwaraBadgeTone.primary,
        );
      case NotificationType.offer:
        return (
          Icons.swap_horiz_rounded,
          AppColors.accent,
          AppColors.accentSoft,
          SwaraBadgeTone.accent,
        );
      case NotificationType.reserved:
        return (
          Icons.lock_rounded,
          AppColors.warning,
          AppColors.warningSoft,
          SwaraBadgeTone.warning,
        );
      case NotificationType.escrow:
        return (
          Icons.verified_user_rounded,
          AppColors.primary,
          AppColors.primarySoft,
          SwaraBadgeTone.primary,
        );
      case NotificationType.dispute:
        return (
          Icons.report_problem_rounded,
          AppColors.error,
          AppColors.errorSoft,
          SwaraBadgeTone.error,
        );
      case NotificationType.kyc:
        return (
          Icons.badge_rounded,
          AppColors.success,
          AppColors.successSoft,
          SwaraBadgeTone.success,
        );
      default:
        return (
          Icons.notifications_rounded,
          AppColors.primary,
          AppColors.primarySoft,
          SwaraBadgeTone.neutral,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (icon, iconColor, iconBg, badgeTone) = _typeMeta(notification.type);
    final isUnread = notification.isUnread;

    return SwaraCard(
      onTap: onTap,
      backgroundColor: isUnread ? AppColors.primarySoft : AppColors.surface,
      borderColor: isUnread ? AppColors.primaryBorder : AppColors.border,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ikon kategori notifikasi
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isUnread ? AppColors.surface : iconBg,
              borderRadius: AppSpacing.inputRadius,
              border: Border.all(
                color: isUnread ? AppColors.primaryBorder : AppColors.border,
                width: 1,
              ),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: AppSpacing.md),

          // Konten judul, isi, badge tipe & stempel waktu
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        notification.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatTimestamp(notification.createdAt),
                          style: textTheme.bodySmall,
                        ),
                        if (isUnread) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Container(
                            key: ValueKey('notif-unread-dot-${notification.id}'),
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.error,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  notification.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: isUnread
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    SwaraBadge(
                      label: notification.typeLabel,
                      tone: badgeTone,
                    ),
                    if (isUnread) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'Belum dibaca',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
