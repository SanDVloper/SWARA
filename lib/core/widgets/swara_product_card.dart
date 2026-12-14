import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_badge.dart';
import 'package:swara/core/widgets/swara_pressable.dart';

/// Kartu produk standar **Golden Screen** (maksimal 4 informasi per kartu):
/// 1. Foto produk (`Hero` + skor Validation Survey)
/// 2. Judul barang (1 baris)
/// 3. Harga / Estimasi nilai (`Outfit` Bold Deep Teal)
/// 4. 1 pill mode transaksi + lokasi/jarak singkat
class SwaraProductCard extends StatelessWidget {
  const SwaraProductCard({
    super.key,
    required this.itemId,
    required this.title,
    required this.estimatedValue,
    required this.primaryMode,
    required this.locationLabel,
    required this.surveyScore,
    this.imageUrl,
    this.onTap,
  });

  final String itemId;
  final String title;
  final int estimatedValue;
  final String primaryMode;
  final String locationLabel;
  final int surveyScore;
  final String? imageUrl;
  final VoidCallback? onTap;

  SwaraBadgeTone _modeTone() {
    switch (primaryMode) {
      case 'barter':
        return SwaraBadgeTone.accent;
      case 'tukar_tambah':
        return SwaraBadgeTone.primary;
      default:
        return SwaraBadgeTone.neutral;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final priceText = primaryMode == 'beli'
        ? CurrencyFormatter.formatRupiah(estimatedValue)
        : CurrencyFormatter.formatEstimated(estimatedValue);

    return SwaraPressable(
      onTap: onTap,
      borderRadius: AppSpacing.cardRadius,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppSpacing.cardRadius,
          border: Border.all(color: AppColors.border, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Foto Produk + Hero Transition + Badge Validation Survey
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'item-$itemId',
                    child: imageUrl != null && imageUrl!.isNotEmpty
                        ? Image.network(
                            imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const _PhotoFallback(),
                          )
                        : const _PhotoFallback(),
                  ),
                  Positioned(
                    top: AppSpacing.sm,
                    left: AppSpacing.sm,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppSpacing.pillRadius,
                        border: Border.all(color: AppColors.primaryBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.verified_rounded,
                            size: 13,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '$surveyScore%',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2-4. Judul, Harga, Pill Mode + Lokasi
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    priceText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SwaraBadge(
                    label: BusinessRules.transactionModeLabel(primaryMode),
                    tone: _modeTone(),
                  ),
                  const SizedBox(height: AppSpacing.xs + 2),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          locationLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceMuted,
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_rounded,
        size: 32,
        color: AppColors.textSecondary,
      ),
    );
  }
}
