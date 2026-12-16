import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/auth_profile/providers/auth_provider.dart';

/// Halaman Registrasi SWARA dengan input tanggal lahir (TTL) dan deteksi usia `< 17 tahun`.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _cityController = TextEditingController(text: 'Singaraja, Buleleng');
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  DateTime? _selectedBirthDate;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _phoneRegex = RegExp(r'^[0-9]{10,15}$');

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _birthDateController.dispose();
    _cityController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final initialDate =
        _selectedBirthDate ?? DateTime(now.year - 19, now.month, now.day);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1950, 1, 1),
      lastDate: now,
      helpText: 'Pilih Tanggal Lahir',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );

    if (picked == null) return;
    setState(() {
      _selectedBirthDate = picked;
      _birthDateController.text = DateFormat('dd/MM/yyyy').format(picked);
    });
    if (mounted) {
      context.read<AuthProvider>().clearMessages();
    }
  }

  Future<void> _handleRegister() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_selectedBirthDate == null) return;

    final auth = context.read<AuthProvider>();
    final success = await auth.register(
      fullName: _fullNameController.text,
      email: _emailController.text,
      password: _passwordController.text,
      birthDate: _selectedBirthDate!,
      cityLabel: _cityController.text,
      phone: _phoneController.text,
    );

    if (!mounted || !success) return;

    // Jika langsung login, tutup stack auth menuju AuthGate -> MainShell.
    // Jika menunggu konfirmasi email, kembali ke LoginScreen (banner info tampil di sana).
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final auth = context.watch<AuthProvider>();

    final bool? detectedUnder17 = _selectedBirthDate != null
        ? BusinessRules.isUnder17(_selectedBirthDate!)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Akun'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.pagePadding,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Buat Akun SWARA', style: textTheme.headlineSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Satu akun otomatis bisa jual, beli, barter, dan tukar tambah preloved lokal.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  AnimatedSwitcher(
                    duration: AppSpacing.animNormal,
                    switchInCurve: AppSpacing.animCurve,
                    switchOutCurve: AppSpacing.animCurve,
                    child:
                        auth.errorMessage != null &&
                                auth.errorMessage!.isNotEmpty
                            ? Padding(
                                key: const ValueKey('register-error'),
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.md,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  decoration: BoxDecoration(
                                    color: AppColors.errorSoft,
                                    borderRadius: AppSpacing.inputRadius,
                                    border: Border.all(
                                      color: AppColors.errorBorder,
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        size: 18,
                                        color: AppColors.error,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          auth.errorMessage!,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: AppColors.error,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(
                                key: ValueKey('register-no-error'),
                              ),
                  ),

                  SwaraCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwaraTextField(
                            label: 'Nama Lengkap',
                            controller: _fullNameController,
                            hintText: 'Contoh: I Kadek Santa Buana',
                            prefixIcon: Icons.person_rounded,
                            onChanged: (_) => auth.clearMessages(),
                            validator: (value) {
                              final trimmed = value?.trim() ?? '';
                              if (trimmed.isEmpty) {
                                return 'Nama lengkap wajib diisi.';
                              }
                              if (trimmed.length < 3) {
                                return 'Nama lengkap minimal 3 karakter.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),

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
                          const SizedBox(height: AppSpacing.md),

                          SwaraTextField(
                            label: 'Tanggal Lahir (Privat)',
                            controller: _birthDateController,
                            hintText: 'Pilih tanggal lahir',
                            readOnly: true,
                            onTap: _pickBirthDate,
                            prefixIcon: Icons.cake_rounded,
                            suffixIcon: IconButton(
                              onPressed: _pickBirthDate,
                              icon: const Icon(
                                Icons.calendar_today_rounded,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              tooltip: 'Pilih tanggal lahir',
                            ),
                            validator: (_) {
                              if (_selectedBirthDate == null) {
                                return 'Tanggal lahir wajib dipilih untuk verifikasi usia.';
                              }
                              final now = DateTime.now();
                              if (_selectedBirthDate!.isAfter(now)) {
                                return 'Tanggal lahir tidak boleh di masa depan.';
                              }
                              final minAgeCutoff = DateTime(
                                now.year - 10,
                                now.month,
                                now.day,
                              );
                              if (_selectedBirthDate!.isAfter(minAgeCutoff)) {
                                return 'Usia pengguna minimal 10 tahun.';
                              }
                              return null;
                            },
                          ),

                          // Indikator otomatis deteksi usia <17 vs >=17
                          AnimatedSwitcher(
                            duration: AppSpacing.animNormal,
                            switchInCurve: AppSpacing.animCurve,
                            switchOutCurve: AppSpacing.animCurve,
                            child: detectedUnder17 == null
                                ? const SizedBox.shrink(
                                    key: ValueKey('age-empty'),
                                  )
                                : Padding(
                                    key: ValueKey('age-$detectedUnder17'),
                                    padding: const EdgeInsets.only(
                                      top: AppSpacing.sm,
                                    ),
                                    child: _AgeDetectionBanner(
                                      isUnder17: detectedUnder17,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: AppSpacing.md),

                          SwaraTextField(
                            label: 'Kota / Kecamatan (Tampil Publik)',
                            controller: _cityController,
                            hintText: 'Contoh: Singaraja, Buleleng',
                            prefixIcon: Icons.location_on_rounded,
                            validator: (value) {
                              final trimmed = value?.trim() ?? '';
                              if (trimmed.isEmpty) {
                                return 'Kota atau kecamatan wajib diisi.';
                              }
                              if (trimmed.length < 3) {
                                return 'Masukkan nama kota/kecamatan yang jelas.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),

                          SwaraTextField(
                            label: 'Nomor HP (Privat · Opsional)',
                            controller: _phoneController,
                            hintText: 'Contoh: 081234567890',
                            keyboardType: TextInputType.phone,
                            prefixIcon: Icons.phone_rounded,
                            validator: (value) {
                              final trimmed = value?.trim() ?? '';
                              if (trimmed.isEmpty) return null;
                              if (!_phoneRegex.hasMatch(trimmed)) {
                                return 'Nomor HP harus 10–15 digit angka tanpa spasi.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Tanggal lahir dan nomor HP disembunyikan dari publik di halaman Explore.',
                            style: textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.md),

                          SwaraTextField(
                            label: 'Kata Sandi',
                            controller: _passwordController,
                            hintText: 'Minimal 6 karakter',
                            obscureText: _obscurePassword,
                            prefixIcon: Icons.lock_rounded,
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
                          const SizedBox(height: AppSpacing.md),

                          SwaraTextField(
                            label: 'Konfirmasi Kata Sandi',
                            controller: _confirmPasswordController,
                            hintText: 'Ulangi kata sandi',
                            obscureText: _obscureConfirmPassword,
                            prefixIcon: Icons.lock_outline_rounded,
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(
                                  () => _obscureConfirmPassword =
                                      !_obscureConfirmPassword,
                                );
                              },
                              icon: Icon(
                                _obscureConfirmPassword
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_rounded,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            validator: (value) {
                              final text = value ?? '';
                              if (text.isEmpty) {
                                return 'Konfirmasi kata sandi wajib diisi.';
                              }
                              if (text != _passwordController.text) {
                                return 'Konfirmasi kata sandi tidak cocok.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.xl),

                          SwaraButton(
                            label: 'Daftar Akun',
                            icon: Icons.person_add_rounded,
                            isLoading: auth.isLoading,
                            onPressed: _handleRegister,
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
                      Text('Sudah punya akun?', style: textTheme.bodySmall),
                      TextButton(
                        onPressed: auth.isLoading
                            ? null
                            : () {
                                context.read<AuthProvider>().clearMessages();
                                Navigator.of(context).pop();
                              },
                        child: Text(
                          'Masuk di Sini',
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
}

class _AgeDetectionBanner extends StatelessWidget {
  const _AgeDetectionBanner({required this.isUnder17});

  final bool isUnder17;

  @override
  Widget build(BuildContext context) {
    final maxLimit = CurrencyFormatter.formatRupiah(
      BusinessRules.maxUnder17TransactionValue,
    );

    final bgColor = isUnder17 ? AppColors.accentSoft : AppColors.primarySoft;
    final borderColor =
        isUnder17 ? AppColors.accentBorder : AppColors.primaryBorder;
    final iconColor = isUnder17 ? AppColors.accent : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppSpacing.inputRadius,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwaraBadge(
            label: isUnder17 ? 'Usia < 17 Tahun (Pelajar)' : 'Usia ≥ 17 Tahun',
            icon: isUnder17
                ? Icons.shield_rounded
                : Icons.verified_user_rounded,
            tone: isUnder17 ? SwaraBadgeTone.accent : SwaraBadgeTone.primary,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Text(
            isUnder17
                ? 'Verifikasi KYC menggunakan Kartu Pelajar/KIA dengan batas maksimal estimasi transaksi $maxLimit.'
                : 'Verifikasi KYC menggunakan KTP tanpa batas nominal transaksi.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: iconColor,
                ),
          ),
        ],
      ),
    );
  }
}
