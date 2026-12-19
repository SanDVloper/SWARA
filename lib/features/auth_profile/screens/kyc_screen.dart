import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/auth_profile/models/user_profile.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';

/// Halaman Verifikasi Identitas (KYC) SWARA.
///
/// Otomatis menyesuaikan jenis dokumen wajib dari usia akun:
/// - `< 17 tahun`: Kartu Pelajar / KIA (batas transaksi maks. Rp 500.000)
/// - `>= 17 tahun`: KTP (tanpa batas nominal transaksi)
class KycScreen extends StatefulWidget {
  const KycScreen({super.key});

  @override
  State<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends State<KycScreen> {
  final _formKey = GlobalKey<FormState>();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _imagePicker = ImagePicker();

  Uint8List? _selectedImageBytes;
  String? _selectedFileName;
  String? _imageValidationError;
  String? _existingDocPreviewUrl;
  bool _isLoadingPreview = false;

  static final _phoneRegex = RegExp(r'^[0-9]{10,15}$');

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    if (user != null) {
      _addressController.text = user.fullAddress ?? '';
      _phoneController.text = user.phone ?? '';
      if (user.kycDocUrl != null && user.kycDocUrl!.isNotEmpty) {
        _loadExistingDocumentPreview();
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      await auth.refreshProfile();
      if (!mounted) return;
      final fresh = auth.currentUser;
      if (fresh != null) {
        if (_addressController.text.isEmpty && fresh.fullAddress != null) {
          _addressController.text = fresh.fullAddress!;
        }
        if (_phoneController.text.isEmpty && fresh.phone != null) {
          _phoneController.text = fresh.phone!;
        }
        if (fresh.kycDocUrl != null &&
            fresh.kycDocUrl!.isNotEmpty &&
            _existingDocPreviewUrl == null) {
          await _loadExistingDocumentPreview();
        }
      }
    });
  }

