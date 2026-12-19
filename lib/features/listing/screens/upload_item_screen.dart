import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/widgets/swara_button.dart';
import 'package:swara/core/widgets/swara_card.dart';
import 'package:swara/core/widgets/swara_text_field.dart';
import 'package:swara/features/listing/models/survey_schema.dart';
import 'package:swara/features/listing/providers/listing_provider.dart';

/// Halaman Upload Barang + Validation Survey Dinamis (T10).
class UploadItemScreen extends StatefulWidget {
  const UploadItemScreen({super.key});

  @override
  State<UploadItemScreen> createState() => _UploadItemScreenState();
}

class _UploadItemScreenState extends State<UploadItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _valueController = TextEditingController();
  final _weightController = TextEditingController(text: '1.0');
  final _minusController = TextEditingController();
  final _cityController = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  final List<XFile> _photos = [];

  String _selectedCategory = 'fashion';
  final Set<String> _selectedModes = {'barter'};
  bool _isBulky = false;
  final Map<String, bool> _surveyAnswers = {};
  double? _lat;
  double? _lng;
  bool _isGettingLocation = false;

  @override
  void initState() {
    super.initState();
    _initSurveyAnswers();
    _restoreDraft();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _valueController.dispose();
    _weightController.dispose();
    _minusController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  void _initSurveyAnswers() {
    _surveyAnswers.clear();
    for (final q in SurveySchema.questionsFor(_selectedCategory)) {
      _surveyAnswers[q.id] = false;
    }
  }

  Future<void> _restoreDraft() async {
    final draft = await context.read<ListingProvider>().loadDraft();
    if (draft == null || !mounted) return;

    setState(() {
      _titleController.text = draft['title']?.toString() ?? '';
      _descController.text = draft['description']?.toString() ?? '';
      _valueController.text = draft['estimated_value']?.toString() ?? '';
      _weightController.text = draft['weight_kg']?.toString() ?? '1.0';
      _minusController.text = draft['minus_note']?.toString() ?? '';
      _cityController.text = draft['city_label']?.toString() ?? '';
      _selectedCategory = draft['category']?.toString() ?? 'fashion';
      _isBulky = draft['is_bulky'] == true;
      _lat = (draft['lat'] as num?)?.toDouble();
      _lng = (draft['lng'] as num?)?.toDouble();
      final savedModes = draft['transaction_modes'];
      if (savedModes is List && savedModes.isNotEmpty) {
        _selectedModes
          ..clear()
          ..addAll(savedModes.map((e) => e.toString()));
      }
      _initSurveyAnswers();
      final savedAnswers = draft['survey_answers'] as Map<String, dynamic>?;
      if (savedAnswers != null) {
        for (final entry in savedAnswers.entries) {
          _surveyAnswers[entry.key] = entry.value == true;
        }
      }
    });
  }

  Future<void> _saveDraft() async {
    await context.read<ListingProvider>().saveDraft({
      'title': _titleController.text,
      'description': _descController.text,
      'estimated_value': _valueController.text,
      'weight_kg': _weightController.text,
      'minus_note': _minusController.text,
      'city_label': _cityController.text,
      'category': _selectedCategory,
      'transaction_modes': _selectedModes.toList(),
      'is_bulky': _isBulky,
      'lat': _lat,
      'lng': _lng,
      'survey_answers': _surveyAnswers,
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Draft barang berhasil disimpan secara lokal.'),
      ),
    );
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 80);
      if (picked != null && mounted) {
        setState(() => _photos.add(picked));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              source == ImageSource.camera
                  ? 'Gagal membuka kamera. Pastikan izin kamera aktif di Pengaturan.'
                  : 'Gagal membuka galeri foto. Periksa izin penyimpanan.',
            ),
          ),
        );
      }
    }
  }

  int? _parseEstimatedValue(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    return int.tryParse(digits);
  }

  double? _parseWeightKg(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  Future<void> _detectLocation() async {
    setState(() => _isGettingLocation = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Layanan GPS belum aktif. Aktifkan lokasi HP lalu coba lagi.',
              ),
              action: SnackBarAction(
                label: 'Pengaturan',
                onPressed: Geolocator.openLocationSettings,
              ),
            ),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Izin lokasi ditolak permanen. Aktifkan di Pengaturan Aplikasi.',
              ),
              action: SnackBarAction(
                label: 'Buka Pengaturan',
                onPressed: Geolocator.openAppSettings,
              ),
            ),
          );
        }
        return;
      }
      if (permission == LocationPermission.denied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Izin lokasi ditolak. Isi nama kota secara manual.'),
            ),
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _cityController.text.trim().isEmpty
                ? 'Titik GPS berhasil dideteksi. Isi juga nama kota/kecamatan.'
                : 'Titik GPS berhasil diperbarui.',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Gagal mengambil koordinat GPS (waktu habis atau sinyal lemah).',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGettingLocation = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambahkan minimal 1 foto barang.')),
      );
      return;
    }
    if (_selectedModes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih minimal 1 mode transaksi.')),
      );
      return;
    }

    final provider = context.read<ListingProvider>();
    final success = await provider.submitItem(
      title: _titleController.text,
      description: _descController.text,
      category: _selectedCategory,
      transactionModes: _selectedModes.toList(),
      estimatedValue: _parseEstimatedValue(_valueController.text) ?? 0,
      weightKg: _parseWeightKg(_weightController.text) ?? 1.0,
      isBulky: _isBulky,
      surveyAnswers: Map<String, bool>.from(_surveyAnswers),
      minusNote: _minusController.text,
      photos: _photos,
      cityLabel: _cityController.text,
      lat: _lat,
      lng: _lng,
    );

    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Barang berhasil diunggah ke etalase!')),
      );
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Gagal mengunggah barang.'),
        ),
      );
    }
  }

  Widget _buildSectionHeader(IconData icon, String title, TextTheme textTheme) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: AppSpacing.sm),
        Text(title, style: textTheme.titleMedium),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isSubmitting = context.watch<ListingProvider>().isSubmitting;
    final weightVal = _parseWeightKg(_weightController.text) ?? 1.0;
    final logistics = SurveySchema.determineLogistics(
      weightKg: weightVal,
      isBulky: _isBulky,
    );
    final questions = SurveySchema.questionsFor(_selectedCategory);
    final surveyScore = SurveySchema.calculateScore(
      _selectedCategory,
      _surveyAnswers,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Unggah Barang'),
        actions: [
          TextButton.icon(
            onPressed: _saveDraft,
            icon: const Icon(Icons.save_rounded, size: 18),
            label: const Text('Simpan Draft'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            // Bagian 1: Foto & Info Dasar
            SwaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionHeader(
                    Icons.photo_camera_rounded,
                    'Foto & Info Barang',
                    textTheme,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_photos.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: AppSpacing.inputRadius,
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.add_photo_alternate_rounded,
                            size: 36,
                            color: AppColors.primary,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Tambahkan foto asli barang Anda',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    )
                  else
                    SizedBox(
                      height: 92,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _photos.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: AppSpacing.inputRadius,
                                child: Image.file(
                                  File(_photos[index].path),
                                  width: 92,
                                  height: 92,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: InkWell(
                                  onTap: () =>
                                      setState(() => _photos.removeAt(index)),
                                  child: CircleAvatar(
                                    radius: 12,
                                    backgroundColor: AppColors.error,
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 14,
                                      color: AppColors.surface,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_rounded, size: 18),
                          label: const Text('Kamera'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.gallery),
                          icon: const Icon(
                            Icons.photo_library_rounded,
                            size: 18,
                          ),
                          label: const Text('Galeri'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SwaraTextField(
                    label: 'Judul Barang',
                    controller: _titleController,
                    hintText: 'Contoh: Jaket Denim Oversize M',
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Judul barang wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SwaraTextField(
                    label: 'Deskripsi Singkat',
                    controller: _descController,
                    maxLines: 3,
                    hintText: 'Jelaskan ukuran, merek, atau alasan tukar',
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Deskripsi wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Kategori', style: textTheme.labelMedium),
                  const SizedBox(height: AppSpacing.xs),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCategory,
                    items: SurveySchema.supportedCategories
                        .map(
                          (cat) => DropdownMenuItem(
                            value: cat,
                            child: Text(BusinessRules.categoryLabel(cat)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val == null) return;
                      setState(() {
                        _selectedCategory = val;
                        _initSurveyAnswers();
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Mode Transaksi', style: textTheme.labelMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: ['barter', 'tukar_tambah', 'beli'].map((mode) {
                      final selected = _selectedModes.contains(mode);
                      return FilterChip(
                        label: Text(BusinessRules.transactionModeLabel(mode)),
                        selected: selected,
                        onSelected: (val) {
                          setState(() {
                            if (val) {
                              _selectedModes.add(mode);
                            } else {
                              _selectedModes.remove(mode);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Bagian 2: Nilai, Logistik & Lokasi
            SwaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionHeader(
                    Icons.local_shipping_rounded,
                    'Nilai, Logistik & Lokasi',
                    textTheme,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: SwaraTextField(
                          label: 'Estimasi Nilai (Rp)',
                          controller: _valueController,
                          keyboardType: TextInputType.number,
                          hintText: '150000',
                          validator: (v) {
                            final parsed = _parseEstimatedValue(v ?? '');
                            if (parsed == null || parsed <= 0) {
                              return 'Masukkan nominal valid';
                            }
                            if (parsed > 2000000000) {
                              return 'Nominal terlalu besar';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: SwaraTextField(
                          label: 'Berat (kg)',
                          controller: _weightController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          validator: (v) {
                            final parsed = _parseWeightKg(v ?? '');
                            if (parsed == null || parsed <= 0) {
                              return 'Berat tidak valid';
                            }
                            if (parsed > 9999.99) {
                              return 'Berat maks. 9999 kg';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Barang berukuran besar / sulit dipaketkan',
                    ),
                    value: _isBulky,
                    onChanged: (val) => setState(() => _isBulky = val ?? false),
                  ),
                  AnimatedContainer(
                    duration: AppSpacing.animNormal,
                    curve: AppSpacing.animCurve,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: logistics == 'cod'
                          ? AppColors.accentSoft
                          : AppColors.primarySoft,
                      borderRadius: AppSpacing.inputRadius,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          logistics == 'cod'
                              ? Icons.handshake_rounded
                              : Icons.verified_user_rounded,
                          color: logistics == 'cod'
                              ? AppColors.accent
                              : AppColors.primary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            logistics == 'cod'
                                ? 'Logistik otomatis: COD Lokal (tanpa Escrow)'
                                : 'Logistik otomatis: Ekspedisi + Escrow',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: SwaraTextField(
                          label: 'Kota / Kecamatan',
                          controller: _cityController,
                          hintText: 'Contoh: Singaraja, Buleleng',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Lokasi kota wajib diisi'
                              : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.lg),
                        child: IconButton.filledTonal(
                          tooltip: 'Deteksi titik lokasi GPS',
                          onPressed:
                              _isGettingLocation ? null : _detectLocation,
                          icon: _isGettingLocation
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.my_location_rounded),
                        ),
                      ),
                    ],
                  ),
                  if (_lat != null && _lng != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Titik GPS: ${_lat!.toStringAsFixed(4)}, ${_lng!.toStringAsFixed(4)}',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Ketuk ikon GPS agar barang juga tampil pada Peta Explore.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Bagian 3: Validation Survey Dinamis
            SwaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: _buildSectionHeader(
                          Icons.fact_check_rounded,
                          'Survey (${BusinessRules.categoryLabel(_selectedCategory)})',
                          textTheme,
                        ),
                      ),
                      Text(
                        '$surveyScore%',
                        style: textTheme.titleMedium?.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ClipRRect(
                    borderRadius: AppSpacing.pillRadius,
                    child: LinearProgressIndicator(
                      value: surveyScore / 100,
                      minHeight: 6,
                      backgroundColor: AppColors.primarySoft,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...questions.map(
                    (q) => CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(q.question, style: textTheme.bodyMedium),
                      value: _surveyAnswers[q.id] ?? false,
                      onChanged: (val) {
                        setState(() => _surveyAnswers[q.id] = val ?? false);
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SwaraTextField(
                    label: 'Catatan Minus / Kekurangan Jujur',
                    controller: _minusController,
                    maxLines: 2,
                    hintText: 'Tulis "Tidak ada" jika kondisi mulus',
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Catatan minus wajib diisi'
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SwaraButton(
              label: 'Unggah Barang',
              icon: Icons.cloud_upload_rounded,
              isLoading: isSubmitting,
              onPressed: _submit,
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
  }
}
