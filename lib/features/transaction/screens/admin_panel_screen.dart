import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/admin_models.dart';
import 'package:swara/features/transaction/models/dispute_model.dart';
import 'package:swara/features/transaction/providers/transaction_provider.dart';
import 'package:swara/features/transaction/widgets/admin_dialogs.dart';
import 'package:swara/features/transaction/widgets/admin_dispute_card.dart';
import 'package:swara/features/transaction/widgets/admin_review_cards.dart';
import 'package:swara/features/transaction/widgets/transaction_feedback_banner.dart';

/// Halaman Panel Admin Escrow SWARA (Task T15).
///
/// Hanya dapat diakses oleh pengguna dengan `role == 'admin'` dan mencakup
/// 3 fungsi utama: Putusan Sengketa Escrow (`resolve_dispute`), Verifikasi KYC,
/// dan Moderasi Listing Barang.
class AdminPanelScreen extends StatelessWidget {
  const AdminPanelScreen({super.key, this.provider});

  final TransactionProvider? provider;

  @override
  Widget build(BuildContext context) {
    if (provider != null) {
      return ChangeNotifierProvider<TransactionProvider>.value(
        value: provider!,
        child: const _AdminPanelView(),
      );
    }

    TransactionProvider? existingProvider;
    try {
      existingProvider = Provider.of<TransactionProvider>(context, listen: false);
    } on ProviderNotFoundException {
      existingProvider = null;
    }

    if (existingProvider != null) {
      return const _AdminPanelView();
    }

    return ChangeNotifierProvider<TransactionProvider>(
      create: (_) => TransactionProvider(),
      child: const _AdminPanelView(),
    );
  }
}

class _AdminPanelView extends StatefulWidget {
  const _AdminPanelView();

  @override
  State<_AdminPanelView> createState() => _AdminPanelViewState();
}

