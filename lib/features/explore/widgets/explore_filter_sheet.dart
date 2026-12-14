import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/explore/models/explore_filter.dart';

/// BottomSheet Filter Biasa untuk menyaring barang berdasarkan
/// mode transaksi, rentang estimasi harga, dan lokasi (kota/kecamatan).
class ExploreFilterSheet extends StatefulWidget {
  const ExploreFilterSheet({super.key, required this.initialFilter});

  final ExploreFilter initialFilter;

  @override
  State<ExploreFilterSheet> createState() => _ExploreFilterSheetState();
}

class _ExploreFilterSheetState extends State<ExploreFilterSheet> {
  static const List<String?> _modeOptions = [
    null,
    'barter',
    'tukar_tambah',
    'beli',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _minPriceController;
  late final TextEditingController _maxPriceController;
  late final TextEditingController _cityController;
  String? _selectedMode;

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.initialFilter.transactionMode;
    _minPriceController = TextEditingController(
      text: widget.initialFilter.minPrice?.toString() ?? '',
    );
    _maxPriceController = TextEditingController(
      text: widget.initialFilter.maxPrice?.toString() ?? '',
    );
    _cityController = TextEditingController(
      text: widget.initialFilter.cityQuery,
    );
  }

  @override
  void dispose() {
    _minPriceController.dispose();
    _maxPriceController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  int? _parsePrice(String raw) {
    final cleaned = raw.trim().replaceAll('.', '').replaceAll(',', '');
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  void _handleReset() {
    setState(() {
      _selectedMode = null;
      _minPriceController.clear();
      _maxPriceController.clear();
      _cityController.clear();
    });
  }

  void _handleApply() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final minPrice = _parsePrice(_minPriceController.text);
    final maxPrice = _parsePrice(_maxPriceController.text);

    final updated = widget.initialFilter.copyWith(
      transactionMode: _selectedMode,
      clearTransactionMode: _selectedMode == null,
      minPrice: minPrice,
      clearMinPrice: minPrice == null,
      maxPrice: maxPrice,
      clearMaxPrice: maxPrice == null,
      cityQuery: _cityController.text.trim(),
    );

    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.rCard),
        ),
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: AppSpacing.pillRadius,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Filter Barang', style: textTheme.titleLarge),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // 1. Mode Transaksi
              Text('Mode Transaksi', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: _modeOptions.map((mode) {
                  final label = mode == null
                      ? 'Semua Mode'
                      : BusinessRules.transactionModeLabel(mode);
                  return ChoiceChip(
                    label: Text(label),
                    selected: _selectedMode == mode,
                    onSelected: (_) => setState(() => _selectedMode = mode),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),

              // 2. Rentang Estimasi Harga
              Text('Rentang Estimasi Nilai (Rp)', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SwaraTextField(
                      label: 'Harga Minimum',
                      controller: _minPriceController,
                      hintText: 'Contoh: 50000',
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        final raw = value?.trim() ?? '';
                        if (raw.isEmpty) return null;
                        final parsed = _parsePrice(raw);
                        if (parsed == null || parsed < 0) {
                          return 'Masukkan angka valid';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: SwaraTextField(
                      label: 'Harga Maksimum',
                      controller: _maxPriceController,
                      hintText: 'Contoh: 500000',
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        final raw = value?.trim() ?? '';
                        if (raw.isEmpty) return null;
                        final maxVal = _parsePrice(raw);
                        if (maxVal == null || maxVal < 0) {
                          return 'Masukkan angka valid';
                        }
                        final minVal = _parsePrice(_minPriceController.text);
                        if (minVal != null && maxVal < minVal) {
                          return 'Harus >= harga min';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // 3. Lokasi (Kota / Kecamatan)
              SwaraTextField(
                label: 'Lokasi (Kota / Kecamatan)',
                controller: _cityController,
                hintText: 'Contoh: Singaraja, Buleleng',
                prefixIcon: Icons.location_on_rounded,
                validator: (value) {
                  final raw = value?.trim() ?? '';
                  if (raw.length > 60) {
                    return 'Nama lokasi maksimal 60 karakter';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.xl),

              // Tombol Reset & CTA Utama (1 tombol primary menonjol)
              Row(
                children: [
                  Expanded(
                    child: SwaraButton(
                      label: 'Reset',
                      variant: SwaraButtonVariant.secondary,
                      onPressed: _handleReset,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: SwaraButton(
                      label: 'Terapkan Filter',
                      icon: Icons.check_rounded,
                      onPressed: _handleApply,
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
