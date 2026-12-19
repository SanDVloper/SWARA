import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/communication/models/call_signal_model.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';
import 'package:swara/features/communication/models/message_model.dart';
import 'package:swara/features/communication/providers/call_provider.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';
import 'package:swara/features/communication/widgets/offer_context_card.dart';

/// Argumen navigasi untuk membuka `VoiceCallScreen` melalui `AppRoutes.mockCall`.
class VoiceCallArgs {
  const VoiceCallArgs({
    required this.thread,
    this.autoStartOutgoing = true,
    this.isIncoming = false,
  });

  final ChatThreadModel thread;
  final bool autoStartOutgoing;
  final bool isIncoming;
}

/// Layar penuh Real-Time Voice Call berbasis WebRTC + Supabase Realtime
/// Signaling (Task T17), dirancang sesuai `docs/DESIGN_SYSTEM.md`.
///
/// Menangani seluruh status `CallStatus`, kontrol Mute & Speakerphone,
/// tombol Terima/Tolak pada panggilan masuk, fallback izin mikrofon ditolak
/// (dengan tombol Buka Pengaturan), serta Mode Preview lokal saat belum login.
class VoiceCallScreen extends StatefulWidget {
  const VoiceCallScreen({super.key, this.args});

  final VoiceCallArgs? args;

  @override
  State<VoiceCallScreen> createState() => _VoiceCallScreenState();
}

class _VoiceCallScreenState extends State<VoiceCallScreen> {
  CallProvider? _callProvider;
  CommunicationProvider? _communicationProvider;
  bool _hasStartedSession = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _callProvider ??= context.read<CallProvider>();
    _communicationProvider ??= context.read<CommunicationProvider>();

