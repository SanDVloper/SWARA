import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';

/// Halaman Login SWARA (`Screen -> AuthProvider -> AuthRepository`).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthProvider>();
    final success = await auth.login(
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;
    if (success && Navigator.of(context).canPop()) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  void _openRegister() {
    context.read<AuthProvider>().clearMessages();
    Navigator.of(context).pushNamed(AppRoutes.register);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header Brand SWARA
                  Row(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppSpacing.cardRadius,
                          border: Border.all(
                            color: AppColors.border,
                            width: 1,
                          ),
                        ),
                        child: const SwaraLogo(size: 46),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('SWARA', style: textTheme.headlineSmall),
                          Text(
                            'Switch for All Product Era',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  Text('Masuk ke Akunmu', style: textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Lanjutkan barter, tukar tambah, dan preloved lokal dengan aman.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  if (!auth.isBackendReady) ...[
                    _AuthNoticeBanner(
                      icon: Icons.info_rounded,
                      message:
                          'Konfigurasi Supabase (.env) belum aktif. Lengkapi SUPABASE_URL dan SUPABASE_ANON_KEY untuk login.',
                      backgroundColor: AppColors.warningSoft,
                      borderColor: AppColors.warningBorder,
                      foregroundColor: AppColors.warning,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],

                  AnimatedSwitcher(
                    duration: AppSpacing.animNormal,
                    switchInCurve: AppSpacing.animCurve,
                    switchOutCurve: AppSpacing.animCurve,
                    child: _buildStatusBanner(auth),
                  ),

                  // Form Card (flat 1px border, tanpa nested card)
                  SwaraCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwaraTextField(
                            label: 'Email',
                            controller: _emailController,
                            hintText: 'nama@email.com',
                            keyboardType: TextInputType.emailAddress,
                            prefixIcon: Icons.mail_rounded,
                            onChanged: (_) => auth.clearMessages(),
                            validator: (value) {
                              final trimmed = value?.trim() ?? '';
                              if (trimmed.isEmpty) {
                                return 'Email wajib diisi.';
                              }
                              if (!_emailRegex.hasMatch(trimmed)) {
                                return 'Format email tidak valid.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          SwaraTextField(
                            label: 'Kata Sandi',
                            controller: _passwordController,
                            hintText: 'Minimal 6 karakter',
                            obscureText: _obscurePassword,
                            prefixIcon: Icons.lock_rounded,
                            onChanged: (_) => auth.clearMessages(),
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(
                                  () => _obscurePassword = !_obscurePassword,
                                );
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_rounded,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                              tooltip: _obscurePassword
                                  ? 'Tampilkan kata sandi'
                                  : 'Sembunyikan kata sandi',
                            ),
                            validator: (value) {
                              final text = value ?? '';
                              if (text.isEmpty) {
                                return 'Kata sandi wajib diisi.';
                              }
                              if (text.length < 6) {
                                return 'Kata sandi minimal 6 karakter.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          SwaraButton(
                            label: 'Masuk',
                            icon: Icons.login_rounded,
                            isLoading: auth.isLoading,
                            onPressed: _handleLogin,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('Belum punya akun?', style: textTheme.bodySmall),
                      TextButton(
                        onPressed: auth.isLoading ? null : _openRegister,
                        child: Text(
                          'Daftar Sekarang',
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBanner(AuthProvider auth) {
    if (auth.errorMessage != null && auth.errorMessage!.isNotEmpty) {
      return Padding(
        key: const ValueKey('login-error'),
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: _AuthNoticeBanner(
          icon: Icons.error_outline_rounded,
          message: auth.errorMessage!,
          backgroundColor: AppColors.errorSoft,
          borderColor: AppColors.errorBorder,
          foregroundColor: AppColors.error,
        ),
      );
    }

    if (auth.infoMessage != null && auth.infoMessage!.isNotEmpty) {
      return Padding(
        key: const ValueKey('login-info'),
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: _AuthNoticeBanner(
          icon: Icons.check_circle_outline_rounded,
          message: auth.infoMessage!,
          backgroundColor: AppColors.successSoft,
          borderColor: AppColors.successBorder,
          foregroundColor: AppColors.success,
        ),
      );
    }

    return const SizedBox.shrink(key: ValueKey('login-idle'));
  }
}

class _AuthNoticeBanner extends StatelessWidget {
  const _AuthNoticeBanner({
    required this.icon,
    required this.message,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final String message;
  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppSpacing.inputRadius,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: foregroundColor),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: foregroundColor,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
