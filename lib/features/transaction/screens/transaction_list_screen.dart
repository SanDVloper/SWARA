import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/providers/transaction_provider.dart';
import 'package:swara/features/transaction/widgets/offer_approval_card.dart';

/// Halaman daftar & persetujuan penawaran transaksi SWARA (Task T13).
///
/// Seluruh akses data dan penguncian `reserved` dijalankan melalui
/// [TransactionProvider], tanpa memanggil Repository atau Supabase langsung.
class TransactionListScreen extends StatelessWidget {
  const TransactionListScreen({super.key, this.provider});

  final TransactionProvider? provider;

  @override
  Widget build(BuildContext context) {
    if (provider != null) {
      return ChangeNotifierProvider<TransactionProvider>.value(
        value: provider!,
        child: const _TransactionListView(),
      );
    }

    // Jika TransactionProvider belum didaftarkan di MultiProvider root (sebelum integrasi T19),
    // screen tetap dapat berjalan mandiri dengan provider lokal.
    bool hasProviderInTree = true;
    try {
      Provider.of<TransactionProvider>(context, listen: false);
    } catch (_) {
      hasProviderInTree = false;
    }

    if (hasProviderInTree) {
      return const _TransactionListView();
    }

    return ChangeNotifierProvider<TransactionProvider>(
      create: (_) => TransactionProvider(),
      child: const _TransactionListView(),
    );
  }
}

class _TransactionListView extends StatefulWidget {
  const _TransactionListView();

  @override
  State<_TransactionListView> createState() => _TransactionListViewState();
}

class _TransactionListViewState extends State<_TransactionListView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TransactionProvider>().loadOffers();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TransactionProvider>();
    final offers = provider.visibleOffers;
    final isIncoming = provider.activeTab == TransactionOfferTab.incoming;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Penawaran & Penguncian'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang penawaran',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: provider.isLoading ? null : provider.loadOffers,
          ),
        ],
      ),
      body: Column(
        children: [
          // Pemilih tab Masuk vs Terkirim
          Container(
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
                  child: _TabChip(
                    label: provider.pendingIncomingCount > 0
                        ? 'Masuk (${provider.pendingIncomingCount})'
                        : 'Penawaran Masuk',
                    isSelected: isIncoming,
                    icon: Icons.inbox_rounded,
                    onTap: () =>
                        provider.selectTab(TransactionOfferTab.incoming),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _TabChip(
                    label: 'Penawaran Terkirim',
                    isSelected: !isIncoming,
                    icon: Icons.outbox_rounded,
                    onTap: () =>
                        provider.selectTab(TransactionOfferTab.outgoing),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Banner hasil penguncian reserved / pesan error aksi
          if (provider.actionMessage != null)
            _ActionFeedbackBanner(
              message: provider.actionMessage!,
              isError: false,
              onDismiss: provider.clearActionFeedback,
            )
          else if (provider.actionErrorMessage != null)
            _ActionFeedbackBanner(
              message: provider.actionErrorMessage!,
              isError: true,
              onDismiss: provider.clearActionFeedback,
            ),

          // Konten utama dengan 4 kondisi wajib (Loading, Empty, Error, Content)
          Expanded(
            child: SwaraStateView(
              isLoading: provider.isLoading,
              errorMessage: provider.errorMessage,
              isEmpty: offers.isEmpty,
              onRetry: provider.loadOffers,
              emptyIcon: isIncoming
                  ? Icons.inbox_rounded
                  : Icons.swap_horiz_rounded,
              emptyTitle: isIncoming
                  ? 'Belum ada penawaran masuk'
                  : 'Belum ada penawaran terkirim',
              emptySubtitle: isIncoming
                  ? 'Penawaran beli, barter, atau tukar tambah untuk barangmu akan muncul di sini.'
                  : 'Ajukan penawaran ke barang yang kamu minati dari halaman Detail Barang.',
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: provider.loadOffers,
                child: ListView.separated(
                  padding: AppSpacing.pagePadding,
                  itemCount: offers.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final offer = offers[index];
                    return OfferApprovalCard(
                      offer: offer,
                      isIncoming: isIncoming,
                      isProcessing: provider.isProcessingOffer(offer.id),
                      hasAnyProcessing: provider.processingOfferId != null,
                      onApprove: () => _confirmAndApprove(context, offer),
                      onReject: () => _showRejectDialog(context, offer),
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

  Future<void> _confirmAndApprove(
    BuildContext context,
    OfferModel offer,
  ) async {
    final provider = context.read<TransactionProvider>();
    final textTheme = Theme.of(context).textTheme;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
        title: Row(
          children: [
            const Icon(Icons.lock_rounded, color: AppColors.primary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Setujui & Kunci Reserved?',
                style: textTheme.titleLarge,
              ),
            ),
          ],
        ),
        content: Text(
          'Saat penawaran ini disetujui, barang yang terlibat langsung terkunci '
          '(reserved) dan semua penawaran ganda lainnya untuk barang tersebut '
          'akan otomatis dibatalkan.',
          style: textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Ya, Setujui'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await provider.acceptOffer(offer.id);
  }

  Future<void> _showRejectDialog(
    BuildContext context,
    OfferModel offer,
  ) async {
    final provider = context.read<TransactionProvider>();
    final formKey = GlobalKey<FormState>();
    final reasonController = TextEditingController();
    final textTheme = Theme.of(context).textTheme;

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
        title: Text('Tolak Penawaran', style: textTheme.titleLarge),
        content: Form(
          key: formKey,
          child: SwaraTextField(
            label: 'Alasan Penolakan',
            controller: reasonController,
            hintText: 'Contoh: Estimasi nilai barang belum sesuai',
            maxLines: 3,
            prefixIcon: Icons.edit_note_rounded,
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isEmpty) {
                return 'Alasan penolakan wajib diisi.';
              }
              if (text.length < 5) {
                return 'Tuliskan alasan minimal 5 karakter agar jelas bagi pengaju.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.surface,
            ),
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Tolak Penawaran'),
          ),
        ],
      ),
    );

    final reason = reasonController.text.trim();
    reasonController.dispose();

    if (submitted != true || !mounted) return;
    await provider.rejectOffer(offerId: offer.id, reason: reason);
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.isSelected,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final IconData icon;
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
          horizontal: AppSpacing.md,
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
            const SizedBox(width: AppSpacing.xs + 2),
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

class _ActionFeedbackBanner extends StatelessWidget {
  const _ActionFeedbackBanner({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bg = isError ? AppColors.errorSoft : AppColors.successSoft;
    final border = isError ? AppColors.errorBorder : AppColors.successBorder;
    final accent = isError ? AppColors.error : AppColors.success;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      child: SwaraCard(
        backgroundColor: bg,
        borderColor: border,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.7, end: 1.0),
              duration: AppSpacing.animEmphasis,
              curve: Curves.easeOutBack,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Icon(
                isError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
                size: 20,
                color: accent,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 18),
              color: AppColors.textSecondary,
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
            ),
          ],
        ),
      ),
    );
  }
}