    if (!_hasStartedSession) {
      _hasStartedSession = true;
      final resolved = _resolveArgs(context);

      // Pastikan pesan call_log pada Mode Preview langsung tampil di ChatRoomScreen.
      _callProvider?.setPreviewCallLogHandler((offerId, content) async {
        final comm = _communicationProvider;
        if (comm == null) return;
        if (comm.activeOfferId == offerId) {
          await comm.sendMessage(content, messageType: MessageType.callLog);
        }
      });

      if (resolved != null &&
          resolved.autoStartOutgoing &&
          !resolved.isIncoming &&
          !(_callProvider?.isCallActive ?? false)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _callProvider?.startOutgoingCall(resolved.thread);
        });
      }
    }
  }

  @override
  void dispose() {
    final provider = _callProvider;
    if (provider != null &&
        !provider.isCallActive &&
        provider.status != CallStatus.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        provider.resetToIdle();
      });
    }
    super.dispose();
  }

  VoiceCallArgs? _resolveArgs(BuildContext context) {
    if (widget.args != null) return widget.args;
    final routeArgs = ModalRoute.of(context)?.settings.arguments;
    if (routeArgs is VoiceCallArgs) return routeArgs;
    if (routeArgs is ChatThreadModel) {
      return VoiceCallArgs(thread: routeArgs);
    }
    return null;
  }

  Future<void> _handleExit() async {
    final provider = context.read<CallProvider>();
    if (provider.status == CallStatus.incomingRinging) {
      await provider.rejectCall();
    } else if (provider.isCallActive) {
      await provider.endCall();
    }
    provider.resetToIdle();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleEndAndClose() async {
    final provider = context.read<CallProvider>();
    await provider.endCall();
  }

  Future<void> _handleRejectAndClose() async {
    final provider = context.read<CallProvider>();
    await provider.rejectCall();
    provider.resetToIdle();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  String _initialLetter(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'S';
    return trimmed.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final callProvider = context.watch<CallProvider>();
    final textTheme = Theme.of(context).textTheme;
    final args = _resolveArgs(context);
    final thread = callProvider.activeThread ?? args?.thread;

    final partnerName = thread?.partnerName ?? callProvider.partnerName;
    final partnerCity = thread?.partnerCity ?? callProvider.partnerCity;
    final isVerified = thread?.isPartnerVerified ?? false;
    final status = callProvider.status;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleExit();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Kembali',
            onPressed: _handleExit,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text('Panggilan Suara', style: textTheme.titleMedium),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.lg),
              child: Center(
                child: SwaraBadge(
                  label: callProvider.isPreviewCall
                      ? 'Mode Preview'
                      : 'WebRTC Audio',
                  icon: callProvider.isPreviewCall
                      ? Icons.visibility_rounded
                      : Icons.graphic_eq_rounded,
                  tone: callProvider.isPreviewCall
                      ? SwaraBadgeTone.accent
                      : SwaraBadgeTone.primary,
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            // Banner informasi Mode Preview (hanya tampil saat belum login)
            if (callProvider.isPreviewCall)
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
                      Icons.info_outline_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Mode Preview aktif karena belum login. Audio WebRTC real-time aktif penuh saat akun login.',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Konten utama layar panggilan
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    const SizedBox(height: AppSpacing.md),

                    // Avatar inisial dengan ring status animasi ringan (220ms)
                    _CallerAvatar(
                      initial: _initialLetter(partnerName),
                      status: status,
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Nama lawan bicara + lencana verifikasi KYC
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            partnerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: textTheme.headlineSmall,
                          ),
                        ),
                        if (isVerified) ...[
                          const SizedBox(width: AppSpacing.xs + 2),
                          const Icon(
                            Icons.verified_rounded,
                            size: 20,
                            color: AppColors.primary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),

                    // Kota publik lawan bicara (privasi aman, tanpa no. HP/alamat lengkap)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          size: 14,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(partnerCity, style: textTheme.bodySmall),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Status panggilan & timer durasi MM:SS
                    _CallStatusSection(
                      status: status,
                      formattedDuration: callProvider.formattedDuration,
                      lastCallLogText: callProvider.lastCallLogText,
                    ),
                    const SizedBox(height: AppSpacing.xl),

                    // Kartu ringkas konteks barang & penawaran
                    if (thread != null) _CallOfferSummaryCard(thread: thread),

                    // Panel fallback error (pisahkan error izin mikrofon vs error koneksi WebRTC)
                    if (status == CallStatus.error) ...[
                      const SizedBox(height: AppSpacing.lg),
                      _CallErrorFallbackCard(
                        message:
                            callProvider.errorMessage ??
                            'Terjadi kendala saat menghubungkan panggilan suara.',
                        isMicPermissionError:
                            callProvider.isMicPermissionDenied,
                        isPermanentlyDenied:
                            callProvider.isMicPermissionPermanentlyDenied,
                        onOpenSettings: () =>
                            callProvider.openDeviceAppSettings(),
                        onRetry: callProvider.incomingOffer != null
                            ? () => callProvider.acceptCall()
                            : (thread != null
                                  ? () => callProvider.startOutgoingCall(thread)
                                  : null),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Bar kontrol bawah (Mute, Speaker, Tutup / Terima-Tolak / Kembali)
            _CallControlsBar(
              status: status,
              isMuted: callProvider.isMuted,
              isSpeakerOn: callProvider.isSpeakerOn,
              onToggleMute: () => callProvider.toggleMute(),
              onToggleSpeaker: () => callProvider.toggleSpeaker(),
              onEndCall: _handleEndAndClose,
              onAcceptIncoming: () => callProvider.acceptCall(),
              onRejectIncoming: _handleRejectAndClose,
              onCloseScreen: _handleExit,
            ),
          ],
        ),
      ),
    );
  }
}

class _CallerAvatar extends StatelessWidget {
  const _CallerAvatar({required this.initial, required this.status});

  final String initial;
  final CallStatus status;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final (bgColor, borderColor, textColor) = switch (status) {
      CallStatus.connected => (
        AppColors.successSoft,
        AppColors.successBorder,
        AppColors.success,
      ),
      CallStatus.error => (
        AppColors.errorSoft,
        AppColors.errorBorder,
        AppColors.error,
      ),
      CallStatus.incomingRinging => (
        AppColors.accentSoft,
        AppColors.accentBorder,
        AppColors.accent,
      ),
      _ => (AppColors.primarySoft, AppColors.primaryBorder, AppColors.primary),
    };

    return AnimatedContainer(
      duration: AppSpacing.animNormal,
      curve: AppSpacing.animCurve,
      width: 96,
      height: 96,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 2),
      ),
      child: Text(
        initial,
        style: textTheme.headlineLarge?.copyWith(color: textColor),
      ),
    );
  }
}

