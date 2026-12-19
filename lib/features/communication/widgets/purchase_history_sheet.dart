import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';
import 'package:swara/features/communication/screens/chat_room_screen.dart';
import 'package:swara/features/communication/widgets/offer_context_card.dart';

/// Modal Bottom Sheet **Riwayat Pembelian** yang dibuka dari ikon keranjang di
/// header `ChatListScreen`.
///
/// Membaca daftar transaksi milik user melalui `CommunicationProvider` (tanpa
/// query langsung dari UI) serta menyediakan akses cepat ke `AppRoutes.transactions`.
class PurchaseHistorySheet extends StatelessWidget {
  const PurchaseHistorySheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.rCard),
        ),
      ),
      builder: (_) => const PurchaseHistorySheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CommunicationProvider>();
    final textTheme = Theme.of(context).textTheme;
    final historyItems = provider.purchaseHistoryThreads;
    final hasTransactionsRoute = AppRoutes.routes.containsKey(
      AppRoutes.transactions,
    );

    return SafeArea(
      top: false,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (context, scrollController) {
          return Column(
            children: [
              // Handle pill atas
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: AppSpacing.pillRadius,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Header modal
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: AppSpacing.inputRadius,
                        border: Border.all(
                          color: AppColors.primaryBorder,
                          width: 1,
                        ),
                      ),
                      child: const Icon(
                        Icons.shopping_bag_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Riwayat Pembelian',
                            style: textTheme.titleLarge,
                          ),
                          Text(
                            'Daftar barang & transaksi yang pernah kamu ajukan',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const Divider(),

              // Konten daftar riwayat pembelian
              Expanded(
                child: SwaraStateView(
                  isLoading: provider.isLoadingThreads,
                  errorMessage: provider.threadsError,
                  onRetry: () => provider.loadThreads(),
                  isEmpty: historyItems.isEmpty,
                  emptyIcon: Icons.shopping_bag_rounded,
                  emptyTitle: 'Belum ada riwayat pembelian',
                  emptySubtitle:
                      'Barang yang kamu beli, barter, atau tukar tambah akan tercatat rapi di sini.',
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: historyItems.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) {
                      final item = historyItems[index];
                      return _PurchaseHistoryCard(
                        thread: item,
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.pushNamed(
                            context,
                            AppRoutes.chatRoom,
                            arguments: ChatRoomArgs(
                              offerId: item.offerId,
                              thread: item,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),

              // Tombol sekunder ke daftar lengkap Transaksi/Escrow
              if (hasTransactionsRoute)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(
                      top: BorderSide(color: AppColors.border, width: 1),
                    ),
                  ),
                  child: SwaraButton(
                    label: 'Lihat Semua Transaksi & Escrow',
                    icon: Icons.receipt_long_rounded,
                    variant: SwaraButtonVariant.secondary,
                    onPressed: () {
                      Navigator.of(context).pop();
                      Navigator.pushNamed(context, AppRoutes.transactions);
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PurchaseHistoryCard extends StatelessWidget {
  const _PurchaseHistoryCard({required this.thread, required this.onTap});

  final ChatThreadModel thread;
  final VoidCallback onTap;

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (statusLabel, statusTone) = thread.isCodCompleted
        ? ('COD Selesai', SwaraBadgeTone.success)
        : OfferBadgeHelper.statusMeta(thread.offerStatus);

    final amountText = thread.offerType == 'beli'
        ? CurrencyFormatter.formatRupiah(
            thread.cashTopup > 0 ? thread.cashTopup : thread.targetItemValue,
          )
        : CurrencyFormatter.formatEstimated(thread.targetItemValue);

    return SwaraCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Thumbnail barang — tekan gambar untuk membuka Detail Barang
          GestureDetector(
            onTap:
                thread.targetItemId.isNotEmpty &&
                    AppRoutes.routes.containsKey(AppRoutes.itemDetail)
                ? () {
                    Navigator.of(context).pop();
                    Navigator.pushNamed(
                      context,
                      AppRoutes.itemDetail,
                      arguments: thread.targetItemId,
                    );
                  }
                : null,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: AppSpacing.inputRadius,
                border: Border.all(color: AppColors.border, width: 1),
              ),
              clipBehavior: Clip.antiAlias,
              child:
                  thread.targetItemPhotoUrl != null &&
                      thread.targetItemPhotoUrl!.isNotEmpty
                  ? Image.network(
                      thread.targetItemPhotoUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.inventory_2_rounded,
                        size: 24,
                        color: AppColors.textSecondary,
                      ),
                    )
                  : const Icon(
                      Icons.inventory_2_rounded,
                      size: 24,
                      color: AppColors.textSecondary,
                    ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),

          // Detail barang & status transaksi
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        thread.targetItemTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      _dateFormat.format(thread.lastMessageAt),
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  amountText,
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${thread.partnerName} · ${thread.partnerCity}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs + 2,
                  runSpacing: AppSpacing.xs,
                  children: [
                    SwaraBadge(
                      label: BusinessRules.transactionModeLabel(
                        thread.offerType,
                      ),
                      tone: OfferBadgeHelper.modeTone(thread.offerType),
                    ),
                    SwaraBadge(
                      label: thread.isCod ? 'COD' : 'Escrow',
                      tone: thread.isCod
                          ? SwaraBadgeTone.neutral
                          : SwaraBadgeTone.primary,
                    ),
                    SwaraBadge(
                      label: statusLabel,
                      tone: statusTone,
                      icon: thread.isCodCompleted
                          ? Icons.check_circle_rounded
                          : null,
                    ),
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
