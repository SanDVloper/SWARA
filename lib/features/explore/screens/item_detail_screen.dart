import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';
import 'package:swara/features/communication/screens/chat_room_screen.dart';
import 'package:swara/features/explore/models/explore_item.dart';
import 'package:swara/features/explore/models/public_owner_profile.dart';
import 'package:swara/features/explore/providers/item_detail_provider.dart';
import 'package:swara/features/listing/models/item_model.dart';
import 'package:swara/features/listing/models/survey_schema.dart';
import 'package:swara/features/transaction/models/offer_model.dart';

/// Halaman Detail Barang — Task T08 (PIC: Guntur).
///
/// Menampilkan galeri foto (`Hero`), hasil *Validation Survey* per kategori,
/// indikator Ekspedisi+Escrow vs COD, profil publik pemilik (privasi terjaga),
/// serta tombol aksi ke Ajukan Penawaran (T12) & Chat (T16).
class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({super.key, this.initialItem, this.itemId});

  final ExploreItem? initialItem;
  final String? itemId;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final PageController _pageController = PageController();
  int _currentPhotoIndex = 0;
  bool _hasLoadedArgs = false;
  ExploreItem? _initialResolvedItem;
  String? _targetItemId;

  ExploreItem _fromItemModel(ItemModel model) {
    return ExploreItem(
      id: model.id,
      ownerId: model.ownerId,
      title: model.title,
      description: model.description,
      category: model.category,
      transactionModes: model.transactionModes.isEmpty
          ? const ['barter']
          : model.transactionModes,
      estimatedValue: model.estimatedValue,
      weightKg: model.weightKg,
      isBulky: model.isBulky,
      logisticsType: model.logisticsType,
      surveyAnswers: Map<String, dynamic>.from(model.surveyAnswers),
      surveyScore: model.surveyScore,
      minusNote: model.minusNote,
      photoUrls: model.photoUrls,
      cityLabel: model.cityLabel.isEmpty ? 'Singaraja, Buleleng' : model.cityLabel,
      lat: model.lat,
      lng: model.lng,
      status: model.status,
      createdAt: model.createdAt ?? DateTime.now(),
    );
  }

  ExploreItem _fromOfferItemSummary(OfferItemSummary summary) {
    return ExploreItem(
      id: summary.id,
      ownerId: summary.ownerId,
      title: summary.title,
      description: '',
      category: summary.category,
      transactionModes: summary.transactionModes.isEmpty
          ? const ['barter']
          : summary.transactionModes,
      estimatedValue: summary.estimatedValue,
      weightKg: summary.weightKg,
      isBulky: summary.isBulky,
      logisticsType: summary.logisticsType,
      surveyAnswers: const <String, dynamic>{},
      surveyScore: summary.surveyScore,
      minusNote: '',
      photoUrls: summary.photoUrls,
      cityLabel: summary.cityLabel,
      status: summary.status,
      createdAt: DateTime.now(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasLoadedArgs) return;
    _hasLoadedArgs = true;

    ExploreItem? itemArg = widget.initialItem;
    String? idArg = widget.itemId;

    final routeArgs = ModalRoute.of(context)?.settings.arguments;
    if (itemArg == null && routeArgs is ExploreItem) {
      itemArg = routeArgs;
    } else if (itemArg == null && routeArgs is ItemModel) {
      itemArg = _fromItemModel(routeArgs);
    } else if (itemArg == null && routeArgs is OfferItemSummary) {
      itemArg = _fromOfferItemSummary(routeArgs);
    } else if (idArg == null && routeArgs is String) {
      idArg = routeArgs;
    }

    _initialResolvedItem = itemArg;
    _targetItemId = itemArg?.id ?? idArg;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ItemDetailProvider>().loadDetail(
        initialItem: itemArg,
        itemId: idArg,
      );
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openCreateOffer(ExploreItem item) {
    if (AppRoutes.routes.containsKey(AppRoutes.createOffer)) {
      Navigator.of(context).pushNamed(AppRoutes.createOffer, arguments: item);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Halaman Ajukan Penawaran (Barter/Tukar Tambah/Beli) akan tersedia pada Task T12.',
          ),
        ),
      );
    }
  }

  String? _resolveCurrentUserId(BuildContext context) {
    try {
      final authId = context.read<AuthProvider>().currentUser?.id;
      if (authId != null && authId.isNotEmpty) return authId;
    } on ProviderNotFoundException {
      // Abaikan jika ItemDetailScreen dipakai terisolasi tanpa AuthProvider.
    }
    if (SupabaseConfig.isConfigured) {
      return Supabase.instance.client.auth.currentUser?.id;
    }
    return null;
  }

  Future<void> _openChatRoom(ExploreItem item) async {
    if (!AppRoutes.routes.containsKey(AppRoutes.chatRoom)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Ruang Chat Realtime dengan pemilik akan tersedia pada Task T16.',
          ),
        ),
      );
      return;
    }

    CommunicationProvider? commProvider;
    try {
      commProvider = context.read<CommunicationProvider>();
    } on ProviderNotFoundException {
      commProvider = null;
    }

    final existingThread = await commProvider?.findThreadForItem(item.id);
    if (!mounted) return;

    if (existingThread != null) {
      Navigator.of(context).pushNamed(
        AppRoutes.chatRoom,
        arguments: ChatRoomArgs(
          offerId: existingThread.offerId,
          thread: existingThread,
        ),
      );
      return;
    }

    final shouldOffer = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardRadius),
        title: const Text('Mulai Chat Negosiasi'),
        content: Text(
          'Ruang chat SWARA terhubung dengan penawaran transaksi. '
          'Belum ada penawaran aktif untuk "${item.title}". '
          'Ajukan penawaran sekarang agar chat langsung terbuka?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Ajukan Penawaran'),
          ),
        ],
      ),
    );
    if (shouldOffer == true && mounted) {
      _openCreateOffer(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ItemDetailProvider>();
    final hasTargetId = _targetItemId != null && _targetItemId!.isNotEmpty;
    final isMatchedProviderItem =
        provider.item != null &&
        (!hasTargetId || provider.item!.id == _targetItemId);
    final item = isMatchedProviderItem ? provider.item : _initialResolvedItem;
    final owner = isMatchedProviderItem ? provider.ownerProfile : null;
    final waitingInitialFetch =
        hasTargetId &&
        item == null &&
        provider.errorMessage == null &&
        !provider.isEmpty;
    final showLoading =
        (provider.isLoading && item == null) || waitingInitialFetch;
    final showEmpty = !showLoading && provider.errorMessage == null && item == null;

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Barang')),
      body: SwaraStateView(
        isLoading: showLoading,
        isEmpty: showEmpty,
        errorMessage: item == null ? provider.errorMessage : null,
        onRetry: () => provider.loadDetail(
          initialItem: item ?? _initialResolvedItem ?? widget.initialItem,
          itemId: item?.id ?? _targetItemId ?? widget.itemId,
        ),
        emptyIcon: Icons.inventory_2_rounded,
        emptyTitle: 'Barang tidak ditemukan',
        emptySubtitle:
            'Barang ini mungkin sudah tidak tersedia atau telah dihapus pemiliknya.',
        child: item == null
            ? const SizedBox.shrink()
            : Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Galeri Foto + Hero Transition
                          _PhotoGallery(
                            item: item,
                            pageController: _pageController,
                            currentIndex: _currentPhotoIndex,
                            onPageChanged: (idx) {
                              setState(() => _currentPhotoIndex = idx);
                            },
                          ),

                          Padding(
                            padding: AppSpacing.pagePadding,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // 2. Ringkasan Judul, Harga, Mode & Lokasi
                                _ItemSummarySection(item: item),
                                const SizedBox(height: AppSpacing.lg),

                                // 3. Indikator Logistik Otomatis (Ekspedisi+Escrow vs COD)
                                _LogisticsBanner(item: item),
                                const SizedBox(height: AppSpacing.lg),

                                // 4. Hasil Validation Survey per Kategori
                                _ValidationSurveyCard(item: item),
                                const SizedBox(height: AppSpacing.lg),

                                // 5. Deskripsi Barang
                                _DescriptionCard(description: item.description),
                                const SizedBox(height: AppSpacing.lg),

                                // 6. Profil Publik Pemilik (Privasi Terjaga)
                                _PublicOwnerCard(
                                  item: item,
                                  owner: owner,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Sticky Bottom Action Bar (1 CTA Utama + 1 Tombol Sekunder Chat)
                  _BottomActionBar(
                    item: item,
                    isOwnItem:
                        item.ownerId.isNotEmpty &&
                        item.ownerId == _resolveCurrentUserId(context),
                    onChat: () => _openChatRoom(item),
                    onOffer: () => _openCreateOffer(item),
                    onOpenTransactions: () {
                      if (AppRoutes.routes.containsKey(AppRoutes.transactions)) {
                        Navigator.of(context).pushNamed(AppRoutes.transactions);
                      }
                    },
                  ),
                ],
              ),
      ),
    );
  }
}

