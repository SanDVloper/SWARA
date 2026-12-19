import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';
import 'package:swara/features/communication/models/message_model.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';
import 'package:swara/features/communication/providers/notification_provider.dart';
import 'package:swara/features/communication/screens/chat_room_screen.dart';
import 'package:swara/features/communication/screens/notifications_screen.dart';
import 'package:swara/features/communication/widgets/offer_context_card.dart';
import 'package:swara/features/communication/widgets/purchase_history_sheet.dart';

/// Halaman Daftar Chat SWARA (Tab `Chat` di `MainShell` — Task T16).
///
/// Seluruh data dan state dikelola melalui `CommunicationProvider` (tanpa akses
/// langsung ke Repository maupun Supabase).
class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CommunicationProvider>().loadThreads();
      context.read<NotificationProvider>().initializeAndLoad(showLoading: false);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openNotifications() {
    if (AppRoutes.routes.containsKey(AppRoutes.notifications)) {
      Navigator.pushNamed(context, AppRoutes.notifications);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
  }

  void _openChatRoom(ChatThreadModel thread) {
    Navigator.pushNamed(
      context,
      AppRoutes.chatRoom,
      arguments: ChatRoomArgs(offerId: thread.offerId, thread: thread),
    );
  }

  void _openPurchaseHistory() {
    PurchaseHistorySheet.show(context);
  }

  Future<void> _showThreadOptionsSheet(ChatThreadModel thread) async {
    final provider = context.read<CommunicationProvider>();
    final isArchived = provider.isThreadArchived(thread.offerId);
    final textTheme = Theme.of(context).textTheme;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.rCard),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: AppSpacing.pillRadius,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(thread.partnerName, style: textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  thread.targetItemTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    isArchived
                        ? Icons.unarchive_rounded
                        : Icons.archive_rounded,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    isArchived ? 'Buka Arsip' : 'Arsipkan Chat',
                    style: textTheme.bodyLarge,
                  ),
                  subtitle: Text(
                    isArchived
                        ? 'Kembalikan percakapan ini ke daftar utama'
                        : 'Pindahkan percakapan ke tab Arsip tanpa menghapus pesan',
                    style: textTheme.bodySmall,
                  ),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    final archivedNow = await provider.toggleArchiveThread(
                      thread.offerId,
                    );
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          archivedNow
                              ? 'Chat dengan ${thread.partnerName} diarsipkan.'
                              : 'Chat dengan ${thread.partnerName} dikembalikan ke daftar utama.',
                        ),
                      ),
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.error,
                  ),
                  title: Text(
                    'Hapus Chat',
                    style: textTheme.bodyLarge?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                  subtitle: Text(
                    'Sembunyikan percakapan ini dari daftar chat kamu',
                    style: textTheme.bodySmall,
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _confirmDeleteThread(thread);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteThread(ChatThreadModel thread) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
          title: const Text('Hapus Chat?'),
          content: Text(
            'Percakapan dengan ${thread.partnerName} untuk "${thread.targetItemTitle}" '
            'akan dihapus dari daftar chat kamu. Riwayat transaksi tetap aman.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: AppColors.surface,
              ),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    await context.read<CommunicationProvider>().deleteThread(thread.offerId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Chat dengan ${thread.partnerName} telah dihapus.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CommunicationProvider>();
    final notificationProvider = context.watch<NotificationProvider>();
    final textTheme = Theme.of(context).textTheme;
    final showUnauthenticatedPrompt =
        !provider.isAuthenticated &&
        !provider.isPreviewMode &&
        !provider.isLoadingThreads &&
        provider.threadsError == null;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text('Chat', style: textTheme.titleLarge),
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
          IconButton(
            tooltip: 'Riwayat Pembelian',
            onPressed: _openPurchaseHistory,
            icon: const Icon(Icons.shopping_bag_rounded),
          ),
          _NotificationBellButton(
            unreadCount: notificationProvider.unreadCount,
            onPressed: _openNotifications,
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: showUnauthenticatedPrompt
          ? _UnauthenticatedChatView(
              onEnablePreview: () async {
                await provider.enablePreviewMode();
                await notificationProvider.enablePreviewMode();
              },
              onRefresh: () async {
                await provider.loadThreads();
                await notificationProvider.loadNotifications(showLoading: false);
              },
            )
          : Column(
              children: [
                // Banner ringkas penanda Mode Preview lokal (hilang otomatis saat login)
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
                          Icons.visibility_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Mode Preview lokal aktif (sesi login belum tersedia).',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            _searchController.clear();
                            provider.clearSearch();
                            await provider.disablePreviewMode();
                            await notificationProvider.disablePreviewMode();
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Keluar'),
                        ),
                      ],
                    ),
                  ),

                // Kolom pencarian percakapan lokal
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: provider.setSearchQuery,
                    decoration: InputDecoration(
                      hintText: 'Cari nama pengguna atau barang...',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                      suffixIcon: provider.searchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: 'Hapus pencarian',
                              onPressed: () {
                                _searchController.clear();
                                provider.clearSearch();
                              },
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),

                // Filter tab Utama vs Arsip + menu bersih-bersih chat menumpuk
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: Text('Utama (${provider.activeThreadsCount})'),
                        selected: !provider.showArchivedOnly,
                        onSelected: (_) => provider.setShowArchivedOnly(false),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      ChoiceChip(
                        avatar: Icon(
                          Icons.archive_rounded,
                          size: 16,
                          color: provider.showArchivedOnly
                              ? AppColors.surface
                              : AppColors.textSecondary,
                        ),
                        label: Text('Arsip (${provider.archivedThreadsCount})'),
                        selected: provider.showArchivedOnly,
                        onSelected: (_) => provider.setShowArchivedOnly(true),
                      ),
                      const Spacer(),
                      if (provider.finishedVisibleThreadsCount > 0 ||
                          provider.deletedThreadsCount > 0)
                        PopupMenuButton<String>(
                          tooltip: 'Kelola chat menumpuk',
                          icon: const Icon(
                            Icons.cleaning_services_rounded,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                          onSelected: (value) async {
                            if (value == 'clean_finished') {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  backgroundColor: AppColors.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppSpacing.cardRadius,
                                  ),
                                  title: const Text('Bersihkan Chat Selesai?'),
                                  content: Text(
                                    'Sembunyikan ${provider.finishedVisibleThreadsCount} percakapan yang sudah selesai atau dibatalkan dari daftar chat? Data transaksi tetap aman di Riwayat Pembelian.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(dialogContext).pop(false),
                                      child: const Text('Batal'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.of(dialogContext).pop(true),
                                      child: const Text('Bersihkan'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed != true || !mounted) return;
                              final removed =
                                  await provider.deleteFinishedThreads();
                              if (!mounted || removed == 0) return;
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '$removed percakapan selesai/batal berhasil dibersihkan.',
                                  ),
                                ),
                              );
                            } else if (value == 'restore_deleted') {
                              await provider.restoreAllDeletedThreads();
                              if (!mounted) return;
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Semua chat yang dihapus telah dipulihkan.',
                                  ),
                                ),
                              );
                            }
                          },
                          itemBuilder: (_) => [
                            if (provider.finishedVisibleThreadsCount > 0)
                              PopupMenuItem<String>(
                                value: 'clean_finished',
                                child: Text(
                                  'Bersihkan chat selesai/batal (${provider.finishedVisibleThreadsCount})',
                                ),
                              ),
                            if (provider.deletedThreadsCount > 0)
                              PopupMenuItem<String>(
                                value: 'restore_deleted',
                                child: Text(
                                  'Pulihkan chat terhapus (${provider.deletedThreadsCount})',
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),

                // Daftar percakapan dengan SwaraStateView (Loading, Empty, Error, Success)
                Expanded(
                  child: SwaraStateView(
                    isLoading: provider.isLoadingThreads,
                    errorMessage: provider.threadsError,
                    onRetry: () => provider.loadThreads(),
                    isEmpty: provider.isThreadsEmpty,
                    emptyIcon: provider.searchQuery.isNotEmpty
                        ? Icons.search_off_rounded
                        : (provider.showArchivedOnly
                              ? Icons.archive_rounded
                              : Icons.chat_bubble_outline_rounded),
                    emptyTitle: provider.searchQuery.isNotEmpty
                        ? 'Percakapan tidak ditemukan'
                        : (provider.showArchivedOnly
                              ? 'Belum ada chat diarsipkan'
                              : 'Belum ada percakapan'),
                    emptySubtitle: provider.searchQuery.isNotEmpty
                        ? 'Coba kata kunci lain untuk nama pengguna atau nama barang.'
                        : (provider.showArchivedOnly
                              ? 'Tekan lama pada percakapan di daftar Utama untuk mengarsipkannya.'
                              : 'Ajukan penawaran Barter, Tukar Tambah, atau Beli di Beranda untuk mulai bernegosiasi.'),
                    child: RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: () async {
                        await provider.refreshThreads();
                        await notificationProvider.refreshNotifications();
                      },
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          AppSpacing.xl,
                        ),
                        itemCount: provider.filteredThreads.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (context, index) {
                          final thread = provider.filteredThreads[index];
                          return _ChatThreadCard(
                            thread: thread,
                            onTap: () => _openChatRoom(thread),
                            onLongPress: () => _showThreadOptionsSheet(thread),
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

class _UnauthenticatedChatView extends StatelessWidget {
  const _UnauthenticatedChatView({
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
                  Icons.chat_bubble_rounded,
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
                'Masuk ke akun SWARA untuk melihat percakapan real-time Supabase, '
                'atau aktifkan Mode Preview lokal untuk menguji tampilan Daftar Chat dan Room Chat.',
                style: textTheme.bodySmall?.copyWith(fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              SwaraButton(
                label: 'Aktifkan Mode Preview Chat',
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

class _ChatThreadCard extends StatelessWidget {
  const _ChatThreadCard({
    required this.thread,
    required this.onTap,
    required this.onLongPress,
  });

  final ChatThreadModel thread;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  static final DateFormat _timeFormat = DateFormat('HH:mm');
  static final DateFormat _dateFormat = DateFormat('dd MMM');

  String _formatTimestamp(DateTime dt) {
    final now = DateTime.now();
    final isSameDay =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    return isSameDay ? _timeFormat.format(dt) : _dateFormat.format(dt);
  }

  String _initialLetter(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'S';
    return trimmed.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (statusLabel, statusTone) = thread.isCodCompleted
        ? ('COD Selesai', SwaraBadgeTone.success)
        : OfferBadgeHelper.statusMeta(thread.offerStatus);

    final previewText = (thread.lastMessage?.trim().isNotEmpty ?? false)
        ? thread.lastMessage!.trim()
        : 'Belum ada pesan. Ketuk untuk mulai negosiasi.';

    return GestureDetector(
      onLongPress: onLongPress,
      child: SwaraCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar inisial lawan bicara
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: AppSpacing.inputRadius,
              border: Border.all(color: AppColors.primaryBorder, width: 1),
            ),
            child: Text(
              _initialLetter(thread.partnerName),
              style: textTheme.titleMedium?.copyWith(color: AppColors.primary),
            ),
          ),
          const SizedBox(width: AppSpacing.md),

          // Informasi percakapan & konteks penawaran
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Baris 1: Nama lawan bicara + lencana KYC + waktu
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        thread.partnerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
                    ),
                    if (thread.isPartnerVerified) ...[
                      const SizedBox(width: AppSpacing.xs),
                      const Icon(
                        Icons.verified_rounded,
                        size: 15,
                        color: AppColors.primary,
                      ),
                    ],
                    const Spacer(),
                    Text(
                      _formatTimestamp(thread.lastMessageAt),
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(width: 2),
                    InkWell(
                      onTap: onLongPress,
                      borderRadius: AppSpacing.pillRadius,
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(
                          Icons.more_vert_rounded,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),

                // Baris 2: Konteks barang + kota publik lawan bicara
                Text(
                  '${thread.targetItemTitle} · ${thread.partnerCity}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),

                // Baris 3: Cuplikan pesan terakhir
                Row(
                  children: [
                    if (thread.lastMessageType == MessageType.callLog) ...[
                      const Icon(
                        Icons.phone_in_talk_rounded,
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ] else if (thread.lastMessageType ==
                        MessageType.offerCard) ...[
                      const Icon(
                        Icons.swap_horiz_rounded,
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    Expanded(
                      child: Text(
                        previewText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          color: thread.hasUnread
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                          fontWeight: thread.hasUnread
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (thread.hasUnread) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        constraints: const BoxConstraints(
                          minWidth: 20,
                          minHeight: 20,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.error,
                          borderRadius: AppSpacing.pillRadius,
                        ),
                        child: Text(
                          thread.unreadCount > 99
                              ? '99+'
                              : '${thread.unreadCount}',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.surface,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                // Baris 4: Pill mode transaksi & status penawaran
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
      ),
    );
  }
}

class _NotificationBellButton extends StatelessWidget {
  const _NotificationBellButton({
    required this.unreadCount,
    required this.onPressed,
  });

  final int unreadCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final badgeText = unreadCount > 99 ? '99+' : '$unreadCount';

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Notifikasi',
          onPressed: onPressed,
          icon: const Icon(Icons.notifications_rounded),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: AppSpacing.animNormal,
              switchInCurve: AppSpacing.animCurve,
              switchOutCurve: AppSpacing.animCurve,
              child: unreadCount > 0
                  ? Container(
                      key: ValueKey('bell-badge-$unreadCount'),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: AppSpacing.pillRadius,
                        border: Border.all(
                          color: AppColors.surface,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        badgeText,
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.surface,
                          height: 1.0,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey('bell-badge-empty')),
            ),
          ),
        ),
      ],
    );
  }
}