class _AdminPanelViewState extends State<_AdminPanelView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TransactionProvider>().loadAdminPanel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TransactionProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel Admin Escrow'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang Panel Admin',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: provider.isAdminLoading ? null : provider.loadAdminPanel,
          ),
        ],
      ),
      body: _buildBody(context, provider),
    );
  }

  Widget _buildBody(BuildContext context, TransactionProvider provider) {
    if (!provider.isAdminLoading &&
        provider.adminErrorMessage == null &&
        !provider.isAdminAuthorized) {
      return _UnauthorizedAdminState(
        onBack: () => Navigator.of(context).maybePop(),
        onRetry: provider.loadAdminPanel,
      );
    }

    final (emptyIcon, emptyTitle, emptySubtitle) = _emptyMeta(provider.adminTab);

    return Column(
      children: [
        if (provider.isAdminAuthorized) ...[
          _AdminTabBar(provider: provider),
          const Divider(height: 1),
        ],
        if (provider.adminActionMessage != null)
          TransactionFeedbackBanner(
            message: provider.adminActionMessage!,
            isError: false,
            onDismiss: provider.clearAdminFeedback,
          )
        else if (provider.adminActionErrorMessage != null)
          TransactionFeedbackBanner(
            message: provider.adminActionErrorMessage!,
            isError: true,
            onDismiss: provider.clearAdminFeedback,
          ),
        Expanded(
          child: SwaraStateView(
            isLoading: provider.isAdminLoading,
            errorMessage: provider.adminErrorMessage,
            isEmpty: provider.isAdminAuthorized && provider.isAdminTabEmpty,
            onRetry: provider.loadAdminPanel,
            emptyIcon: emptyIcon,
            emptyTitle: emptyTitle,
            emptySubtitle: emptySubtitle,
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: provider.loadAdminPanel,
              child: _buildTabContent(context, provider),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabContent(BuildContext context, TransactionProvider provider) {
    return switch (provider.adminTab) {
      AdminPanelTab.disputes => ListView.separated(
          padding: AppSpacing.pagePadding,
          itemCount: provider.adminDisputes.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (_, index) {
            final dispute = provider.adminDisputes[index];
            return AdminDisputeCard(
              dispute: dispute,
              isProcessing: provider.isProcessingAdminItem(dispute.id),
              hasAnyProcessing: provider.adminProcessingId != null,
              onRefund: () => _handleDisputeDecision(
                context,
                dispute,
                DisputeStatus.resolvedRefund,
              ),
              onRelease: () => _handleDisputeDecision(
                context,
                dispute,
                DisputeStatus.resolvedRelease,
              ),
            );
          },
        ),
      AdminPanelTab.kyc => ListView.separated(
          padding: AppSpacing.pagePadding,
          itemCount: provider.adminKycQueue.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (_, index) {
            final submission = provider.adminKycQueue[index];
            return AdminKycCard(
              submission: submission,
              isProcessing: provider.isProcessingAdminItem(submission.id),
              hasAnyProcessing: provider.adminProcessingId != null,
              onApprove: () => _handleApproveKyc(context, submission),
              onReject: () => _handleRejectKyc(context, submission),
            );
          },
        ),
      AdminPanelTab.moderation => ListView.separated(
          padding: AppSpacing.pagePadding,
          itemCount: provider.adminModerationItems.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (_, index) {
            final item = provider.adminModerationItems[index];
            return AdminModerationCard(
              item: item,
              isProcessing: provider.isProcessingAdminItem(item.id),
              hasAnyProcessing: provider.adminProcessingId != null,
              onHide: () => _handleHideItem(context, item),
              onRestore: () => _handleRestoreItem(context, item),
            );
          },
        ),
    };
  }

  (IconData, String, String) _emptyMeta(AdminPanelTab tab) {
    return switch (tab) {
      AdminPanelTab.disputes => (
          Icons.gavel_rounded,
          'Belum ada sengketa Escrow',
          'Komplain transaksi dari pengguna akan tampil di sini untuk diputus Admin Escrow.',
        ),
      AdminPanelTab.kyc => (
          Icons.verified_user_rounded,
          'Belum ada pengajuan KYC',
          'Pengajuan KTP atau Kartu Pelajar/KIA yang menunggu verifikasi akan muncul di sini.',
        ),
      AdminPanelTab.moderation => (
          Icons.inventory_2_rounded,
          'Belum ada listing barang',
          'Daftar barang untuk moderasi kategori akan tampil di sini.',
        ),
    };
  }

  Future<void> _handleDisputeDecision(
    BuildContext context,
    DisputeModel dispute,
    String resolution,
  ) async {
    final provider = context.read<TransactionProvider>();
    final payload = await showAdminDisputeDecisionDialog(
      context,
      initialResolution: resolution,
    );
    if (payload == null || !mounted) return;
    await provider.resolveAdminDispute(
      dispute: dispute,
      resolution: payload.resolution,
      adminNote: payload.adminNote,
    );
  }

  Future<void> _handleApproveKyc(
    BuildContext context,
    AdminKycSubmission submission,
  ) async {
    final provider = context.read<TransactionProvider>();
    final confirmed = await showAdminConfirmDialog(
      context,
      title: 'Setujui Verifikasi KYC?',
      description:
          'Akun ${submission.fullName} akan berstatus Terverifikasi dan mendapat notifikasi.',
      confirmLabel: 'Ya, Setujui',
    );
    if (!confirmed || !mounted) return;
    await provider.reviewAdminKyc(
      submission: submission,
      nextStatus: KycStatus.verified,
    );
  }

  Future<void> _handleRejectKyc(
    BuildContext context,
    AdminKycSubmission submission,
  ) async {
    final provider = context.read<TransactionProvider>();
    final reason = await showAdminReasonDialog(
      context,
      title: 'Tolak Verifikasi KYC',
      fieldLabel: 'Alasan Penolakan KYC',
      hintText: 'Contoh: Foto dokumen buram / tidak terbaca',
      submitLabel: 'Tolak KYC',
    );
    if (reason == null || !mounted) return;
    await provider.reviewAdminKyc(
      submission: submission,
      nextStatus: KycStatus.rejected,
      note: reason,
    );
  }

  Future<void> _handleHideItem(
    BuildContext context,
    AdminModerationItem item,
  ) async {
    final provider = context.read<TransactionProvider>();
    final reason = await showAdminReasonDialog(
      context,
      title: 'Nonaktifkan Listing Melanggar',
      fieldLabel: 'Alasan Moderasi',
      hintText: 'Contoh: Termasuk kategori dilarang (makanan/kendaraan)',
      submitLabel: 'Nonaktifkan',
    );
    if (reason == null || !mounted) return;
    await provider.moderateAdminItem(
      item: item,
      nextStatus: ModerationItemStatus.hidden,
      reason: reason,
    );
  }

  Future<void> _handleRestoreItem(
    BuildContext context,
    AdminModerationItem item,
  ) async {
    final provider = context.read<TransactionProvider>();
    final confirmed = await showAdminConfirmDialog(
      context,
      title: 'Aktifkan Kembali Listing?',
      description:
          'Listing "${item.title}" akan dikembalikan ke status tersedia di Explore.',
      confirmLabel: 'Aktifkan',
    );
    if (!confirmed || !mounted) return;
    await provider.moderateAdminItem(
      item: item,
      nextStatus: ModerationItemStatus.available,
    );
  }
}

class _AdminTabBar extends StatelessWidget {
  const _AdminTabBar({required this.provider});

  final TransactionProvider provider;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: _AdminTabChip(
              label: provider.openDisputeCount > 0
                  ? 'Sengketa (${provider.openDisputeCount})'
                  : 'Sengketa',
              icon: Icons.gavel_rounded,
              isSelected: provider.adminTab == AdminPanelTab.disputes,
              onTap: () => provider.selectAdminTab(AdminPanelTab.disputes),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _AdminTabChip(
              label: provider.pendingKycCount > 0
                  ? 'KYC (${provider.pendingKycCount})'
                  : 'KYC',
              icon: Icons.verified_user_rounded,
              isSelected: provider.adminTab == AdminPanelTab.kyc,
              onTap: () => provider.selectAdminTab(AdminPanelTab.kyc),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _AdminTabChip(
              label: 'Moderasi',
              icon: Icons.shield_rounded,
              isSelected: provider.adminTab == AdminPanelTab.moderation,
              onTap: () => provider.selectAdminTab(AdminPanelTab.moderation),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminTabChip extends StatelessWidget {
  const _AdminTabChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SwaraPressable(
      onTap: onTap,
      borderRadius: AppSpacing.inputRadius,
      child: AnimatedContainer(
        duration: AppSpacing.animNormal,
        curve: AppSpacing.animCurve,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primarySoft : AppColors.surface,
          borderRadius: AppSpacing.inputRadius,
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(
                  color: isSelected ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnauthorizedAdminState extends StatelessWidget {
  const _UnauthorizedAdminState({
    required this.onBack,
    required this.onRetry,
  });

  final VoidCallback onBack;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: SwaraCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.errorSoft,
                  borderRadius: AppSpacing.cardRadius,
                ),
                child: const Icon(
                  Icons.admin_panel_settings_rounded,
                  size: 28,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SwaraBadge(
                label: 'Akses Terbatas · Role Admin',
                tone: SwaraBadgeTone.error,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Akses Khusus Admin Escrow',
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Halaman ini hanya dapat dibuka oleh akun dengan peran admin untuk memutus sengketa Escrow, verifikasi KYC, dan moderasi barang.',
                style: textTheme.bodySmall?.copyWith(fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: SwaraButton(
                      label: 'Muat Ulang',
                      variant: SwaraButtonVariant.secondary,
                      icon: Icons.refresh_rounded,
                      onPressed: onRetry,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: SwaraButton(
                      label: 'Kembali',
                      icon: Icons.arrow_back_rounded,
                      onPressed: onBack,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
