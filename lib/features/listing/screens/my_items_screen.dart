import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/widgets/swara_button.dart';
import 'package:swara/core/widgets/swara_card.dart';
import 'package:swara/core/widgets/swara_text_field.dart';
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

  Future<void> _openUpload() async {
    final uploaded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const UploadItemScreen()),
    );
    if (uploaded == true && mounted) {
      context.read<ListingProvider>().loadMyItems();
    }
  }

  Future<void> _showEditDialog(ItemModel item) async {
    final titleCtrl = TextEditingController(text: item.title);
    final valueCtrl = TextEditingController(
      text: item.estimatedValue.toString(),
    );
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah Barang'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwaraTextField(
                label: 'Judul Barang',
                controller: titleCtrl,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Judul wajib diisi'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              SwaraTextField(
                label: 'Estimasi Nilai (Rp)',
                controller: valueCtrl,
                keyboardType: TextInputType.number,
                validator: (v) {
                  final val = int.tryParse(v?.trim() ?? '');
                  if (val == null || val <= 0) return 'Nominal tidak valid';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      final ok = await context.read<ListingProvider>().updateMyItem(item, {
        'title': titleCtrl.text.trim(),
        'estimated_value': int.parse(valueCtrl.text.trim()),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok ? 'Barang berhasil diperbarui.' : 'Gagal memperbarui barang.',
            ),
          ),
        );
      }
    }

    titleCtrl.dispose();
    valueCtrl.dispose();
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
      final ok = await context.read<ListingProvider>().deleteMyItem(item);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok ? 'Barang berhasil dihapus.' : 'Gagal menghapus barang.',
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
        return AppColors.textSecondary;
      default:
        return AppColors.success;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'reserved':
        return 'Reserved (Terkunci)';
      case 'completed':
        return 'Selesai';
      default:
        return 'Tersedia';
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ListingProvider>();
    final textTheme = Theme.of(context).textTheme;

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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.inventory_2_rounded,
                      size: 48,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Belum ada barang di etalase Anda.',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SwaraButton(
                      label: 'Unggah Barang Pertama',
                      icon: Icons.add_rounded,
                      isFullWidth: false,
                      onPressed: _openUpload,
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => provider.loadMyItems(),
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: provider.myItems.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final item = provider.myItems[index];
                final isLocked = item.status == 'reserved';

                return SwaraCard(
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
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            _statusLabel(item.status),
                            style: textTheme.labelSmall?.copyWith(
                              color: _statusColor(item.status),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${BusinessRules.categoryLabel(item.category)} • Rp ${item.estimatedValue}',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed:
                                isLocked ? null : () => _showEditDialog(item),
                            icon: const Icon(Icons.edit_rounded, size: 18),
                            label: const Text('Ubah'),
                          ),
                          TextButton.icon(
                            onPressed:
                                isLocked ? null : () => _confirmDelete(item),
                            icon: const Icon(Icons.delete_rounded, size: 18),
                            label: const Text('Hapus'),
                          ),
                        ],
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
