import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/providers/transaction_provider.dart';
import 'package:swara/features/transaction/widgets/transaction_option_tile.dart';

/// Layar pengajuan penawaran transaksi (`T12`: Beli, Barter, dan Tukar Tambah).
///
/// Mengikuti arsitektur `Screen -> Provider -> Repository` dengan dukungan
/// 4 state UI (`SwaraStateView`), validasi form, peringatan selisih nilai > 20%,
/// pembatasan usia `< 17` tahun (> Rp 500.000), dan fallback data dummy lokal.
class CreateOfferScreen extends StatelessWidget {
  const CreateOfferScreen({
    super.key,
    this.targetItem,
    this.targetItemId,
    this.overrideUnder17,
    this.provider,
  });

  final OfferItemSummary? targetItem;
  final String? targetItemId;
  final bool? overrideUnder17;
  final TransactionProvider? provider;

  @override
  Widget build(BuildContext context) {
    final injectedProvider = provider;
    if (injectedProvider != null) {
      return ChangeNotifierProvider<TransactionProvider>.value(
        value: injectedProvider,
        child: _CreateOfferView(
          targetItem: targetItem,
          targetItemId: targetItemId,
          overrideUnder17: overrideUnder17,
        ),
      );
    }

    TransactionProvider? existingProvider;
    try {
      existingProvider = Provider.of<TransactionProvider>(context, listen: false);
    } on ProviderNotFoundException {
      existingProvider = null;
    }

    if (existingProvider != null) {
      return _CreateOfferView(
        targetItem: targetItem,
        targetItemId: targetItemId,
        overrideUnder17: overrideUnder17,
      );
    }

    return ChangeNotifierProvider<TransactionProvider>(
      create: (_) => TransactionProvider(),
      child: _CreateOfferView(
        targetItem: targetItem,
        targetItemId: targetItemId,
        overrideUnder17: overrideUnder17,
      ),
    );
  }
}

class _CreateOfferView extends StatefulWidget {
  const _CreateOfferView({
    this.targetItem,
    this.targetItemId,
    this.overrideUnder17,
  });

  final OfferItemSummary? targetItem;
  final String? targetItemId;
  final bool? overrideUnder17;

  @override
  State<_CreateOfferView> createState() => _CreateOfferViewState();
}

