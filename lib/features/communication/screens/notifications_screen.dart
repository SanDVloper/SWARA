import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';
import 'package:swara/features/communication/models/notification_model.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';
import 'package:swara/features/communication/providers/notification_provider.dart';
import 'package:swara/features/communication/screens/chat_room_screen.dart';
import 'package:swara/features/communication/widgets/notification_tile.dart';

/// Halaman Pusat Notifikasi SWARA (Task T18).
///
/// Menampilkan notifikasi dari tabel `public.notifications` (atau Mode Preview
/// saat belum login), filter per kategori `NotificationType`, aksi tandai sudah
/// dibaca (per item & semua sekaligus), simulasi notifikasi lokal pada Mode
/// Preview, serta navigasi aman ke layar terkait.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifProvider = context.read<NotificationProvider>();
      final commProvider = context.read<CommunicationProvider>();

      // Jika Mode Preview sudah aktif dari tab Chat, sinkronkan otomatis.
      if (!notifProvider.isAuthenticated &&
          commProvider.isPreviewMode &&
          !notifProvider.isPreviewMode) {
        notifProvider.enablePreviewMode();
      } else {
        notifProvider.initializeAndLoad(
          showLoading: notifProvider.notifications.isEmpty,
        );
      }
    });
  }

  Future<void> _handleMarkAllAsRead() async {
    final notifProvider = context.read<NotificationProvider>();
    final commProvider = context.read<CommunicationProvider>();

    await notifProvider.markAllAsRead();
    // Sinkronkan juga status unread pada daftar thread chat.
    for (final thread in commProvider.threads) {
      if (thread.hasUnread) {
        await commProvider.markThreadAsRead(thread.offerId);
      }
    }
  }

  Future<void> _handleSimulateNotification() async {
    final notifProvider = context.read<NotificationProvider>();
    final created = await notifProvider.simulatePreviewNotification();
    if (!mounted || created == null) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Notifikasi masuk: ${created.title}')),
    );
  }

  Future<void> _handleNotificationTap(NotificationModel item) async {
    final notifProvider = context.read<NotificationProvider>();
    final commProvider = context.read<CommunicationProvider>();

    await notifProvider.markAsRead(item.id);
    if (!mounted) return;

    // 1. Notifikasi Chat -> langsung buka ChatRoomScreen & tandai thread terbaca.
    if (item.type == NotificationType.chat &&
        item.relatedId != null &&
        item.relatedId!.isNotEmpty) {
      await commProvider.markThreadAsRead(item.relatedId!);
      if (!mounted) return;

      ChatThreadModel? matchedThread;
      for (final thread in commProvider.threads) {
        if (thread.offerId == item.relatedId) {
          matchedThread = thread;
          break;
        }
      }

      await Navigator.pushNamed(
        context,
        AppRoutes.chatRoom,
        arguments: ChatRoomArgs(
          offerId: item.relatedId!,
          thread: matchedThread,
        ),
      );
      return;
    }

    // 2. Notifikasi KYC -> buka AppRoutes.kyc jika sudah terpasang, atau fallback aman.
    if (item.type == NotificationType.kyc) {
      if (AppRoutes.routes.containsKey(AppRoutes.kyc)) {
        await Navigator.pushNamed(context, AppRoutes.kyc);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Halaman Verifikasi KYC akan terhubung setelah modul Auth/KYC digabungkan.',
          ),
        ),
      );
      return;
    }

    // 3. Notifikasi Escrow / Dispute dengan relatedId -> buka langsung EscrowScreen.
    if ((item.type == NotificationType.escrow ||
            item.type == NotificationType.dispute) &&
        item.relatedId != null &&
        item.relatedId!.isNotEmpty &&
        AppRoutes.routes.containsKey(AppRoutes.escrowPayment)) {
      await Navigator.pushNamed(
        context,
        AppRoutes.escrowPayment,
        arguments: item.relatedId,
      );
      return;
    }

    // 4. Notifikasi Offer / Reserved lainnya -> buka daftar transaksi jika tersedia.
    if (AppRoutes.routes.containsKey(AppRoutes.transactions)) {
      await Navigator.pushNamed(
        context,
        AppRoutes.transactions,
        arguments: item.relatedId,
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Halaman detail ${item.typeLabel} akan terhubung setelah modul Transaksi digabungkan.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final commProvider = context.read<CommunicationProvider>();
    final textTheme = Theme.of(context).textTheme;

    final showUnauthenticatedPrompt =
        !provider.isAuthenticated &&
        !provider.isPreviewMode &&
        !provider.isLoading &&
        provider.errorMessage == null;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Row(
          children: [
            Text('Notifikasi', style: textTheme.titleLarge),
            if (provider.isPreviewMode) ...[
              const SizedBox(width: AppSpacing.sm),
              const SwaraBadge(
                label: 'Mode Preview',
                tone: SwaraBadgeTone.accent,
              ),
            ],
          ],
        ),
        actions: [
          if (provider.hasUnread)
            TextButton(
              onPressed: _handleMarkAllAsRead,
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
              child: const Text('Tandai Semua'),
            ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: showUnauthenticatedPrompt
          ? _UnauthenticatedNotificationView(
              onEnablePreview: () async {
                await commProvider.enablePreviewMode();
                await provider.enablePreviewMode();
              },
              onRefresh: () => provider.loadNotifications(),
            )
          : Column(
              children: [
                // Banner Mode Preview + tombol cepat simulasi notifikasi baru
                if (provider.isPreviewMode)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.primarySoft,
                      border: Border(
                        bottom: BorderSide(
                          color: AppColors.primaryBorder,
                          width: 1,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.notifications_active_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Mode Preview aktif. Uji notifikasi masuk secara lokal.',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _handleSimulateNotification,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Simulasi Baru'),
                        ),
                      ],
                    ),
                  ),

                // Filter chip kategori notifikasi
                SizedBox(
                  height: 56,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    itemCount: NotificationType.filterOptions.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final type = NotificationType.filterOptions[index];
                      final isSelected = provider.selectedType == type;
                      return ChoiceChip(
                        label: Text(NotificationType.labelFor(type)),
                        selected: isSelected,
                        onSelected: (_) => provider.setTypeFilter(type),
                      );
                    },
                  ),
                ),

                // Daftar notifikasi dengan SwaraStateView (Loading, Empty, Error, Success)
                Expanded(
                  child: SwaraStateView(
                    isLoading: provider.isLoading,
                    errorMessage: provider.errorMessage,
                    onRetry: () => provider.loadNotifications(),
                    isEmpty: provider.isEmpty,
                    emptyIcon: Icons.notifications_none_rounded,
                    emptyTitle: provider.selectedType == NotificationType.all
                        ? 'Belum ada notifikasi'
                        : 'Belum ada notifikasi ${NotificationType.labelFor(provider.selectedType)}',
                    emptySubtitle:
                        'Pemberitahuan pesan chat baru, status penawaran, barang reserved, dan Escrow akan tampil di sini.',
                    child: RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: provider.refreshNotifications,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          AppSpacing.xl,
                        ),
                        itemCount: provider.filteredNotifications.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (context, index) {
                          final item = provider.filteredNotifications[index];
                          return NotificationTile(
                            notification: item,
                            onTap: () => _handleNotificationTap(item),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _UnauthenticatedNotificationView extends StatelessWidget {
  const _UnauthenticatedNotificationView({
    required this.onEnablePreview,
    required this.onRefresh,
  });

  final VoidCallback onEnablePreview;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: SwaraCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: AppSpacing.cardRadius,
                ),
                child: const Icon(
                  Icons.notifications_rounded,
                  size: 28,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Sesi Login Belum Aktif',
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Masuk ke akun SWARA untuk menerima notifikasi real-time Supabase, '
                'atau aktifkan Mode Preview lokal untuk melihat simulasi Pusat Notifikasi.',
                style: textTheme.bodySmall?.copyWith(fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              SwaraButton(
                label: 'Aktifkan Mode Preview',
                icon: Icons.visibility_rounded,
                onPressed: onEnablePreview,
              ),
              const SizedBox(height: AppSpacing.sm),
              SwaraButton(
                label: 'Periksa Sesi Login',
                icon: Icons.refresh_rounded,
                variant: SwaraButtonVariant.secondary,
                onPressed: onRefresh,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
