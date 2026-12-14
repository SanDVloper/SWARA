import 'package:flutter/widgets.dart';

/// Skala spacing, radius, dan durasi micro-animation baku SWARA.
class AppSpacing {
  AppSpacing._();

  // Spacing kelipatan 4/8
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  // Radius baku (maksimal 2 ukuran utama)
  static const double rInput = 12;
  static const double rCard = 16;
  static const double rPill = 999;

  // Padding halaman standar
  static const EdgeInsets pagePadding = EdgeInsets.all(lg);
  static const EdgeInsets cardPadding = EdgeInsets.all(lg);

  // BorderRadius helper
  static final BorderRadius inputRadius = BorderRadius.circular(rInput);
  static final BorderRadius cardRadius = BorderRadius.circular(rCard);
  static final BorderRadius pillRadius = BorderRadius.circular(rPill);

  // Durasi & kurva micro-animation ringan (120-280ms)
  static const Duration animFast = Duration(milliseconds: 120);
  static const Duration animNormal = Duration(milliseconds: 220);
  static const Duration animEmphasis = Duration(milliseconds: 260);
  static const Curve animCurve = Curves.easeOutCubic;
}
