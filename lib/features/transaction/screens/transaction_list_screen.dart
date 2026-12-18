import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/providers/transaction_provider.dart';
import 'package:swara/features/transaction/screens/escrow_screen.dart';
import 'package:swara/features/transaction/widgets/offer_approval_card.dart';
import 'package:swara/features/transaction/widgets/transaction_feedback_banner.dart';

/// Halaman daftar & persetujuan penawaran transaksi SWARA (T13 -> T14).
///
/// Seluruh akses data, penguncian `reserved`, dan navigasi ke Escrow/COD
/// dijalankan melalui [TransactionProvider].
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

    TransactionProvider? existingProvider;
    try {
      existingProvider = Provider.of<TransactionProvider>(context, listen: false);
    } on ProviderNotFoundException {
      existingProvider = null;
    }

    if (existingProvider != null) {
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
        title: const Text('Penawaran & Transaksi'),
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
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              children: [
                Row(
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
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _buildFilterChip(
                        provider,
                        TransactionStatusFilter.all,
                        'Semua',
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _buildFilterChip(
                        provider,
                        TransactionStatusFilter.pending,
                        'Menunggu',
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _buildFilterChip(
                        provider,
                        TransactionStatusFilter.active,
                        'Berjalan',
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _buildFilterChip(
                        provider,
                        TransactionStatusFilter.finished,
                        'Selesai/Batal',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (provider.actionMessage != null)
            TransactionFeedbackBanner(
              message: provider.actionMessage!,
              isError: false,
              onDismiss: provider.clearActionFeedback,
            )
          else if (provider.actionErrorMessage != null)
            TransactionFeedbackBanner(
              message: provider.actionErrorMessage!,
              isError: true,
              onDismiss: provider.clearActionFeedback,
            ),
          Expanded(
            child: SwaraStateView(
              isLoading: provider.isLoading,
              errorMessage: provider.errorMessage,
              isEmpty: offers.isEmpty,
              onRetry: provider.loadOffers,
              emptyIcon: isIncoming
                  ? Icons.inbox_rounded
                  : Icons.swap_horiz_rounded,
              emptyTitle: _emptyTitle(provider.statusFilter, isIncoming),
              emptySubtitle: _emptySubtitle(provider.statusFilter, isIncoming),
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
                      onOpenEscrow: offer.canOpenEscrowOrCod
                          ? () => _openEscrowDetail(context, offer.id)
                          : null,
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

  Widget _buildFilterChip(
    TransactionProvider provider,
    TransactionStatusFilter filter,
    String label,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: provider.statusFilter == filter,
      onSelected: (_) => provider.selectStatusFilter(filter),
    );
  }

  String _emptyTitle(TransactionStatusFilter filter, bool isIncoming) {
    if (filter != TransactionStatusFilter.all) {
      return 'Tidak ada transaksi pada filter ini';
    }
    return isIncoming
        ? 'Belum ada penawaran masuk'
        : 'Belum ada penawaran terkirim';
  }

  String _emptySubtitle(TransactionStatusFilter filter, bool isIncoming) {
    if (filter != TransactionStatusFilter.all) {
      return 'Ubah filter status di atas untuk melihat daftar transaksi lainnya.';
    }
    return isIncoming
        ? 'Penawaran beli, barter, atau tukar tambah untuk barangmu akan muncul di sini.'
        : 'Ajukan penawaran ke barang yang kamu minati dari halaman Detail Barang.';
  }

  void _openEscrowDetail(BuildContext context, String offerId) {
    final provider = context.read<TransactionProvider>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EscrowScreen(offerId: offerId, provider: provider),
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
          'Saat penawaran ini disetujui, barang yang terlibat langsung terkunci (reserved) dan semua penawaran ganda lainnya untuk barang tersebut akan otomatis dibatalkan.',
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
