import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/features/communication/models/message_model.dart';

/// Bubble pesan chat SWARA yang mendukung 3 jenis `message_type` resmi:
/// - `'text'` (bubble pengirim Deep Teal vs penerima Surface Muted)
/// - `'offer_card'` (kartu sorotan konteks penawaran di dalam ruang chat)
/// - `'call_log'` (catatan log simulasi panggilan telepon)
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    required this.partnerName,
  });

  final MessageModel message;
  final bool isMine;
  final String partnerName;

  static final DateFormat _timeFormat = DateFormat('HH:mm');

  @override
  Widget build(BuildContext context) {
    if (message.isCallLog) {
      return _CallLogItem(
        content: message.content,
        timeLabel: _timeFormat.format(message.createdAt),
      );
    }

    if (message.isOfferCard) {
      final lower = message.content.toLowerCase();
      final isStatusNotice =
          lower.contains('dikonfirmasi selesai') ||
          lower.contains('transaksi cod');
      final senderLabel = isStatusNotice
          ? 'Status Transaksi'
          : (isMine ? 'Anda mengajukan penawaran' : partnerName);
      return _OfferCardMessage(
        content: message.content,
        senderLabel: senderLabel,
        timeLabel: _timeFormat.format(message.createdAt),
      );
    }

    return _TextMessageBubble(
      content: message.content,
      isMine: isMine,
      timeLabel: _timeFormat.format(message.createdAt),
    );
  }
}

class _TextMessageBubble extends StatelessWidget {
  const _TextMessageBubble({
    required this.content,
    required this.isMine,
    required this.timeLabel,
  });

  final String content;
  final bool isMine;
  final String timeLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.76;

    final bubbleRadius = BorderRadius.only(
      topLeft: const Radius.circular(AppSpacing.rCard),
      topRight: const Radius.circular(AppSpacing.rCard),
      bottomLeft: Radius.circular(isMine ? AppSpacing.rCard : AppSpacing.xs),
      bottomRight: Radius.circular(isMine ? AppSpacing.xs : AppSpacing.rCard),
    );

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md + 2,
                vertical: AppSpacing.sm + 2,
              ),
              decoration: BoxDecoration(
                color: isMine ? AppColors.primary : AppColors.surfaceMuted,
                borderRadius: bubbleRadius,
                border: isMine
                    ? null
                    : Border.all(color: AppColors.border, width: 1),
              ),
              child: Text(
                content,
                style: textTheme.bodyMedium?.copyWith(
                  color: isMine ? AppColors.surface : AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Text(timeLabel, style: textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfferCardMessage extends StatelessWidget {
  const _OfferCardMessage({
    required this.content,
    required this.senderLabel,
    required this.timeLabel,
  });

  final String content;
  final String senderLabel;
  final String timeLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.88,
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: AppSpacing.cardRadius,
            border: Border.all(color: AppColors.primaryBorder, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.swap_horiz_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs + 2),
                  Expanded(
                    child: Text(
                      senderLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(timeLabel, style: textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: AppSpacing.xs + 2),
              Text(
                content,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CallLogItem extends StatelessWidget {
  const _CallLogItem({required this.content, required this.timeLabel});

  final String content;
  final String timeLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs + 2,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppSpacing.pillRadius,
          border: Border.all(color: AppColors.border, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.phone_in_talk_rounded,
              size: 14,
              color: AppColors.primary,
            ),
            const SizedBox(width: AppSpacing.xs + 2),
            Flexible(
              child: Text(
                '$content · $timeLabel',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