class _PhotoGallery extends StatelessWidget {
  const _PhotoGallery({
    required this.item,
    required this.pageController,
    required this.currentIndex,
    required this.onPageChanged,
  });

  final ExploreItem item;
  final PageController pageController;
  final int currentIndex;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final photos = item.photoUrls;

    return Container(
      color: AppColors.surfaceMuted,
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (photos.isEmpty)
              Hero(
                tag: 'item-${item.id}',
                child: const _DetailPhotoFallback(),
              )
            else
              PageView.builder(
                controller: pageController,
                itemCount: photos.length,
                onPageChanged: onPageChanged,
                itemBuilder: (context, index) {
                  final image = Image.network(
                    photos[index],
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const _DetailPhotoFallback(),
                  );
                  if (index == 0) {
                    return Hero(tag: 'item-${item.id}', child: image);
                  }
                  return image;
                },
              ),

            // Status badge bila barang sedang terkunci, terjual, atau dinonaktifkan
            if (item.status != 'available')
              Positioned(
                top: AppSpacing.md,
                left: AppSpacing.md,
                child: SwaraBadge(
                  label: switch (item.status) {
                    'reserved' => 'Reserved',
                    'completed' => 'Terjual',
                    'hidden' => 'Dinonaktifkan',
                    _ => item.status,
                  },
                  icon: item.status == 'completed'
                      ? Icons.check_circle_rounded
                      : Icons.lock_rounded,
                  tone: switch (item.status) {
                    'completed' => SwaraBadgeTone.success,
                    'hidden' => SwaraBadgeTone.error,
                    _ => SwaraBadgeTone.warning,
                  },
                ),
              ),

            // Indikator slide foto jika lebih dari 1 foto
            if (photos.length > 1)
              Positioned(
                bottom: AppSpacing.md,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(photos.length, (idx) {
                    final isActive = idx == currentIndex;
                    return AnimatedContainer(
                      duration: AppSpacing.animNormal,
                      curve: AppSpacing.animCurve,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: isActive ? 20 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isActive ? AppColors.primary : AppColors.surface,
                        borderRadius: AppSpacing.pillRadius,
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ItemSummarySection extends StatelessWidget {
  const _ItemSummarySection({required this.item});

  final ExploreItem item;

  SwaraBadgeTone _modeTone(String mode) {
    switch (mode) {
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
    final priceText = item.primaryMode == 'beli'
        ? CurrencyFormatter.formatRupiah(item.estimatedValue)
        : CurrencyFormatter.formatEstimated(item.estimatedValue);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            ...item.transactionModes.map(
              (mode) => SwaraBadge(
                label: BusinessRules.transactionModeLabel(mode),
                tone: _modeTone(mode),
              ),
            ),
            SwaraBadge(
              label: BusinessRules.categoryLabel(item.category),
              tone: SwaraBadgeTone.neutral,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(item.title, style: textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          priceText,
          style: textTheme.titleLarge?.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            const Icon(
              Icons.location_on_rounded,
              size: 16,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                item.displayLocation,
                style: textTheme.bodySmall?.copyWith(fontSize: 13),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LogisticsBanner extends StatelessWidget {
  const _LogisticsBanner({required this.item});

  final ExploreItem item;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isCod = item.logisticsType == 'cod';

    return SwaraCard(
      backgroundColor: isCod ? AppColors.accentSoft : AppColors.primarySoft,
      borderColor: isCod ? AppColors.accentBorder : AppColors.primaryBorder,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isCod ? Icons.handshake_rounded : Icons.verified_user_rounded,
            color: isCod ? AppColors.accent : AppColors.primary,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCod
                      ? 'Lokal / COD (Tanpa Escrow)'
                      : 'Ekspedisi + Escrow Aman SWARA',
                  style: textTheme.titleSmall?.copyWith(
                    color: isCod ? AppColors.accent : AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isCod
                      ? 'Berat ${item.weightKg.toStringAsFixed(1)} kg${item.isBulky ? ' (ukuran besar)' : ''}. Transaksi dilakukan secara tatap muka lokal tanpa penahanan Escrow.'
                      : 'Berat ${item.weightKg.toStringAsFixed(1)} kg. Dana jaminan/pembayaran ditahan aman oleh Escrow hingga barang diterima sesuai Validation Survey.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ValidationSurveyCard extends StatelessWidget {
  const _ValidationSurveyCard({required this.item});

  final ExploreItem item;

  String _formatSurveyKey(String rawKey) {
    final questions = SurveySchema.questionsFor(item.category);
    for (final q in questions) {
      if (q.id == rawKey) return q.question;
    }
    for (final cat in SurveySchema.supportedCategories) {
      for (final q in SurveySchema.questionsFor(cat)) {
        if (q.id == rawKey) return q.question;
      }
    }
    final words = rawKey
        .replaceAll('_', ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}');
    return words.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final entries = item.surveyAnswers.entries.toList();

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Micro-animation momen sukses 260ms sesuai DESIGN_SYSTEM.md
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.7, end: 1.0),
                duration: AppSpacing.animEmphasis,
                curve: Curves.easeOutBack,
                builder: (context, scale, child) {
                  return Transform.scale(scale: scale, child: child);
                },
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.successSoft,
                    borderRadius: AppSpacing.inputRadius,
                    border: Border.all(color: AppColors.successBorder),
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    size: 20,
                    color: AppColors.success,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Hasil Validation Survey', style: textTheme.titleMedium),
                    Text(
                      'Kategori ${BusinessRules.categoryLabel(item.category)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              SwaraBadge(
                label: 'Skor ${item.surveyScore}%',
                tone: item.surveyScore >= 75
                    ? SwaraBadgeTone.success
                    : SwaraBadgeTone.warning,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),

          if (entries.isEmpty)
            Text(
              'Ringkasan kondisi barang telah terverifikasi dengan skor ${item.surveyScore}%.',
              style: textTheme.bodySmall,
            )
          else
            Column(
              children: entries.map((entry) {
                final val = entry.value;
                final isBool = val is bool;
                final valueLabel = isBool
                    ? (val ? 'Sesuai / Baik' : 'Ada Catatan')
                    : val.toString();
                final valueColor = isBool
                    ? (val ? AppColors.success : AppColors.warning)
                    : AppColors.textPrimary;

                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isBool
                            ? (val
                                  ? Icons.check_circle_rounded
                                  : Icons.error_rounded)
                            : Icons.check_circle_outline_rounded,
                        size: 16,
                        color: valueColor,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _formatSurveyKey(entry.key),
                          style: textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        valueLabel,
                        style: textTheme.labelSmall?.copyWith(
                          color: valueColor,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),

          // Catatan Minus Jujur
          if (item.minusNote.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: AppSpacing.inputRadius,
                border: Border.all(color: AppColors.warningBorder, width: 1),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_rounded,
                    size: 18,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Catatan Minus Jujur',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.warning,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(item.minusNote, style: textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DescriptionCard extends StatelessWidget {
  const _DescriptionCard({required this.description});

  final String description;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Deskripsi Barang', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Text(
            description.trim().isNotEmpty
                ? description
                : 'Pemilik belum menambahkan deskripsi tambahan untuk barang ini.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _PublicOwnerCard extends StatelessWidget {
  const _PublicOwnerCard({required this.item, required this.owner});

  final ExploreItem item;
  final PublicOwnerProfile? owner;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final ownerName = owner?.fullName ?? 'Pengguna SWARA';
    final ownerCity = owner?.cityLabel ?? item.cityLabel;

    return SwaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pemilik Barang', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: AppSpacing.inputRadius,
                  border: Border.all(color: AppColors.primaryBorder),
                ),
                child: const Icon(
                  Icons.person_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ownerName, style: textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(ownerCity, style: textTheme.bodySmall),
                  ],
                ),
              ),
              if (owner != null)
                SwaraBadge(
                  label: owner!.kycBadgeLabel,
                  icon: owner!.isVerified
                      ? Icons.verified_user_rounded
                      : Icons.shield_rounded,
                  tone: owner!.isVerified
                      ? SwaraBadgeTone.success
                      : SwaraBadgeTone.neutral,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const Icon(
                Icons.privacy_tip_rounded,
                size: 15,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs + 2),
              Expanded(
                child: Text(
                  'Privasi terjaga: tanggal lahir, alamat lengkap, dan no. HP pemilik disembunyikan.',
                  style: textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.item,
    required this.isOwnItem,
    required this.onChat,
    required this.onOffer,
    required this.onOpenTransactions,
  });

  final ExploreItem item;
  final bool isOwnItem;
  final VoidCallback onChat;
  final VoidCallback onOffer;
  final VoidCallback onOpenTransactions;

  @override
  Widget build(BuildContext context) {
    final isAvailable = item.status == 'available';

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: SafeArea(
        top: false,
        child: isOwnItem
            ? Row(
                children: [
                  const SwaraBadge(
                    label: 'Barang Milikmu',
                    icon: Icons.inventory_2_rounded,
                    tone: SwaraBadgeTone.primary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: SwaraButton(
                      label: 'Lihat Penawaran Masuk',
                      icon: Icons.receipt_long_rounded,
                      variant: SwaraButtonVariant.secondary,
                      onPressed: onOpenTransactions,
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: SwaraButton(
                      label: 'Chat',
                      icon: Icons.chat_bubble_rounded,
                      variant: SwaraButtonVariant.secondary,
                      onPressed: onChat,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: SwaraButton(
                      label: switch (item.status) {
                        'available' => 'Ajukan Penawaran',
                        'completed' => 'Barang Sudah Terjual',
                        'hidden' => 'Barang Tidak Tersedia',
                        _ => 'Barang Reserved',
                      },
                      icon: isAvailable
                          ? Icons.swap_horiz_rounded
                          : (item.status == 'completed'
                                ? Icons.check_circle_rounded
                                : Icons.lock_rounded),
                      onPressed: isAvailable ? onOffer : null,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _DetailPhotoFallback extends StatelessWidget {
  const _DetailPhotoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceMuted,
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_rounded,
        size: 48,
        color: AppColors.textSecondary,
      ),
    );
  }
}
