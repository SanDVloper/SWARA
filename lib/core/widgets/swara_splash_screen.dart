import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';

/// Path resmi asset logo SWARA (Switch for All Product Era).
const String kSwaraLogoAsset = 'assets/images/swara_logo.png';

/// Widget logo SWARA yang konsisten dipakai di Splash, Beranda, Login, dan About.
class SwaraLogo extends StatelessWidget {
  const SwaraLogo({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      kSwaraLogoAsset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Logo SWARA',
      errorBuilder: (_, _, _) => Icon(
        Icons.swap_horiz_rounded,
        size: size * 0.72,
        color: AppColors.primary,
      ),
    );
  }
}

/// Layar **Splash / Loading Bumper** SWARA beranimasi (~1,4 detik) yang muncul
/// saat aplikasi pertama dibuka sembari `AuthGate` memeriksa sesi Supabase.
class SwaraSplashScreen extends StatefulWidget {
  const SwaraSplashScreen({
    super.key,
    required this.isCheckingSession,
    required this.onBumperComplete,
  });

  final bool isCheckingSession;
  final VoidCallback onBumperComplete;

  @override
  State<SwaraSplashScreen> createState() => _SwaraSplashScreenState();
}

class _SwaraSplashScreenState extends State<SwaraSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoTurns;
  late final Animation<double> _ringScale;
  late final Animation<double> _ringOpacity;
  late final Animation<double> _titleOpacity;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _subOpacity;
  late final Animation<double> _progressSweep;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _logoScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.48, curve: Curves.easeOutBack),
      ),
    );
    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
      ),
    );
    _logoTurns = Tween<double>(begin: -0.022, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.48, curve: Curves.easeOutCubic),
      ),
    );

    _ringScale = Tween<double>(begin: 0.92, end: 1.38).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.16, 0.88, curve: Curves.easeOutCubic),
      ),
    );
    _ringOpacity = Tween<double>(begin: 0.48, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.16, 0.88, curve: Curves.easeOut),
      ),
    );

    _titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.24, 0.56, curve: Curves.easeOut),
      ),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.28),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.24, 0.56, curve: Curves.easeOutCubic),
      ),
    );

    _subOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.36, 0.68, curve: Curves.easeOut),
      ),
    );

    _progressSweep = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.18, 1.0, curve: Curves.easeInOutCubic),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        widget.onBumperComplete();
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Column(
              children: [
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: AppSpacing.pagePadding,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 136,
                            height: 136,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Opacity(
                                  opacity: _ringOpacity.value,
                                  child: Transform.scale(
                                    scale: _ringScale.value,
                                    child: Container(
                                      width: 108,
                                      height: 108,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(28),
                                        border: Border.all(
                                          color: AppColors.primary,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                FadeTransition(
                                  opacity: _logoOpacity,
                                  child: RotationTransition(
                                    turns: _logoTurns,
                                    child: ScaleTransition(
                                      scale: _logoScale,
                                      child: Container(
                                        width: 108,
                                        height: 108,
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: AppColors.surface,
                                          borderRadius: BorderRadius.circular(
                                            28,
                                          ),
                                          border: Border.all(
                                            color: AppColors.border,
                                            width: 1,
                                          ),
                                        ),
                                        child: const SwaraLogo(size: 80),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          FadeTransition(
                            opacity: _titleOpacity,
                            child: SlideTransition(
                              position: _titleSlide,
                              child: Text(
                                'SWARA',
                                style: textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.4,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          FadeTransition(
                            opacity: _subOpacity,
                            child: Text(
                              'Switch for All Product Era',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxl),
                          FadeTransition(
                            opacity: _subOpacity,
                            child: SizedBox(
                              width: 184,
                              child: Column(
                                children: [
                                  ClipRRect(
                                    borderRadius: AppSpacing.pillRadius,
                                    child: LinearProgressIndicator(
                                      value: widget.isCheckingSession &&
                                              _progressSweep.value >= 0.92
                                          ? null
                                          : _progressSweep.value,
                                      minHeight: 5,
                                      backgroundColor: AppColors.border,
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                            AppColors.primary,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    widget.isCheckingSession
                                        ? 'Memeriksa sesi Supabase...'
                                        : 'Menyiapkan beranda...',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                  child: Text(
                    'Barter · Tukar Tambah · Escrow Aman',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
