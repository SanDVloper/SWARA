import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_spacing.dart';

/// Pembungkus micro-animation tekan halus (`scale: 0.97`, 120ms) untuk kartu & tombol.
///
/// Menggunakan `AnimatedScale` bawaan Flutter tanpa `AnimationController` manual.
class SwaraPressable extends StatefulWidget {
  const SwaraPressable({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;

  @override
  State<SwaraPressable> createState() => _SwaraPressableState();
}

class _SwaraPressableState extends State<SwaraPressable> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (widget.onTap == null || _isPressed == value) return;
    setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _isPressed ? 0.97 : 1.0,
      duration: AppSpacing.animFast,
      curve: AppSpacing.animCurve,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: _setPressed,
          borderRadius: widget.borderRadius ?? AppSpacing.cardRadius,
          child: widget.child,
        ),
      ),
    );
  }
}
