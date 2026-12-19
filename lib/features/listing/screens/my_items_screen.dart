import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/widgets/swara_button.dart';
import 'package:swara/core/widgets/swara_card.dart';
import 'package:swara/core/widgets/swara_text_field.dart';
import 'package:swara/features/explore/providers/explore_provider.dart';
import 'package:swara/features/listing/models/item_model.dart';
import 'package:swara/features/listing/providers/listing_provider.dart';
import 'package:swara/features/listing/screens/upload_item_screen.dart';

/// Halaman Etalase Barang Saya (T11).
class MyItemsScreen extends StatefulWidget {
  const MyItemsScreen({super.key});

  @override
  State<MyItemsScreen> createState() => _MyItemsScreenState();
}

class _MyItemsScreenState extends State<MyItemsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ListingProvider>().loadMyItems();
      }
    });
  }

  void _refreshExploreSilently() {
    try {
      context.read<ExploreProvider>().loadItems();
    } on ProviderNotFoundException {
      // Abaikan jika MyItemsScreen dirender tanpa ExploreProvider.
    }
  }

  Future<void> _openUpload() async {
    final uploaded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const UploadItemScreen()),
    );
    if (uploaded == true && mounted) {
      await context.read<ListingProvider>().loadMyItems();
      if (mounted) _refreshExploreSilently();
    }
  }

  Future<void> _showEditDialog(ItemModel item) async {
    final result = await showDialog<({String title, int estimatedValue})>(
      context: context,
      builder: (_) => _EditItemDialog(
        initialTitle: item.title,
        initialValue: item.estimatedValue,
      ),
    );

    if (result != null && mounted) {
      final provider = context.read<ListingProvider>();
      final ok = await provider.updateMyItem(item, {
        'title': result.title,
        'estimated_value': result.estimatedValue,
      });
      if (mounted) {
        if (ok) _refreshExploreSilently();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Barang berhasil diperbarui.'
                  : (provider.errorMessage ?? 'Gagal memperbarui barang.'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete(ItemModel item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Barang?'),
        content: Text('Barang "${item.title}" akan dihapus dari etalase.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final provider = context.read<ListingProvider>();
      final ok = await provider.deleteMyItem(item);
      if (mounted) {
        if (ok) _refreshExploreSilently();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Barang berhasil dihapus.'
                  : (provider.errorMessage ?? 'Gagal menghapus barang.'),
            ),
          ),
        );
      }
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'reserved':
        return AppColors.warning;
      case 'completed':
        return AppColors.primary;
      case 'hidden':
        return AppColors.error;
      default:
        return AppColors.success;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'reserved':
        return 'Reserved';
      case 'completed':
        return 'Terjual';
      case 'hidden':
        return 'Dinonaktifkan';
      default:
        return 'Tersedia';
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ListingProvider>();
    final textTheme = Theme.of(context).textTheme;
    final totalCount = provider.myItems.length;
    final reservedCount =
        provider.myItems.where((e) => e.status == 'reserved').length;
    final completedCount =
        provider.myItems.where((e) => e.status == 'completed').length;

    return Scaffold(
      appBar: AppBar(title: const Text('Etalase Barang Saya')),
      body: Builder(
        builder: (context) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.errorMessage != null && provider.myItems.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.wifi_off_rounded,
                      size: 48,
                      color: AppColors.error,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      provider.errorMessage!,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SwaraButton(
                      label: 'Coba Lagi',
                      isFullWidth: false,
                      onPressed: () => provider.loadMyItems(),
                    ),
                  ],
                ),
              ),
            );
          }

          if (provider.myItems.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: SwaraCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.inventory_2_rounded,
                        size: 52,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Etalase Anda Masih Kosong',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Unggah barang preloved Anda untuk mulai barter, tukar tambah, atau jual.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      SwaraButton(
                        label: 'Unggah Barang Pertama',
                        icon: Icons.add_rounded,
                        isFullWidth: false,
                        onPressed: _openUpload,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => provider.loadMyItems(),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: provider.myItems.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return SwaraCard(
                    backgroundColor: AppColors.primarySoft,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _SummaryStat(
                          label: 'Total Barang',
                          value: '$totalCount',
                          textTheme: textTheme,
                        ),
                        _SummaryStat(
                          label: 'Reserved',
                          value: '$reservedCount',
                          textTheme: textTheme,
                        ),
                        _SummaryStat(
                          label: 'Terjual',
                          value: '$completedCount',
                          textTheme: textTheme,
                        ),
                      ],
                    ),
                  );
                }

                final item = provider.myItems[index - 1];
                final isLocked = item.status != 'available';

                return SwaraCard(
                  onTap: () async {
                    await Navigator.of(context).pushNamed(
                      AppRoutes.itemDetail,
                      arguments: item,
                    );
                    if (mounted) {
                      await provider.loadMyItems();
                    }
                  },
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Hero(
                        tag: 'item-${item.id}',
                        child: ClipRRect(
                          borderRadius: AppSpacing.inputRadius,
                          child: item.photoUrls.isNotEmpty
                              ? Image.network(
                                  item.photoUrls.first,
                                  width: 72,
                                  height: 72,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      _PhotoPlaceholder(),
                                )
                              : _PhotoPlaceholder(),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: textTheme.titleMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _statusColor(item.status)
                                        .withValues(alpha: 0.12),
                                    borderRadius: AppSpacing.pillRadius,
                                  ),
                                  child: Text(
                                    _statusLabel(item.status),
                                    style: textTheme.labelSmall?.copyWith(
                                      color: _statusColor(item.status),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '${BusinessRules.categoryLabel(item.category)} • Rp ${item.estimatedValue}',
                              style: textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Skor Survey ${item.surveyScore}% • ${item.logisticsType.toUpperCase()}',
                              style: textTheme.labelSmall,
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  onPressed: isLocked
                                      ? null
                                      : () => _showEditDialog(item),
                                  icon: const Icon(
                                    Icons.edit_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Ubah'),
                                ),
                                TextButton.icon(
                                  onPressed: isLocked
                                      ? null
                                      : () => _confirmDelete(item),
                                  icon: const Icon(
                                    Icons.delete_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Hapus'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openUpload,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Unggah'),
      ),
    );
  }
}

class _EditItemDialog extends StatefulWidget {
  const _EditItemDialog({
    required this.initialTitle,
    required this.initialValue,
  });

  final String initialTitle;
  final int initialValue;

  @override
  State<_EditItemDialog> createState() => _EditItemDialogState();
}

class _EditItemDialogState extends State<_EditItemDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _valueCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
    _valueCtrl = TextEditingController(text: widget.initialValue.toString());
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _valueCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah Barang'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwaraTextField(
              label: 'Judul Barang',
              controller: _titleCtrl,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Judul wajib diisi'
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            SwaraTextField(
              label: 'Estimasi Nilai (Rp)',
              controller: _valueCtrl,
              keyboardType: TextInputType.number,
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                final val = int.tryParse(digits);
                if (val == null || val <= 0) return 'Nominal tidak valid';
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              final digits = _valueCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
              Navigator.of(context).pop((
                title: _titleCtrl.text.trim(),
                estimatedValue: int.parse(digits),
              ));
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
    required this.label,
    required this.value,
    required this.textTheme,
  });

  final String label;
  final String value;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: textTheme.titleLarge?.copyWith(color: AppColors.primary),
        ),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 72,
      color: AppColors.primarySoft,
      child: Icon(Icons.image_rounded, color: AppColors.primary),
    );
  }
}
