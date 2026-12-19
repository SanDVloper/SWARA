import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/auth_profile/models/user_profile.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';

/// Halaman Profil Pengguna SWARA (Tab ke-4 pada `MainShell`).
///
/// Menampilkan identitas akun, status KYC, kebijakan batas usia `<17`, edit profil,
/// akses Panel Admin (khusus role `admin`), Halaman About Tim, dan tombol Logout.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  String _initials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'SW';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  (String, SwaraBadgeTone) _kycBadgeMeta(String kycStatus) {
    return switch (kycStatus) {
      'verified' => ('KYC Terverifikasi', SwaraBadgeTone.success),
      'pending' => ('KYC Menunggu Review', SwaraBadgeTone.primary),
      'rejected' => ('KYC Ditolak', SwaraBadgeTone.error),
      _ => ('Belum KYC', SwaraBadgeTone.warning),
    };
  }

  Future<void> _showEditProfileSheet(
    BuildContext context,
    UserProfile user,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.rCard),
        ),
      ),
      builder: (_) => _EditProfileBottomSheet(user: user),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Kamu perlu masuk kembali dengan email dan kata sandi untuk mengakses akun SWARA.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.surface,
            ),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (shouldLogout == true && context.mounted) {
      await context.read<AuthProvider>().logout();
    }
  }

  void _openOptionalRoute(
    BuildContext context,
    String routeName,
    String fallbackMessage,
  ) {
    if (AppRoutes.routes.containsKey(routeName)) {
      Navigator.of(context).pushNamed(routeName);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(fallbackMessage)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          IconButton(
            onPressed: auth.isLoading ? null : () => auth.refreshProfile(),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang profil',
          ),
        ],
      ),
      body: SwaraStateView(
        isLoading: auth.isInitializing,
        isEmpty: user == null,
        errorMessage: user == null ? auth.errorMessage : null,
        onRetry: () => auth.refreshProfile(),
        emptyIcon: Icons.person_outline_rounded,
        emptyTitle: 'Belum Ada Sesi Akun',
        emptySubtitle: 'Silakan masuk untuk melihat profil dan status KYC kamu.',
        child: user == null
            ? const SizedBox.shrink()
            : _buildProfileBody(context, textTheme, auth, user),
      ),
    );
  }

  Widget _buildProfileBody(
    BuildContext context,
    TextTheme textTheme,
    AuthProvider auth,
    UserProfile user,
  ) {
    final (kycLabel, kycTone) = _kycBadgeMeta(user.kycStatus);
    final birthDateText = user.birthDate != null
        ? DateFormat('dd/MM/yyyy').format(user.birthDate!)
        : 'Belum diisi';
    final maxLimit = CurrencyFormatter.formatRupiah(
      BusinessRules.maxUnder17TransactionValue,
    );

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => auth.refreshProfile(),
      child: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          // 1. Kartu Identitas Utama
          SwaraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: AppSpacing.cardRadius,
                        border: Border.all(
                          color: AppColors.primaryBorder,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        _initials(user.fullName),
                        style: textTheme.titleLarge?.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.fullName, style: textTheme.titleLarge),
                          if (user.email != null && user.email!.isNotEmpty)
                            Text(user.email!, style: textTheme.bodySmall),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 14,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  user.cityLabel,
                                  style: textTheme.bodySmall,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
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
                      label: kycLabel,
                      icon: Icons.badge_rounded,
                      tone: kycTone,
                    ),
                    SwaraBadge(
                      label: user.isUnder17
                          ? 'Pelajar (<17 th)'
                          : 'Dewasa (≥17 th)',
                      icon: user.isUnder17
                          ? Icons.shield_rounded
                          : Icons.verified_user_rounded,
                      tone: user.isUnder17
                          ? SwaraBadgeTone.accent
                          : SwaraBadgeTone.primary,
                    ),
                    if (user.isAdmin)
                      const SwaraBadge(
                        label: 'Admin Escrow',
                        icon: Icons.admin_panel_settings_rounded,
                        tone: SwaraBadgeTone.primary,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 2. Callout KYC jika belum terverifikasi
          if (!user.isKycVerified) ...[
            SwaraCard(
              backgroundColor: user.kycStatus == 'rejected'
                  ? AppColors.errorSoft
                  : AppColors.primarySoft,
              borderColor: user.kycStatus == 'rejected'
                  ? AppColors.errorBorder
                  : AppColors.primaryBorder,
              onTap: () {
                auth.clearMessages();
                Navigator.of(context).pushNamed(AppRoutes.kyc);
              },
              child: Row(
                children: [
                  Icon(
                    user.kycStatus == 'pending'
                        ? Icons.hourglass_top_rounded
                        : Icons.verified_user_rounded,
                    color: user.kycStatus == 'rejected'
                        ? AppColors.error
                        : AppColors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.kycStatus == 'pending'
                              ? 'KYC Sedang Ditinjau Admin'
                              : 'Lengkapi Verifikasi ${user.requiredKycDocLabel}',
                          style: textTheme.titleSmall?.copyWith(
                            color: user.kycStatus == 'rejected'
                                ? AppColors.error
                                : AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user.kycStatus == 'pending'
                              ? 'Ketuk untuk melihat dokumen & cek pembaruan status.'
                              : 'Unggah ${user.requiredKycDocLabel} untuk meningkatkan kepercayaan transaksi.',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          // 3. Detail Data Pribadi & Privasi
          SwaraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Data Akun & Privasi', style: textTheme.titleMedium),
                    TextButton.icon(
                      onPressed: () => _showEditProfileSheet(context, user),
                      icon: const Icon(Icons.edit_rounded, size: 16),
                      label: const Text('Edit'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Tanggal lahir, nomor HP, dan alamat lengkap bersifat privat (tidak tampil di Explore).',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                _ProfileDetailRow(
                  icon: Icons.cake_rounded,
                  label: 'Tanggal Lahir',
                  value: birthDateText,
                ),
                const SizedBox(height: AppSpacing.sm),
                _ProfileDetailRow(
                  icon: Icons.phone_rounded,
                  label: 'Nomor HP',
                  value: user.phone?.isNotEmpty == true
                      ? user.phone!
                      : 'Belum diisi',
                ),
                const SizedBox(height: AppSpacing.sm),
                _ProfileDetailRow(
                  icon: Icons.home_rounded,
                  label: 'Alamat',
                  value: user.fullAddress?.isNotEmpty == true
                      ? user.fullAddress!
                      : 'Belum diisi',
                ),
                const SizedBox(height: AppSpacing.sm),
                _ProfileDetailRow(
                  icon: Icons.payments_rounded,
                  label: 'Batas Transaksi',
                  value: user.isUnder17
                      ? 'Maks. $maxLimit'
                      : 'Tanpa batas nominal',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 4. Menu Navigasi
          SwaraCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              children: [
                _ProfileMenuTile(
                  icon: Icons.verified_user_rounded,
                  title: 'Verifikasi Identitas (KYC)',
                  subtitle: 'Status: $kycLabel · ${user.requiredKycDocLabel}',
                  onTap: () {
                    auth.clearMessages();
                    Navigator.of(context).pushNamed(AppRoutes.kyc);
                  },
                ),
                const Divider(height: 1),
                _ProfileMenuTile(
                  icon: Icons.swap_horiz_rounded,
                  title: 'Daftar Transaksi & Escrow',
                  subtitle: 'Penawaran masuk/keluar, status reserved, Escrow & COD',
                  onTap: () => Navigator.of(context).pushNamed(
                    AppRoutes.transactions,
                  ),
                ),
                const Divider(height: 1),
                _ProfileMenuTile(
                  icon: Icons.notifications_rounded,
                  title: 'Pusat Notifikasi',
                  subtitle: 'Pembaruan chat, status penawaran, Escrow & KYC',
                  onTap: () => Navigator.of(context).pushNamed(
                    AppRoutes.notifications,
                  ),
                ),
                const Divider(height: 1),
                if (user.isAdmin) ...[
                  _ProfileMenuTile(
                    icon: Icons.admin_panel_settings_rounded,
                    title: 'Panel Admin Escrow',
                    subtitle: 'Verifikasi KYC, moderasi barang & putusan sengketa',
                    onTap: () => _openOptionalRoute(
                      context,
                      AppRoutes.adminPanel,
                      'Panel Admin Escrow akan terhubung setelah modul Transaksi (T15) diintegrasikan.',
                    ),
                  ),
                  const Divider(height: 1),
                ],
                _ProfileMenuTile(
                  icon: Icons.groups_rounded,
                  title: 'Tentang Tim SWARA (About)',
                  subtitle: 'Informasi aplikasi, Nama & NIM 5 anggota tim',
                  onTap: () => Navigator.of(context).pushNamed(AppRoutes.about),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // 5. Tombol Keluar (Danger)
          SwaraButton(
            label: 'Keluar dari Akun',
            icon: Icons.logout_rounded,
            variant: SwaraButtonVariant.danger,
            isLoading: auth.isLoading,
            onPressed: () => _confirmLogout(context),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}

class _ProfileDetailRow extends StatelessWidget {
  const _ProfileDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.sm),
        Text(label, style: textTheme.bodySmall),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            value,
            style: textTheme.bodyMedium,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: AppSpacing.inputRadius,
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        title: Text(title, style: textTheme.titleSmall),
        subtitle: Text(subtitle, style: textTheme.bodySmall),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.textSecondary,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _EditProfileBottomSheet extends StatefulWidget {
  const _EditProfileBottomSheet({required this.user});

  final UserProfile user;

  @override
  State<_EditProfileBottomSheet> createState() =>
      _EditProfileBottomSheetState();
}

class _EditProfileBottomSheetState extends State<_EditProfileBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _phoneRegex = RegExp(r'^[0-9]{10,15}$');
  late final TextEditingController _nameCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.user.fullName);
    _cityCtrl = TextEditingController(text: widget.user.cityLabel);
    _phoneCtrl = TextEditingController(text: widget.user.phone ?? '');
    _addressCtrl = TextEditingController(text: widget.user.fullAddress ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cityCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Edit Profil',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (_submitError != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.errorSoft,
                    borderRadius: AppSpacing.inputRadius,
                    border: Border.all(color: AppColors.errorBorder),
                  ),
                  child: Text(
                    _submitError!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              SwaraTextField(
                label: 'Nama Lengkap',
                controller: _nameCtrl,
                prefixIcon: Icons.person_rounded,
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) return 'Nama lengkap wajib diisi.';
                  if (trimmed.length < 3) {
                    return 'Nama lengkap minimal 3 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              SwaraTextField(
                label: 'Kota / Kecamatan (Publik)',
                controller: _cityCtrl,
                prefixIcon: Icons.location_on_rounded,
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) return 'Kota/kecamatan wajib diisi.';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              SwaraTextField(
                label: 'Nomor HP (Privat)',
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                prefixIcon: Icons.phone_rounded,
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) return null;
                  if (!_phoneRegex.hasMatch(trimmed)) {
                    return 'Nomor HP harus 10–15 digit angka.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              SwaraTextField(
                label: 'Alamat Lengkap (Privat)',
                controller: _addressCtrl,
                maxLines: 2,
                prefixIcon: Icons.home_rounded,
              ),
              const SizedBox(height: AppSpacing.xl),
              Consumer<AuthProvider>(
                builder: (_, auth, _) => SwaraButton(
                  label: 'Simpan Perubahan',
                  icon: Icons.check_rounded,
                  isLoading: auth.isLoading,
                  onPressed: () async {
                    if (!_formKey.currentState!.validate()) return;
                    setState(() => _submitError = null);
                    final ok = await auth.updateProfile(
                      fullName: _nameCtrl.text,
                      cityLabel: _cityCtrl.text,
                      phone: _phoneCtrl.text,
                      fullAddress: _addressCtrl.text,
                    );
                    if (!context.mounted) return;
                    if (ok) {
                      Navigator.of(context).pop();
                    } else {
                      setState(() {
                        _submitError =
                            auth.errorMessage ??
                            'Gagal menyimpan perubahan profil. Coba lagi.';
                      });
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
