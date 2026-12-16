import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/main_shell.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/auth_profile/models/user_profile.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';
import 'package:swara/features/auth_profile/screens/login_screen.dart';

/// Gerbang autentikasi utama SWARA sesuai `docs/ARCHITECTURE.md`:
/// - Sedang memeriksa sesi -> Loading state (`SwaraStateView`)
/// - Belum login -> `LoginScreen`
/// - Sudah login -> `MainShell` (4 tab navigasi)
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        if (auth.isInitializing) {
          return Scaffold(
            body: SafeArea(
              child: SwaraStateView(
                isLoading: true,
                isEmpty: false,
                child: const SizedBox.shrink(),
              ),
            ),
          );
        }

        return AnimatedSwitcher(
          duration: AppSpacing.animNormal,
          switchInCurve: AppSpacing.animCurve,
          switchOutCurve: AppSpacing.animCurve,
          child: auth.isAuthenticated
              ? MainShell(
                  key: const ValueKey('main-shell'),
                  profileTab: _AuthSessionProfilePreview(
                    user: auth.currentUser!,
                  ),
                )
              : const LoginScreen(key: ValueKey('login-screen')),
        );
      },
    );
  }
}

/// Tab Profil ringkas untuk memverifikasi sesi Login, deteksi `<17`, dan Logout pada T04.
/// Akan diperluas dengan Verifikasi KYC & Halaman About Tim pada Task `T05`.
class _AuthSessionProfilePreview extends StatelessWidget {
  const _AuthSessionProfilePreview({required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final auth = context.watch<AuthProvider>();
    final birthDateText = user.birthDate != null
        ? DateFormat('dd/MM/yyyy').format(user.birthDate!)
        : 'Belum diisi';
    final maxLimit = CurrencyFormatter.formatRupiah(
      BusinessRules.maxUnder17TransactionValue,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: SwaraStateView(
        isLoading: false,
        isEmpty: false,
        errorMessage: auth.errorMessage,
        onRetry: () => auth.refreshProfile(),
        child: ListView(
          padding: AppSpacing.pagePadding,
          children: [
            SwaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: AppSpacing.cardRadius,
                          border: Border.all(
                            color: AppColors.primaryBorder,
                            width: 1,
                          ),
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          color: AppColors.primary,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user.fullName, style: textTheme.titleMedium),
                            if (user.email != null)
                              Text(user.email!, style: textTheme.bodySmall),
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
                        label: user.isUnder17
                            ? 'Usia < 17 Tahun'
                            : 'Usia ≥ 17 Tahun',
                        icon: user.isUnder17
                            ? Icons.shield_rounded
                            : Icons.verified_user_rounded,
                        tone: user.isUnder17
                            ? SwaraBadgeTone.accent
                            : SwaraBadgeTone.primary,
                      ),
                      SwaraBadge(
                        label: 'KYC: ${user.kycStatus}',
                        icon: Icons.badge_rounded,
                        tone: user.isKycVerified
                            ? SwaraBadgeTone.success
                            : SwaraBadgeTone.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Divider(),
                  const SizedBox(height: AppSpacing.sm),
                  _ProfileInfoRow(
                    icon: Icons.location_on_rounded,
                    label: 'Lokasi Publik',
                    value: user.cityLabel,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _ProfileInfoRow(
                    icon: Icons.cake_rounded,
                    label: 'Tanggal Lahir',
                    value: birthDateText,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _ProfileInfoRow(
                    icon: Icons.description_rounded,
                    label: 'Dokumen KYC Wajib',
                    value: user.requiredKycDocLabel,
                  ),
                  if (user.isUnder17) ...[
                    const SizedBox(height: AppSpacing.sm),
                    _ProfileInfoRow(
                      icon: Icons.payments_rounded,
                      label: 'Batas Transaksi',
                      value: 'Maks. $maxLimit',
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SwaraCard(
              backgroundColor: AppColors.primarySoft,
              borderColor: AppColors.primaryBorder,
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Unggah KYC & Halaman About Tim akan dilengkapi pada Task T05.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            SwaraButton(
              label: 'Keluar dari Akun',
              icon: Icons.logout_rounded,
              variant: SwaraButtonVariant.danger,
              isLoading: auth.isLoading,
              onPressed: () => auth.logout(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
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
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.sm),
        Text('$label:', style: textTheme.bodySmall),
        const SizedBox(width: AppSpacing.xs),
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