  @override
  void dispose() {
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadExistingDocumentPreview() async {
    setState(() => _isLoadingPreview = true);
    final url = await context.read<AuthProvider>().getKycDocumentPreviewUrl();
    if (!mounted) return;
    setState(() {
      _existingDocPreviewUrl = url;
      _isLoadingPreview = false;
    });
  }

  Future<void> _pickDocument(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedImageBytes = bytes;
        _selectedFileName = picked.name;
        _imageValidationError = null;
      });
      context.read<AuthProvider>().clearMessages();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _imageValidationError =
            'Gagal membuka kamera atau galeri. Pastikan izin perangkat sudah diberikan.';
      });
    }
  }

  Future<void> _handleSubmit() async {
    FocusScope.of(context).unfocus();
    final isFormValid = _formKey.currentState?.validate() ?? false;

    if (_selectedImageBytes == null) {
      setState(() {
        _imageValidationError = 'Foto dokumen KYC wajib dipilih terlebih dahulu.';
      });
      return;
    }
    if (!isFormValid) return;

    final fileName = _selectedFileName ?? 'kyc.jpg';
    final extension =
        fileName.contains('.') ? fileName.split('.').last : 'jpg';

    final auth = context.read<AuthProvider>();
    final success = await auth.submitKyc(
      documentBytes: _selectedImageBytes!,
      fileExtension: extension,
      fullAddress: _addressController.text,
      phone: _phoneController.text,
    );

    if (!mounted || !success) return;
    setState(() {
      _selectedImageBytes = null;
      _selectedFileName = null;
    });
    await _loadExistingDocumentPreview();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi KYC')),
      body: SwaraStateView(
        isLoading: auth.isInitializing,
        isEmpty: user == null,
        emptyIcon: Icons.person_off_rounded,
        emptyTitle: 'Sesi Akun Tidak Ditemukan',
        emptySubtitle: 'Silakan masuk kembali untuk mengakses verifikasi KYC.',
        child: user == null
            ? const SizedBox.shrink()
            : _buildContent(context, textTheme, auth, user),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    TextTheme textTheme,
    AuthProvider auth,
    UserProfile user,
  ) {
    final maxLimit = CurrencyFormatter.formatRupiah(
      BusinessRules.maxUnder17TransactionValue,
    );
    final canUpload =
        user.kycStatus == 'unverified' || user.kycStatus == 'rejected';

    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        // 1. Status KYC saat ini
        _KycStatusCard(user: user),
        const SizedBox(height: AppSpacing.lg),

        // 2. Ketentuan usia & privasi dokumen
        SwaraCard(
          backgroundColor:
              user.isUnder17 ? AppColors.accentSoft : AppColors.primarySoft,
          borderColor:
              user.isUnder17 ? AppColors.accentBorder : AppColors.primaryBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  SwaraBadge(
                    label: user.isUnder17
                        ? 'Usia < 17 Tahun (Pelajar)'
                        : 'Usia ≥ 17 Tahun',
                    icon: user.isUnder17
                        ? Icons.shield_rounded
                        : Icons.verified_user_rounded,
                    tone: user.isUnder17
                        ? SwaraBadgeTone.accent
                        : SwaraBadgeTone.primary,
                  ),
                  SwaraBadge(
                    label: 'Wajib: ${user.requiredKycDocLabel}',
                    icon: Icons.badge_rounded,
                    tone: SwaraBadgeTone.neutral,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                user.isUnder17
                    ? 'Unggah foto Kartu Pelajar atau KIA yang jelas. Akun pelajar memiliki batas estimasi transaksi maksimal $maxLimit.'
                    : 'Unggah foto KTP yang jelas agar akun terverifikasi untuk seluruh transaksi barter, tukar tambah, dan preloved.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Privasi terjaga: file disimpan di bucket privat kyc-docs dan hanya dapat dilihat oleh kamu serta Admin Escrow.',
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Banner error / sukses
        AnimatedSwitcher(
          duration: AppSpacing.animNormal,
          switchInCurve: AppSpacing.animCurve,
          switchOutCurve: AppSpacing.animCurve,
          child: _buildMessageBanner(context, auth),
        ),

        // 3. Form unggah dokumen (tampil untuk unverified / rejected)
        if (canUpload)
          SwaraCard(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Unggah Foto ${user.requiredKycDocLabel}',
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Pastikan nama dan foto pada dokumen terbaca jelas tanpa pantulan cahaya.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Area Pratinjau Foto
                  _DocumentPreviewBox(
                    localBytes: _selectedImageBytes,
                    fileName: _selectedFileName,
                    remoteUrl: _existingDocPreviewUrl,
                    isLoadingRemote: _isLoadingPreview,
                    docLabel: user.requiredKycDocLabel,
                  ),
                  if (_imageValidationError != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _imageValidationError!,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),

                  // Tombol Kamera & Galeri (sekunder)
                  Row(
                    children: [
                      Expanded(
                        child: SwaraButton(
                          label: 'Kamera',
                          icon: Icons.photo_camera_rounded,
                          variant: SwaraButtonVariant.secondary,
                          onPressed: auth.isLoading
                              ? null
                              : () => _pickDocument(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: SwaraButton(
                          label: 'Galeri',
                          icon: Icons.photo_library_rounded,
                          variant: SwaraButtonVariant.secondary,
                          onPressed: auth.isLoading
                              ? null
                              : () => _pickDocument(ImageSource.gallery),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  SwaraTextField(
                    label: 'Alamat Lengkap (Privat)',
                    controller: _addressController,
                    hintText: 'Contoh: Jl. Udayana No. 11, Singaraja',
                    maxLines: 2,
                    prefixIcon: Icons.home_rounded,
                    validator: (value) {
                      final trimmed = value?.trim() ?? '';
                      if (trimmed.isEmpty) {
                        return 'Alamat lengkap wajib diisi untuk verifikasi KYC.';
                      }
                      if (trimmed.length < 10) {
                        return 'Masukkan alamat lengkap minimal 10 karakter.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),

                  SwaraTextField(
                    label: 'Nomor HP Aktif (Privat)',
                    controller: _phoneController,
                    hintText: 'Contoh: 081234567890',
                    keyboardType: TextInputType.phone,
                    prefixIcon: Icons.phone_rounded,
                    validator: (value) {
                      final trimmed = value?.trim() ?? '';
                      if (trimmed.isEmpty) {
                        return 'Nomor HP wajib diisi untuk verifikasi KYC.';
                      }
                      if (!_phoneRegex.hasMatch(trimmed)) {
                        return 'Nomor HP harus 10–15 digit angka tanpa spasi.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // 1 CTA utama di layar
                  SwaraButton(
                    label: user.kycStatus == 'rejected'
                        ? 'Kirim Ulang Verifikasi KYC'
                        : 'Kirim Verifikasi KYC',
                    icon: Icons.upload_file_rounded,
                    isLoading: auth.isLoading,
                    onPressed: _handleSubmit,
                  ),
                ],
              ),
            ),
          )
        else
          // 4. Pratinjau dokumen terkirim saat status pending atau verified
          SwaraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Dokumen ${user.requiredKycDocLabel} Tersimpan',
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  user.isKycVerified
                      ? 'Identitas kamu telah disetujui oleh Admin Escrow SWARA.'
                      : 'Dokumen sudah diterima di penyimpanan privat dan sedang dalam antrean tinjauan Admin Escrow.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                _DocumentPreviewBox(
                  localBytes: _selectedImageBytes,
                  fileName: _selectedFileName,
                  remoteUrl: _existingDocPreviewUrl,
                  isLoadingRemote: _isLoadingPreview,
                  docLabel: user.requiredKycDocLabel,
                ),
                const SizedBox(height: AppSpacing.lg),
                SwaraButton(
                  label: 'Perbarui Status KYC',
                  icon: Icons.refresh_rounded,
                  variant: SwaraButtonVariant.secondary,
                  isLoading: auth.isLoading,
                  onPressed: () async {
                    await auth.refreshProfile();
                    if (mounted) await _loadExistingDocumentPreview();
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildMessageBanner(BuildContext context, AuthProvider auth) {
    if (auth.errorMessage != null && auth.errorMessage!.isNotEmpty) {
      return Padding(
        key: const ValueKey('kyc-error'),
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: SwaraCard(
          backgroundColor: AppColors.errorSoft,
          borderColor: AppColors.errorBorder,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppColors.error,
                size: 18,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  auth.errorMessage!,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.error),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (auth.infoMessage != null && auth.infoMessage!.isNotEmpty) {
      return Padding(
        key: const ValueKey('kyc-info'),
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: SwaraCard(
          backgroundColor: AppColors.successSoft,
          borderColor: AppColors.successBorder,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              const Icon(
                Icons.check_circle_outline_rounded,
                color: AppColors.success,
                size: 18,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  auth.infoMessage!,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.success),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink(key: ValueKey('kyc-idle'));
  }
}

class _KycStatusCard extends StatelessWidget {
  const _KycStatusCard({required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final (title, subtitle, badgeLabel, tone, icon) = switch (user.kycStatus) {
      'verified' => (
          'Identitas Terverifikasi',
          'Akunmu sudah terverifikasi dan siap digunakan untuk seluruh transaksi SWARA.',
          'Terverifikasi',
          SwaraBadgeTone.success,
          Icons.verified_rounded,
        ),
      'pending' => (
          'Menunggu Verifikasi Admin',
          'Dokumenmu sudah terkirim dan sedang diperiksa oleh Admin Escrow.',
          'Menunggu Review',
          SwaraBadgeTone.primary,
          Icons.hourglass_top_rounded,
        ),
      'rejected' => (
          'Verifikasi Perlu Diperbaiki',
          'Dokumen sebelumnya ditolak. Unggah ulang foto yang lebih jelas dan lengkap.',
          'Ditolak',
          SwaraBadgeTone.error,
          Icons.report_problem_rounded,
        ),
      _ => (
          'Belum Terverifikasi',
          'Lengkapi verifikasi KYC agar calon penukar lebih percaya saat bertransaksi.',
          'Belum Verifikasi',
          SwaraBadgeTone.warning,
          Icons.shield_rounded,
        ),
    };

    final iconColor = switch (tone) {
      SwaraBadgeTone.success => AppColors.success,
      SwaraBadgeTone.primary => AppColors.primary,
      SwaraBadgeTone.error => AppColors.error,
      _ => AppColors.warning,
    };

    final iconBg = switch (tone) {
      SwaraBadgeTone.success => AppColors.successSoft,
      SwaraBadgeTone.primary => AppColors.primarySoft,
      SwaraBadgeTone.error => AppColors.errorSoft,
      _ => AppColors.warningSoft,
    };

    return SwaraCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.85, end: 1.0),
            duration: AppSpacing.animEmphasis,
            curve: Curves.easeOutBack,
            builder: (context, scale, child) {
              return Transform.scale(scale: scale, child: child);
            },
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: AppSpacing.inputRadius,
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwaraBadge(label: badgeLabel, tone: tone),
                const SizedBox(height: AppSpacing.xs + 2),
                Text(title, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(subtitle, style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentPreviewBox extends StatelessWidget {
  const _DocumentPreviewBox({
    required this.localBytes,
    required this.fileName,
    required this.remoteUrl,
    required this.isLoadingRemote,
    required this.docLabel,
  });

  final Uint8List? localBytes;
  final String? fileName;
  final String? remoteUrl;
  final bool isLoadingRemote;
  final String docLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget content;
    if (localBytes != null) {
      content = Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(localBytes!, fit: BoxFit.cover),
          if (fileName != null)
            Positioned(
              left: AppSpacing.sm,
              bottom: AppSpacing.sm,
              child: SwaraBadge(
                label: fileName!,
                icon: Icons.check_circle_rounded,
                tone: SwaraBadgeTone.success,
              ),
            ),
        ],
      );
    } else if (isLoadingRemote) {
      content = const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AppColors.primary,
        ),
      );
    } else if (remoteUrl != null && remoteUrl!.isNotEmpty) {
      content = Image.network(
        remoteUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _PlaceholderContent(
          textTheme: textTheme,
          docLabel: docLabel,
          subtitle: 'Dokumen tersimpan aman di server privat.',
        ),
      );
    } else {
      content = _PlaceholderContent(
        textTheme: textTheme,
        docLabel: docLabel,
        subtitle: 'Pilih foto dari Kamera atau Galeri',
      );
    }

    return Container(
      height: 180,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppSpacing.inputRadius,
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: content,
    );
  }
}

class _PlaceholderContent extends StatelessWidget {
  const _PlaceholderContent({
    required this.textTheme,
    required this.docLabel,
    required this.subtitle,
  });

  final TextTheme textTheme;
  final String docLabel;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.badge_rounded,
          size: 36,
          color: AppColors.textSecondary,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('Foto $docLabel', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          subtitle,
          style: textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