class _CreateOfferViewState extends State<_CreateOfferView> {
  final _formKey = GlobalKey<FormState>();
  final _cashController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadInitialData();
    });
  }

  @override
  void dispose() {
    _cashController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final provider = context.read<TransactionProvider>();
    await provider.loadCreateOfferData(
      targetItem: widget.targetItem,
      targetItemId: widget.targetItemId,
      overrideUnder17: widget.overrideUnder17,
    );
    if (!mounted) return;
    _syncCashController(provider.cashTopup);
  }

  void _syncCashController(int amount) {
    final digitsOnly = _cashController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final currentAmount = int.tryParse(digitsOnly) ?? 0;
    if (currentAmount == amount && _cashController.text.isNotEmpty) return;
    _cashController.text = amount > 0 ? amount.toString() : '';
  }

  Future<void> _handleSubmit() async {
    final provider = context.read<TransactionProvider>();
    if (provider.isBlockedByUnder17Limit) return;

    final isFormValid = _formKey.currentState?.validate() ?? true;
    if (!isFormValid) return;

    final success = await provider.submitOffer();
    if (!mounted) return;

    if (success && provider.lastCreatedOffer != null) {
      await _showSuccessDialog(provider.lastCreatedOffer!);
    }
  }

  Future<void> _showSuccessDialog(OfferModel offer) async {
    final textTheme = Theme.of(context).textTheme;
    final canPopScreen = Navigator.of(context).canPop();

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1.0),
                duration: AppSpacing.animEmphasis,
                curve: Curves.easeOutBack,
                builder: (context, scale, child) {
                  return Transform.scale(scale: scale, child: child);
                },
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppColors.successSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    size: 32,
                    color: AppColors.success,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Penawaran Terkirim',
                style: textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Penawaran ${_modeTitle(offer.type)} untuk "${offer.targetItem?.title ?? 'Barang Target'}" berstatus menunggu persetujuan.',
                style: textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: AppSpacing.inputRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SummaryRow(label: 'Mode', value: _modeTitle(offer.type)),
                    if (offer.offeredItem != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      _SummaryRow(
                        label: 'Barang Kamu',
                        value: offer.offeredItem!.title,
                      ),
                    ],
                    if (offer.cashTopup > 0) ...[
                      const SizedBox(height: AppSpacing.xs),
                      _SummaryRow(
                        label: offer.isBeli ? 'Nominal Beli' : 'Tambah Tunai',
                        value: CurrencyFormatter.formatRupiah(offer.cashTopup),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    _SummaryRow(
                      label: 'Logistik',
                      value: offer.isCod
                          ? 'COD (Tanpa Escrow)'
                          : 'Ekspedisi + Escrow',
                    ),
                    if (!offer.isCod &&
                        offer.paymentMethod != null &&
                        offer.paymentMethod!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      _SummaryRow(
                        label: 'Pembayaran',
                        value: offer.paymentMethodLabel,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          actions: [
            if (AppRoutes.routes.containsKey(AppRoutes.transactions))
              SwaraButton(
                label: 'Lihat Transaksi',
                variant: SwaraButtonVariant.secondary,
                onPressed: () {
                  context.read<TransactionProvider>().selectTab(
                    TransactionOfferTab.outgoing,
                  );
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).pushReplacementNamed(
                    AppRoutes.transactions,
                  );
                },
              ),
            if (canPopScreen)
              SwaraButton(
                label: 'Selesai',
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).pop(offer);
                },
              )
            else
              SwaraButton(
                label: 'Tutup',
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
          ],
        );
      },
    );
  }

  String _modeTitle(String mode) {
    switch (mode) {
      case OfferType.beli:
        return 'Beli';
      case OfferType.barter:
        return 'Barter';
      case OfferType.tukarTambah:
        return 'Tukar Tambah';
      default:
        return mode;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TransactionProvider>();
    final target = provider.targetItem;
    final showFormBar =
        !provider.isCreateLoading &&
        provider.createErrorMessage == null &&
        target != null;

    final hasValidOfferedItem =
        provider.selectedType == OfferType.beli ||
        provider.selectedOfferedItem != null;
    final canSubmit =
        showFormBar &&
        target.isAvailable &&
        hasValidOfferedItem &&
        !provider.isBlockedByUnder17Limit;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajukan Penawaran'),
        actions: [
          if (provider.isUsingFallback)
            const Padding(
              padding: EdgeInsets.only(right: AppSpacing.lg),
              child: Center(
                child: SwaraBadge(
                  label: 'Preview Lokal',
                  icon: Icons.offline_bolt_rounded,
                  tone: SwaraBadgeTone.primary,
                ),
              ),
            ),
        ],
      ),
      body: SwaraStateView(
        isLoading: provider.isCreateLoading,
        errorMessage: provider.createErrorMessage,
        isEmpty: provider.isTargetEmpty,
        onRetry: _loadInitialData,
        emptyIcon: Icons.inventory_2_rounded,
        emptyTitle: 'Barang target tidak ditemukan',
        emptySubtitle:
            'Barang mungkin sudah dihapus atau tidak tersedia lagi untuk ditawar.',
        loadingBuilder: (_) => const _CreateOfferSkeleton(),
        child: target == null
            ? const SizedBox.shrink()
            : Form(
                key: _formKey,
                child: ListView(
                  padding: AppSpacing.pagePadding,
                  children: [
                    _TargetItemCard(
                      target: target,
                      effectiveLogisticsType: provider.effectiveLogisticsType,
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    if (!target.isAvailable) ...[
                      const _NoticeBanner(
                        icon: Icons.lock_rounded,
                        title: 'Barang Target Sudah Terkunci',
                        message:
                            'Barang ini berstatus reserved atau tidak tersedia sehingga tidak dapat menerima penawaran baru.',
                        backgroundColor: AppColors.errorSoft,
                        borderColor: AppColors.errorBorder,
                        accentColor: AppColors.error,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    _OfferModeSection(
                      supportedModes: provider.supportedModes,
                      selectedMode: provider.selectedType,
                      onSelectMode: (mode) {
                        provider.selectType(mode);
                        _syncCashController(provider.cashTopup);
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    if (provider.selectedType != OfferType.beli) ...[
                      _MyItemsSection(
                        items: provider.myAvailableItems,
                        selectedItem: provider.selectedOfferedItem,
                        onSelectItem: (item) {
                          provider.selectOfferedItem(item);
                          _syncCashController(provider.cashTopup);
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    if (provider.selectedType == OfferType.tukarTambah ||
                        provider.selectedType == OfferType.beli) ...[
                      _CashAmountSection(
                        selectedType: provider.selectedType,
                        cashTopup: provider.cashTopup,
                        controller: _cashController,
                        isBlockedByUnder17: provider.isBlockedByUnder17Limit,
                        under17Message: provider.under17LimitMessage,
                        onChanged: provider.setCashTopupFromText,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    if (provider.hasValueGapWarning) ...[
                      _NoticeBanner(
                        icon: Icons.warning_amber_rounded,
                        title:
                            'Peringatan Selisih Nilai ${provider.valueGapPercent.toStringAsFixed(0)}%',
                        message:
                            'Estimasi nilai barang yang diajukan berbeda lebih dari 20% dari barang target. Kamu tetap bisa melanjutkan penawaran ini setelah berdiskusi dengan pemilik.',
                        backgroundColor: AppColors.warningSoft,
                        borderColor: AppColors.warningBorder,
                        accentColor: AppColors.warning,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    if (provider.isBlockedByUnder17Limit) ...[
                      _NoticeBanner(
                        icon: Icons.block_rounded,
                        title: 'Batas Transaksi Usia < 17 Tahun',
                        message:
                            '${provider.under17LimitMessage ?? 'Pengguna di bawah 17 tahun dibatasi maksimal nilai transaksi Rp 500.000.'} Nilai transaksi saat ini ${CurrencyFormatter.formatRupiah(provider.effectiveTransactionValue)}.',
                        backgroundColor: AppColors.errorSoft,
                        borderColor: AppColors.errorBorder,
                        accentColor: AppColors.error,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ] else if (provider.isUnder17) ...[
                      _NoticeBanner(
                        icon: Icons.info_outline_rounded,
                        title: 'Batas Akun Pelajar (< 17 Tahun)',
                        message:
                            'Maksimal estimasi nilai transaksi untuk akun di bawah 17 tahun adalah ${CurrencyFormatter.formatRupiah(BusinessRules.maxUnder17TransactionValue)}.',
                        backgroundColor: AppColors.primarySoft,
                        borderColor: AppColors.primaryBorder,
                        accentColor: AppColors.primary,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    if (provider.submitErrorMessage != null) ...[
                      _NoticeBanner(
                        icon: Icons.error_outline_rounded,
                        title: 'Pengajuan Belum Dapat Dikirim',
                        message: provider.submitErrorMessage!,
                        backgroundColor: AppColors.errorSoft,
                        borderColor: AppColors.errorBorder,
                        accentColor: AppColors.error,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    if (provider.effectiveLogisticsType ==
                        LogisticsType.ekspedisi) ...[
                      _PaymentMethodSection(
                        selectedMethod: provider.selectedCreatePaymentMethod,
                        onSelectMethod: provider.selectCreatePaymentMethod,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    _OfferSummaryCard(
                      modeTitle: _modeTitle(provider.selectedType),
                      effectiveValue: provider.effectiveTransactionValue,
                      logisticsType: provider.effectiveLogisticsType,
                      offeredItem: provider.selectedOfferedItem,
                      cashTopup: provider.cashTopup,
                      selectedType: provider.selectedType,
                      paymentMethod:
                          provider.effectiveLogisticsType ==
                              LogisticsType.ekspedisi
                          ? provider.selectedCreatePaymentMethod
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              ),
      ),
      bottomNavigationBar: showFormBar
          ? Container(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  top: BorderSide(color: AppColors.border, width: 1),
                ),
              ),
              padding: AppSpacing.pagePadding,
              child: SafeArea(
                top: false,
                child: SwaraButton(
                  label: 'Kirim Penawaran',
                  icon: Icons.send_rounded,
                  isLoading: provider.isSubmitting,
                  onPressed: canSubmit ? _handleSubmit : null,
                ),
              ),
            )
          : null,
    );
  }
}

class _TargetItemCard extends StatelessWidget {
  const _TargetItemCard({
    required this.target,
    required this.effectiveLogisticsType,
  });

  final OfferItemSummary target;
  final String effectiveLogisticsType;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SwaraCard(
      onTap:
          target.id.isNotEmpty &&
              AppRoutes.routes.containsKey(AppRoutes.itemDetail)
          ? () {
              Navigator.of(context).pushNamed(
                AppRoutes.itemDetail,
                arguments: target,
              );
            }
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Barang Target',
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              if (target.id.isNotEmpty &&
                  AppRoutes.routes.containsKey(AppRoutes.itemDetail))
                Text(
                  'Lihat Detail',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: AppSpacing.inputRadius,
                child: Container(
                  width: 68,
                  height: 68,
                  color: AppColors.surfaceMuted,
                  child: target.photoUrl != null && target.photoUrl!.isNotEmpty
                      ? Image.network(
                          target.photoUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.inventory_2_rounded,
                            color: AppColors.textSecondary,
                            size: 28,
                          ),
                        )
                      : const Icon(
                          Icons.inventory_2_rounded,
                          color: AppColors.textSecondary,
                          size: 28,
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      target.title,
                      style: textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      CurrencyFormatter.formatEstimated(target.estimatedValue),
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${target.ownerName ?? 'Pemilik'} · ${target.cityLabel}',
                      style: textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              SwaraBadge(
                label: target.isAvailable ? 'Available' : 'Reserved',
                icon: target.isAvailable
                    ? Icons.check_circle_rounded
                    : Icons.lock_rounded,
                tone: target.isAvailable
                    ? SwaraBadgeTone.success
                    : SwaraBadgeTone.error,
              ),
              SwaraBadge(
                label: effectiveLogisticsType == 'cod'
                    ? 'COD (Tanpa Escrow)'
                    : 'Ekspedisi + Escrow',
                icon: effectiveLogisticsType == 'cod'
                    ? Icons.handshake_rounded
                    : Icons.verified_user_rounded,
                tone: effectiveLogisticsType == 'cod'
                    ? SwaraBadgeTone.neutral
                    : SwaraBadgeTone.primary,
              ),
              if (target.surveyScore > 0)
                SwaraBadge(
                  label: 'Survey ${target.surveyScore}%',
                  icon: Icons.fact_check_rounded,
                  tone: SwaraBadgeTone.neutral,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OfferModeSection extends StatelessWidget {
  const _OfferModeSection({
    required this.supportedModes,
    required this.selectedMode,
    required this.onSelectMode,
  });

  final List<String> supportedModes;
  final String selectedMode;
  final ValueChanged<String> onSelectMode;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Mode Penawaran', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Pilih metode transaksi yang tersedia pada barang target.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: supportedModes.map((mode) {
            final isSelected = mode == selectedMode;
            final isLast = mode == supportedModes.last;
            final isBarter = mode == OfferType.barter;

            final activeBg = isBarter
                ? AppColors.accentSoft
                : AppColors.primarySoft;
            final activeColor = isBarter ? AppColors.accent : AppColors.primary;

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: isLast ? 0 : AppSpacing.sm),
                child: SwaraPressable(
                  onTap: () => onSelectMode(mode),
                  borderRadius: AppSpacing.inputRadius,
                  child: AnimatedContainer(
                    duration: AppSpacing.animNormal,
                    curve: AppSpacing.animCurve,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? activeBg : AppColors.surface,
                      borderRadius: AppSpacing.inputRadius,
                      border: Border.all(
                        color: isSelected ? activeColor : AppColors.border,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _modeIcon(mode),
                          size: 20,
                          color: isSelected
                              ? activeColor
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _modeLabel(mode),
                          style: textTheme.labelMedium?.copyWith(
                            color: isSelected
                                ? activeColor
                                : AppColors.textPrimary,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  IconData _modeIcon(String mode) {
    switch (mode) {
      case OfferType.beli:
        return Icons.shopping_bag_rounded;
      case OfferType.barter:
        return Icons.swap_horiz_rounded;
      case OfferType.tukarTambah:
        return Icons.currency_exchange_rounded;
      default:
        return Icons.swap_horiz_rounded;
    }
  }

  String _modeLabel(String mode) {
    switch (mode) {
      case OfferType.beli:
        return 'Beli';
      case OfferType.barter:
        return 'Barter';
      case OfferType.tukarTambah:
        return 'Tukar Tambah';
      default:
        return mode;
    }
  }
}

class _MyItemsSection extends StatelessWidget {
  const _MyItemsSection({
    required this.items,
    required this.selectedItem,
    required this.onSelectItem,
  });

  final List<OfferItemSummary> items;
  final OfferItemSummary? selectedItem;
  final ValueChanged<OfferItemSummary> onSelectItem;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Barang yang Kamu Ajukan', style: textTheme.titleMedium),
            const SwaraBadge(
              label: 'Penawaran Ganda',
              icon: Icons.layers_rounded,
              tone: SwaraBadgeTone.primary,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Pilih barang berstatus available. Satu barang dapat diajukan ke beberapa target selama belum terkunci (reserved).',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.md),
        if (items.isEmpty)
          SwaraCard(
            child: Row(
              children: [
                const Icon(
                  Icons.inventory_2_rounded,
                  color: AppColors.textSecondary,
                  size: 24,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Belum ada barang milikmu yang berstatus available. Unggah barang terlebih dahulu atau pilih mode Beli jika tersedia.',
                    style: textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          )
        else
          Column(
            children: items.map((item) {
              final isSelected = selectedItem?.id == item.id;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: SwaraCard(
                  backgroundColor: isSelected
                      ? AppColors.primarySoft
                      : AppColors.surface,
                  borderColor: isSelected
                      ? AppColors.primary
                      : AppColors.border,
                  onTap: () => onSelectItem(item),
                  child: Row(
                    children: [
                      Icon(
                        isSelected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        size: 22,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${CurrencyFormatter.formatEstimated(item.estimatedValue)} · ${BusinessRules.categoryLabel(item.category)}',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      const SwaraBadge(
                        label: 'Available',
                        tone: SwaraBadgeTone.success,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _CashAmountSection extends StatelessWidget {
  const _CashAmountSection({
    required this.selectedType,
    required this.cashTopup,
    required this.controller,
    required this.isBlockedByUnder17,
    required this.under17Message,
    required this.onChanged,
  });

  final String selectedType;
  final int cashTopup;
  final TextEditingController controller;
  final bool isBlockedByUnder17;
  final String? under17Message;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isTukarTambah = selectedType == OfferType.tukarTambah;

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwaraTextField(
            label: isTukarTambah
                ? 'Nominal Tambah Tunai (Rp)'
                : 'Nominal Penawaran Beli (Rp)',
            controller: controller,
            hintText: 'Contoh: 150000',
            prefixIcon: Icons.payments_rounded,
            keyboardType: TextInputType.number,
            onChanged: onChanged,
            validator: (value) {
              final raw = (value ?? '').trim();
              if (raw.isEmpty) {
                return isTukarTambah
                    ? 'Nominal tambah tunai wajib diisi.'
                    : 'Nominal penawaran beli wajib diisi.';
              }
              if (!RegExp(r'^[0-9]+$').hasMatch(raw)) {
                return 'Masukkan angka tanpa titik atau huruf.';
              }
              final parsed = int.tryParse(raw) ?? 0;
              if (parsed <= 0) {
                return isTukarTambah
                    ? 'Nominal tambah tunai harus lebih dari Rp 0.'
                    : 'Nominal penawaran beli harus lebih dari Rp 0.';
              }
              if (isBlockedByUnder17) {
                return under17Message ??
                    'Nilai transaksi melebihi batas maksimal Rp 500.000 untuk usia di bawah 17 tahun.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Terformat: ${CurrencyFormatter.formatRupiah(cashTopup)}',
            style: textTheme.bodySmall?.copyWith(color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodSection extends StatelessWidget {
  const _PaymentMethodSection({
    required this.selectedMethod,
    required this.onSelectMethod,
  });

  final String selectedMethod;
  final ValueChanged<String> onSelectMethod;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Metode Pembayaran Escrow',
                  style: textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const SwaraBadge(
                label: 'QRIS Tersedia',
                tone: SwaraBadgeTone.primary,
                icon: Icons.qr_code_2_rounded,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Pilih kanal pembayaran yang ingin kamu gunakan setelah penawaran disetujui pemilik barang.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TransactionOptionTile(
                  title: 'QRIS',
                  subtitle: 'Instan',
                  icon: Icons.qr_code_2_rounded,
                  isSelected: selectedMethod == PaymentChannel.qris,
                  isEnabled: true,
                  onTap: () => onSelectMethod(PaymentChannel.qris),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TransactionOptionTile(
                  title: 'OVO',
                  subtitle: 'E-Wallet',
                  icon: Icons.account_balance_wallet_rounded,
                  isSelected: selectedMethod == PaymentChannel.ovo,
                  isEnabled: true,
                  onTap: () => onSelectMethod(PaymentChannel.ovo),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TransactionOptionTile(
                  title: 'Transfer',
                  subtitle: 'Bank VA',
                  icon: Icons.account_balance_rounded,
                  isSelected: selectedMethod == PaymentChannel.transfer,
                  isEnabled: true,
                  onTap: () => onSelectMethod(PaymentChannel.transfer),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OfferSummaryCard extends StatelessWidget {
  const _OfferSummaryCard({
    required this.modeTitle,
    required this.effectiveValue,
    required this.logisticsType,
    required this.offeredItem,
    required this.cashTopup,
    required this.selectedType,
    this.paymentMethod,
  });

  final String modeTitle;
  final int effectiveValue;
  final String logisticsType;
  final OfferItemSummary? offeredItem;
  final int cashTopup;
  final String selectedType;
  final String? paymentMethod;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ringkasan Pengajuan', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          _SummaryRow(label: 'Mode Transaksi', value: modeTitle),
          if (selectedType != OfferType.beli && offeredItem != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _SummaryRow(label: 'Barang Diajukan', value: offeredItem!.title),
          ],
          if (selectedType != OfferType.barter) ...[
            const SizedBox(height: AppSpacing.sm),
            _SummaryRow(
              label: selectedType == OfferType.beli
                  ? 'Nominal Beli'
                  : 'Tambah Tunai',
              value: CurrencyFormatter.formatRupiah(cashTopup),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          _SummaryRow(
            label: 'Estimasi Nilai Transaksi',
            value: CurrencyFormatter.formatRupiah(effectiveValue),
          ),
          const SizedBox(height: AppSpacing.sm),
          _SummaryRow(
            label: 'Metode Logistik',
            value: logisticsType == 'cod'
                ? 'COD (Bypass Escrow)'
                : 'Ekspedisi + Escrow',
          ),
          if (paymentMethod != null && paymentMethod!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            _SummaryRow(
              label: 'Metode Pembayaran',
              value: PaymentChannel.label(paymentMethod!),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.bodySmall),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Text(
            value,
            style: textTheme.labelMedium,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.icon,
    required this.title,
    required this.message,
    required this.backgroundColor,
    required this.borderColor,
    required this.accentColor,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color backgroundColor;
  final Color borderColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: accentColor),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(color: accentColor),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(message, style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CreateOfferSkeleton extends StatelessWidget {
  const _CreateOfferSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        _skeletonBox(height: 120),
        const SizedBox(height: AppSpacing.lg),
        _skeletonBox(height: 76),
        const SizedBox(height: AppSpacing.lg),
        _skeletonBox(height: 92),
        const SizedBox(height: AppSpacing.sm),
        _skeletonBox(height: 92),
      ],
    );
  }

  Widget _skeletonBox({required double height}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.skeleton,
        borderRadius: AppSpacing.cardRadius,
      ),
    );
  }
}
