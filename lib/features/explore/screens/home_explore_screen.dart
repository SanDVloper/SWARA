import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/explore/models/explore_filter.dart';
import 'package:swara/features/explore/models/explore_item.dart';
import 'package:swara/features/explore/providers/explore_provider.dart';
import 'package:swara/features/explore/widgets/explore_filter_sheet.dart';

/// Beranda / Explore Screen (*Golden Screen*) — Task T06 (PIC: Guntur).
///
/// Menampilkan feed 2 kolom barang berstatus `available` menggunakan
/// `SwaraProductCard` (maks. 4 informasi per kartu), dilengkapi pencarian,
/// filter kategori, filter mode/harga/lokasi, dan 4 state UI standar.
class HomeExploreScreen extends StatefulWidget {
  const HomeExploreScreen({super.key});

  @override
  State<HomeExploreScreen> createState() => _HomeExploreScreenState();
}

class _HomeExploreScreenState extends State<HomeExploreScreen> {
  static const List<String?> _categories = [
    null,
    'fashion',
    'elektronik',
    'rumah_tangga',
    'hobi',
  ];

  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<ExploreProvider>();
      await provider.initialize();
      if (mounted && _searchController.text != provider.filter.searchQuery) {
        _searchController.text = provider.filter.searchQuery;
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      context.read<ExploreProvider>().updateSearchQuery(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<ExploreProvider>().updateSearchQuery('');
  }

  Future<void> _openFilterSheet() async {
    final provider = context.read<ExploreProvider>();
    final result = await showModalBottomSheet<ExploreFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.rCard),
        ),
      ),
      builder: (_) => ExploreFilterSheet(initialFilter: provider.filter),
    );

    if (result != null && mounted) {
      await provider.applyFilter(result);
    }
  }

  void _openMapScreen() {
    if (AppRoutes.routes.containsKey(AppRoutes.map)) {
      Navigator.of(context).pushNamed(AppRoutes.map);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Peta Lokasi GPS akan tersedia pada Task T07.'),
        ),
      );
    }
  }

  void _openItemDetail(ExploreItem item) {
    if (AppRoutes.routes.containsKey(AppRoutes.itemDetail)) {
      Navigator.of(context).pushNamed(AppRoutes.itemDetail, arguments: item);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Detail "${item.title}" akan tersedia pada Task T08.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final provider = context.watch<ExploreProvider>();
    final filter = provider.filter;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.swap_horiz_rounded,
                size: 18,
                color: AppColors.surface,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text('SWARA', style: textTheme.titleLarge),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: TextButton.icon(
              onPressed: _openMapScreen,
              icon: const Icon(Icons.map_rounded, size: 18),
              label: const Text('Peta'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Area Pencarian + Tombol Filter + Chip Kategori
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search Bar + Filter Button
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: _onSearchChanged,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (value) {
                          _searchDebounce?.cancel();
                          context.read<ExploreProvider>().updateSearchQuery(
                            value,
                          );
                        },
                        decoration: InputDecoration(
                          hintText: 'Cari barang barter atau preloved...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  onPressed: _clearSearch,
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                  tooltip: 'Hapus pencarian',
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _FilterButton(
                      activeCount: filter.advancedFilterCount,
                      onPressed: _openFilterSheet,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Horizontal Chip Kategori
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final catKey = _categories[index];
                      final label = catKey == null
                          ? 'Semua'
                          : BusinessRules.categoryLabel(catKey);
                      final isSelected = filter.category == catKey;
                      return ChoiceChip(
                        label: Text(label),
                        selected: isSelected,
                        onSelected: (_) {
                          context.read<ExploreProvider>().selectCategory(
                            catKey,
                          );
                        },
                      );
                    },
                  ),
                ),

                // Ringkasan filter aktif (muncul jika ada filter aktif)
                AnimatedSwitcher(
                  duration: AppSpacing.animNormal,
                  switchInCurve: AppSpacing.animCurve,
                  switchOutCurve: AppSpacing.animCurve,
                  child: filter.hasAnyFilter
                      ? Padding(
                          key: const ValueKey('active-filters'),
                          padding: const EdgeInsets.only(top: AppSpacing.sm),
                          child: _ActiveFilterSummary(
                            filter: filter,
                            onReset: () {
                              _searchController.clear();
                              context.read<ExploreProvider>().resetFilter();
                            },
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('no-filters')),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Feed 2 Kolom + 4 State UI Wajib (Loading, Empty, Error, Success)
          Expanded(
            child: SwaraStateView(
              isLoading: provider.isLoading,
              isEmpty: provider.isEmpty,
              errorMessage: provider.errorMessage,
              onRetry: provider.loadItems,
              emptyIcon: filter.hasAnyFilter
                  ? Icons.search_off_rounded
                  : Icons.inventory_2_rounded,
              emptyTitle: filter.hasAnyFilter
                  ? 'Barang tidak ditemukan'
                  : 'Belum ada barang tersedia',
              emptySubtitle: filter.hasAnyFilter
                  ? 'Coba ubah kata kunci atau reset filter pencarianmu.'
                  : 'Barang preloved dan barter yang diunggah pengguna akan tampil di sini.',
              loadingBuilder: (_) => const _ExploreGridSkeleton(),
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: provider.loadItems,
                child: GridView.builder(
                  padding: AppSpacing.pagePadding,
                  physics: const AlwaysScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: AppSpacing.md,
                    mainAxisSpacing: AppSpacing.md,
                    childAspectRatio: 0.68,
                  ),
                  itemCount: provider.items.length,
                  itemBuilder: (context, index) {
                    final item = provider.items[index];
                    return SwaraProductCard(
                      itemId: item.id,
                      title: item.title,
                      estimatedValue: item.estimatedValue,
                      primaryMode: item.primaryMode,
                      locationLabel: item.displayLocation,
                      surveyScore: item.surveyScore,
                      imageUrl: item.primaryPhotoUrl,
                      onTap: () => _openItemDetail(item),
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

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.activeCount, required this.onPressed});

  final int activeCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final hasActive = activeCount > 0;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        SwaraPressable(
          onTap: onPressed,
          borderRadius: AppSpacing.inputRadius,
          child: AnimatedContainer(
            duration: AppSpacing.animNormal,
            curve: AppSpacing.animCurve,
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: hasActive ? AppColors.primarySoft : AppColors.surface,
              borderRadius: AppSpacing.inputRadius,
              border: Border.all(
                color: hasActive ? AppColors.primary : AppColors.border,
                width: 1,
              ),
            ),
            child: Icon(
              Icons.tune_rounded,
              size: 20,
              color: hasActive ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ),
        if (hasActive)
          Positioned(
            top: -4,
            right: -4,
            child: Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$activeCount',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.surface,
                  fontSize: 10,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ActiveFilterSummary extends StatelessWidget {
  const _ActiveFilterSummary({required this.filter, required this.onReset});

  final ExploreFilter filter;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final badges = <Widget>[];

    if (filter.transactionMode != null) {
      badges.add(
        SwaraBadge(
          label: BusinessRules.transactionModeLabel(filter.transactionMode!),
          tone: SwaraBadgeTone.accent,
        ),
      );
    }

    if (filter.minPrice != null || filter.maxPrice != null) {
      final minLabel = filter.minPrice != null
          ? CurrencyFormatter.formatRupiah(filter.minPrice!)
          : 'Rp 0';
      final maxLabel = filter.maxPrice != null
          ? CurrencyFormatter.formatRupiah(filter.maxPrice!)
          : 'Maks';
      badges.add(
        SwaraBadge(
          label: '$minLabel - $maxLabel',
          tone: SwaraBadgeTone.primary,
        ),
      );
    }

    if (filter.cityQuery.trim().isNotEmpty) {
      badges.add(
        SwaraBadge(
          label: filter.cityQuery.trim(),
          icon: Icons.location_on_rounded,
          tone: SwaraBadgeTone.neutral,
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: badges.isNotEmpty
              ? Wrap(
                  spacing: AppSpacing.xs + 2,
                  runSpacing: AppSpacing.xs,
                  children: badges,
                )
              : Text(
                  'Filter aktif diterapkan',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
        ),
        TextButton(
          onPressed: onReset,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Reset'),
        ),
      ],
    );
  }
}

/// Skeleton grid 2 kolom saat loading sesuai warna `#ECEEEB` (`AppColors.skeleton`).
class _ExploreGridSkeleton extends StatelessWidget {
  const _ExploreGridSkeleton();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: AppSpacing.pagePadding,
      itemCount: 6,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSpacing.md,
        mainAxisSpacing: AppSpacing.md,
        childAspectRatio: 0.68,
      ),
      itemBuilder: (_, _) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppSpacing.cardRadius,
          border: Border.all(color: AppColors.border, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Container(color: AppColors.skeleton),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 14,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.skeleton,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    height: 14,
                    width: 90,
                    decoration: BoxDecoration(
                      color: AppColors.skeleton,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    height: 20,
                    width: 64,
                    decoration: BoxDecoration(
                      color: AppColors.skeleton,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    height: 12,
                    width: 110,
                    decoration: BoxDecoration(
                      color: AppColors.skeleton,
                      borderRadius: BorderRadius.circular(6),
                    ),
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
