import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';
import 'package:swara/features/communication/models/message_model.dart';
import 'package:swara/features/communication/providers/call_provider.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';
import 'package:swara/features/communication/providers/notification_provider.dart';
import 'package:swara/features/communication/screens/notifications_screen.dart';
import 'package:swara/features/communication/screens/voice_call_screen.dart';
import 'package:swara/features/communication/widgets/cod_status_banner.dart';
import 'package:swara/features/communication/widgets/incoming_call_banner.dart';
import 'package:swara/features/communication/widgets/message_bubble.dart';
import 'package:swara/features/communication/widgets/offer_context_card.dart';

/// Argumen navigasi untuk membuka `ChatRoomScreen` via `AppRoutes.chatRoom`.
class ChatRoomArgs {
  const ChatRoomArgs({required this.offerId, this.thread});

  final String offerId;
  final ChatThreadModel? thread;
}

/// Halaman Room Chat Realtime SWARA (Task T16).
///
/// Menampilkan profil publik lawan bicara (privasi terjaga), kartu konteks
/// penawaran (`OfferContextCard`), daftar pesan real-time via `SwaraStateView`,
/// tombol hook Simulasi Telepon (`T17`) & Notifikasi (`T18`), serta form kirim
/// pesan dengan validasi Bahasa Indonesia.
class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({super.key, this.args});

  final ChatRoomArgs? args;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  CommunicationProvider? _provider;
  CallProvider? _callProvider;
  NotificationProvider? _notificationProvider;
  bool _hasInitializedRoom = false;
  int _lastMessageCount = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _provider ??= context.read<CommunicationProvider>();
    _callProvider ??= context.read<CallProvider>();
    _notificationProvider ??= context.read<NotificationProvider>();

    if (!_hasInitializedRoom) {
      _hasInitializedRoom = true;
      final resolvedArgs = _resolveArgs(context);
      if (resolvedArgs != null && resolvedArgs.offerId.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          await _provider?.openChatRoom(
            resolvedArgs.offerId,
            thread: resolvedArgs.thread,
          );
          if (!mounted) return;
          _notificationProvider?.markRelatedOfferAsRead(resolvedArgs.offerId);

          // Sinkronkan call_log Mode Preview agar langsung muncul di ruang chat.
          _callProvider?.setPreviewCallLogHandler((offerId, content) async {
            final comm = _provider;
            if (comm != null && comm.activeOfferId == offerId) {
              await comm.sendMessage(content, messageType: MessageType.callLog);
            }
          });

          // Mulai mendengarkan sinyal panggilan masuk di channel call:<offer_id>.
          final listenThread = resolvedArgs.thread ?? _provider?.activeThread;
          if (listenThread != null) {
            _callProvider?.listenIncomingCalls(listenThread);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _callProvider?.stopListeningIncomingCalls();
    _provider?.closeChatRoom();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  ChatRoomArgs? _resolveArgs(BuildContext context) {
    if (widget.args != null) return widget.args;
    final routeArgs = ModalRoute.of(context)?.settings.arguments;
    if (routeArgs is ChatRoomArgs) return routeArgs;
    if (routeArgs is String && routeArgs.isNotEmpty) {
      return ChatRoomArgs(offerId: routeArgs);
    }
    return null;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: AppSpacing.animNormal,
        curve: AppSpacing.animCurve,
      );
    });
  }

  Future<void> _handleSend() async {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) return;

    final provider = context.read<CommunicationProvider>();
    final content = _messageController.text;
    final success = await provider.sendMessage(content);

    if (!mounted) return;

    if (success) {
      _messageController.clear();
      final offerId = provider.activeOfferId;
      if (offerId != null) {
        context.read<NotificationProvider>().markRelatedOfferAsRead(offerId);
      }
      _scrollToBottom();
    } else if (provider.sendError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.sendError!)),
      );
      provider.clearSendError();
    }
  }

  void _openVoiceCall(ChatThreadModel? thread) {
    if (thread == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tunggu data percakapan termuat sebelum menelepon.'),
        ),
      );
      return;
    }

    if (AppRoutes.routes.containsKey(AppRoutes.mockCall)) {
      Navigator.pushNamed(
        context,
        AppRoutes.mockCall,
        arguments: VoiceCallArgs(thread: thread, autoStartOutgoing: true),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => VoiceCallScreen(
          args: VoiceCallArgs(thread: thread, autoStartOutgoing: true),
        ),
      ),
    );
  }

  Future<void> _acceptIncomingCallFromBanner(ChatThreadModel thread) async {
    final callProvider = context.read<CallProvider>();
    await callProvider.acceptCall();
    if (!mounted) return;

    final callArgs = VoiceCallArgs(
      thread: thread,
      autoStartOutgoing: false,
      isIncoming: true,
    );

    if (AppRoutes.routes.containsKey(AppRoutes.mockCall)) {
      await Navigator.pushNamed(
        context,
        AppRoutes.mockCall,
        arguments: callArgs,
      );
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => VoiceCallScreen(args: callArgs),
        ),
      );
    }
  }

  Future<void> _rejectIncomingCallFromBanner() async {
    final callProvider = context.read<CallProvider>();
    await callProvider.rejectCall();
    callProvider.resetToIdle();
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

  Future<void> _confirmCodCompleted(ChatThreadModel thread) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
          title: const Text('Konfirmasi COD Selesai?'),
          content: Text(
            'Pastikan serah terima fisik untuk "${thread.targetItemTitle}" '
            'telah diperiksa dan selesai dengan ${thread.partnerName}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: AppColors.surface,
              ),
              child: const Text('Ya, COD Selesai'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<CommunicationProvider>();
    final ok = await provider.confirmCodCompleted(thread.offerId);
    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Transaksi COD berhasil ditandai selesai.'),
        ),
      );
    } else if (provider.sendError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.sendError!)),
      );
      provider.clearSendError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CommunicationProvider>();
    final callProvider = context.watch<CallProvider>();
    final notificationProvider = context.watch<NotificationProvider>();
    final textTheme = Theme.of(context).textTheme;
    final args = _resolveArgs(context);
    final activeThread = provider.activeThread ?? args?.thread;

    final showIncomingBanner =
        activeThread != null &&
        callProvider.hasIncomingCall &&
        callProvider.offerId == activeThread.offerId;

    // Auto-scroll otomatis setiap kali ada pesan baru masuk atau terkirim.
    if (provider.messages.length != _lastMessageCount) {
      _lastMessageCount = provider.messages.length;
      if (_lastMessageCount > 0) {
        _scrollToBottom();
      }
    }

    final activeUserId = provider.activeUserId ?? '';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    activeThread?.partnerName ?? 'Ruang Chat',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium,
                  ),
                ),
                if (activeThread?.isPartnerVerified ?? false) ...[
                  const SizedBox(width: AppSpacing.xs),
                  const Icon(
                    Icons.verified_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ],
              ],
            ),
            if (activeThread != null)
              Text(
                activeThread.partnerCity,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Panggilan Suara',
            onPressed: () => _openVoiceCall(activeThread),
            icon: const Icon(Icons.call_rounded),
          ),
          _RoomNotificationBellButton(
            unreadCount: notificationProvider.unreadCount,
            onPressed: _openNotifications,
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: Column(
        children: [
          // Banner panggilan masuk jika lawan bicara menelepon di channel offer ini
          AnimatedSwitcher(
            duration: AppSpacing.animNormal,
            switchInCurve: AppSpacing.animCurve,
            switchOutCurve: AppSpacing.animCurve,
            child: showIncomingBanner
                ? Padding(
                    key: const ValueKey('incoming-call-banner'),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      0,
                    ),
                    child: IncomingCallBanner(
                      callerName: callProvider.partnerName,
                      itemTitle: activeThread.targetItemTitle,
                      onAccept: () =>
                          _acceptIncomingCallFromBanner(activeThread),
                      onReject: _rejectIncomingCallFromBanner,
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('no-incoming-call')),
          ),

          // Kartu konteks penawaran barter / tukar tambah / preloved di header chat
          if (activeThread != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: OfferContextCard(thread: activeThread),
            ),

          // Indikator status COD (Menunggu COD / COD Selesai dengan ikon centang hijau)
          if (activeThread != null && activeThread.isCod)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: AnimatedSwitcher(
                duration: AppSpacing.animNormal,
                switchInCurve: AppSpacing.animCurve,
                switchOutCurve: AppSpacing.animCurve,
                child: CodStatusBanner(
                  key: ValueKey('cod-banner-${activeThread.offerStatus}'),
                  thread: activeThread,
                  isUpdating: provider.isUpdatingOfferStatus,
                  onConfirmCodCompleted: () =>
                      _confirmCodCompleted(activeThread),
                ),
              ),
            ),

          // Daftar pesan real-time dibungkus SwaraStateView
          Expanded(
            child: SwaraStateView(
              isLoading: provider.isLoadingMessages,
              errorMessage: provider.messagesError,
              onRetry: provider.retryActiveChatRoom,
              isEmpty: provider.isMessagesEmpty,
              emptyIcon: Icons.chat_bubble_outline_rounded,
              emptyTitle: 'Belum ada pesan',
              emptySubtitle:
                  'Mulai diskusi kondisi barang, jadwal ekspedisi Escrow, atau titik temu COD di sini.',
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                itemCount: provider.messages.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  final message = provider.messages[index];
                  return MessageBubble(
                    message: message,
                    isMine: message.isSentBy(activeUserId),
                    partnerName: activeThread?.partnerName ?? 'Lawan Bicara',
                  );
                },
              ),
            ),
          ),

          // Form input kirim pesan dengan validasi Bahasa Indonesia
          _MessageComposerBar(
            formKey: _formKey,
            controller: _messageController,
            validator: provider.validateMessageInput,
            isSending: provider.isSending,
            enabled: activeThread != null && !provider.isLoadingMessages,
            onSend: _handleSend,
          ),
        ],
      ),
    );
  }
}

class _MessageComposerBar extends StatelessWidget {
  const _MessageComposerBar({
    required this.formKey,
    required this.controller,
    required this.validator,
    required this.isSending,
    required this.enabled,
    required this.onSend,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController controller;
  final String? Function(String?) validator;
  final bool isSending;
  final bool enabled;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm + 2,
            AppSpacing.lg,
            AppSpacing.sm + 2,
          ),
          child: Form(
            key: formKey,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: controller,
                    validator: validator,
                    enabled: enabled && !isSending,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onFieldSubmitted: (_) => onSend(),
                    decoration: const InputDecoration(
                      hintText: 'Tulis pesan negosiasi...',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                SizedBox(
                  height: 48,
                  width: 48,
                  child: FilledButton(
                    onPressed: (enabled && !isSending) ? onSend : null,
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppSpacing.inputRadius,
                      ),
                    ),
                    child: isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.surface,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoomNotificationBellButton extends StatelessWidget {
  const _RoomNotificationBellButton({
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
                      key: ValueKey('room-bell-badge-$unreadCount'),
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
                  : const SizedBox.shrink(
                      key: ValueKey('room-bell-badge-empty'),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