class _CallStatusSection extends StatelessWidget {
  const _CallStatusSection({
    required this.status,
    required this.formattedDuration,
    this.lastCallLogText,
  });

  final CallStatus status;
  final String formattedDuration;
  final String? lastCallLogText;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final Widget content = switch (status) {
      CallStatus.outgoingRinging => const SwaraBadge(
        key: ValueKey('status-outgoing'),
        label: 'Memanggil lawan bicara...',
        icon: Icons.phone_forwarded_rounded,
        tone: SwaraBadgeTone.primary,
      ),
      CallStatus.incomingRinging => const SwaraBadge(
        key: ValueKey('status-incoming'),
        label: 'Panggilan suara masuk',
        icon: Icons.ring_volume_rounded,
        tone: SwaraBadgeTone.accent,
      ),
      CallStatus.connected => Column(
        key: const ValueKey('status-connected'),
        children: [
          const SwaraBadge(
            label: 'Tersambung',
            icon: Icons.check_circle_rounded,
            tone: SwaraBadgeTone.success,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            formattedDuration,
            style: textTheme.headlineMedium?.copyWith(
              color: AppColors.primary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
      CallStatus.ended => Column(
        key: const ValueKey('status-ended'),
        children: [
          const SwaraBadge(
            label: 'Panggilan Berakhir',
            icon: Icons.call_end_rounded,
            tone: SwaraBadgeTone.neutral,
          ),
          if (lastCallLogText != null && lastCallLogText!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              lastCallLogText!,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
      CallStatus.error => const SwaraBadge(
        key: ValueKey('status-error'),
        label: 'Panggilan Gagal',
        icon: Icons.error_outline_rounded,
        tone: SwaraBadgeTone.error,
      ),
      CallStatus.idle => const SwaraBadge(
        key: ValueKey('status-idle'),
        label: 'Menyiapkan panggilan...',
        icon: Icons.call_rounded,
        tone: SwaraBadgeTone.neutral,
      ),
    };

    return AnimatedSwitcher(
      duration: AppSpacing.animNormal,
      switchInCurve: AppSpacing.animCurve,
      switchOutCurve: AppSpacing.animCurve,
      child: content,
    );
  }
}

class _CallOfferSummaryCard extends StatelessWidget {
  const _CallOfferSummaryCard({required this.thread});

  final ChatThreadModel thread;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SwaraCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.inventory_2_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  thread.targetItemTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium,
                ),
              ),
            ],
          ),
          if (thread.offeredItemTitle != null &&
              thread.offeredItemTitle!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Barter dengan: ${thread.offeredItemTitle}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              SwaraBadge(
                label: BusinessRules.transactionModeLabel(thread.offerType),
                tone: OfferBadgeHelper.modeTone(thread.offerType),
              ),
              SwaraBadge(
                label: thread.isEscrow ? 'Ekspedisi · Escrow' : 'Lokal · COD',
                tone: thread.isEscrow
                    ? SwaraBadgeTone.primary
                    : SwaraBadgeTone.neutral,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CallErrorFallbackCard extends StatelessWidget {
  const _CallErrorFallbackCard({
    required this.message,
    required this.isMicPermissionError,
    required this.isPermanentlyDenied,
    required this.onOpenSettings,
    this.onRetry,
  });

  final String message;
  final bool isMicPermissionError;
  final bool isPermanentlyDenied;
  final VoidCallback onOpenSettings;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final headerIcon = isMicPermissionError
        ? Icons.mic_off_rounded
        : Icons.wifi_off_rounded;
    final headerTitle = isMicPermissionError
        ? 'Izin Mikrofon Diperlukan'
        : 'Koneksi Panggilan Gagal';

    return SwaraCard(
      backgroundColor: AppColors.errorSoft,
      borderColor: AppColors.errorBorder,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                headerIcon,
                size: 20,
                color: AppColors.error,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  headerTitle,
                  style: textTheme.titleSmall?.copyWith(color: AppColors.error),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            style: textTheme.bodySmall?.copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
          if (isPermanentlyDenied) ...[
            SwaraButton(
              label: 'Buka Pengaturan Aplikasi',
              icon: Icons.settings_rounded,
              onPressed: onOpenSettings,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.sm),
              SwaraButton(
                label: 'Coba Lagi',
                icon: Icons.refresh_rounded,
                variant: SwaraButtonVariant.secondary,
                onPressed: onRetry,
              ),
            ],
          ] else ...[
            if (onRetry != null)
              SwaraButton(
                label: 'Coba Lagi',
                icon: Icons.refresh_rounded,
                onPressed: onRetry,
              ),
            if (isMicPermissionError) ...[
              if (onRetry != null) const SizedBox(height: AppSpacing.sm),
              SwaraButton(
                label: 'Buka Pengaturan Aplikasi',
                icon: Icons.settings_rounded,
                variant: SwaraButtonVariant.secondary,
                onPressed: onOpenSettings,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _CallControlsBar extends StatelessWidget {
  const _CallControlsBar({
    required this.status,
    required this.isMuted,
    required this.isSpeakerOn,
    required this.onToggleMute,
    required this.onToggleSpeaker,
    required this.onEndCall,
    required this.onAcceptIncoming,
    required this.onRejectIncoming,
    required this.onCloseScreen,
  });

  final CallStatus status;
  final bool isMuted;
  final bool isSpeakerOn;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleSpeaker;
  final VoidCallback onEndCall;
  final VoidCallback onAcceptIncoming;
  final VoidCallback onRejectIncoming;
  final VoidCallback onCloseScreen;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.lg,
          ),
          child: _buildControls(context),
        ),
      ),
    );
  }

  Widget _buildControls(BuildContext context) {
    if (status == CallStatus.incomingRinging) {
      return Row(
        children: [
          Expanded(
            child: SwaraButton(
              label: 'Tolak',
              icon: Icons.call_end_rounded,
              variant: SwaraButtonVariant.danger,
              onPressed: onRejectIncoming,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: FilledButton.icon(
              onPressed: onAcceptIncoming,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: AppColors.surface,
              ),
              icon: const Icon(Icons.call_rounded, size: 18),
              label: const Text('Terima'),
            ),
          ),
        ],
      );
    }

    if (status == CallStatus.ended || status == CallStatus.error) {
      return SwaraButton(
        label: 'Kembali ke Ruang Chat',
        icon: Icons.arrow_back_rounded,
        onPressed: onCloseScreen,
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _ControlCircleButton(
          icon: isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
          label: isMuted ? 'Unmute' : 'Mute',
          isActive: isMuted,
          onTap: onToggleMute,
        ),
        _ControlCircleButton(
          icon: Icons.call_end_rounded,
          label: 'Akhiri',
          isDanger: true,
          onTap: onEndCall,
        ),
        _ControlCircleButton(
          icon: isSpeakerOn
              ? Icons.volume_up_rounded
              : Icons.volume_down_rounded,
          label: 'Speaker',
          isActive: isSpeakerOn,
          onTap: onToggleSpeaker,
        ),
      ],
    );
  }
}

class _ControlCircleButton extends StatelessWidget {
  const _ControlCircleButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
    this.isDanger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final Color bgColor;
    final Color borderColor;
    final Color iconColor;

    if (isDanger) {
      bgColor = AppColors.error;
      borderColor = AppColors.error;
      iconColor = AppColors.surface;
    } else if (isActive) {
      bgColor = AppColors.primarySoft;
      borderColor = AppColors.primaryBorder;
      iconColor = AppColors.primary;
    } else {
      bgColor = AppColors.surfaceMuted;
      borderColor = AppColors.border;
      iconColor = AppColors.textPrimary;
    }

    final size = isDanger ? 64.0 : 56.0;

    return SwaraPressable(
      onTap: onTap,
      borderRadius: AppSpacing.cardRadius,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: AppSpacing.animFast,
              curve: AppSpacing.animCurve,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: bgColor,
                shape: BoxShape.circle,
                border: Border.all(color: borderColor, width: 1),
              ),
              child: Icon(icon, size: isDanger ? 28 : 24, color: iconColor),
            ),
            const SizedBox(height: AppSpacing.xs + 2),
            Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: isDanger
                    ? AppColors.error
                    : (isActive ? AppColors.primary : AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
