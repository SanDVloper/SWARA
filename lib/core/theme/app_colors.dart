import 'package:flutter/material.dart';

/// Palet warna resmi SWARA (Aturan 60-30-10) sesuai `docs/DESIGN_SYSTEM.md`.
///
/// Dilarang menulis `Colors.*` atau `Color(0x...)` secara hardcode di screen fitur;
/// selalu gunakan token dari kelas ini agar tampilan 5 anggota tetap serasi.
class AppColors {
  AppColors._();

  // 60% Netral (Canvas & Permukaan)
  static const Color background = Color(0xFFF8F9F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF3F4F6);
  static const Color skeleton = Color(0xFFECEEEB);
  static const Color border = Color(0xFFE5E7EB);

  // 30% Teks & Ikon
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);

  // 10% Primary (Deep Teal — CTA Utama, Escrow Aman, Terverifikasi)
  static const Color primary = Color(0xFF0F766E);
  static const Color primarySoft = Color(0xFFF0FDFA);
  static const Color primaryBorder = Color(0xFFCCFBF1);

  // Secondary Accent (Warm Terracotta — Hemat, khusus tag Barter / sorotan)
  static const Color accent = Color(0xFFEA7D1E);
  static const Color accentSoft = Color(0xFFFFF7ED);
  static const Color accentBorder = Color(0xFFFED7AA);

  // Semantik Status
  static const Color success = Color(0xFF059669);
  static const Color successSoft = Color(0xFFECFDF5);
  static const Color successBorder = Color(0xFFA7F3D0);

  static const Color warning = Color(0xFFD97706);
  static const Color warningSoft = Color(0xFFFFFBEB);
  static const Color warningBorder = Color(0xFFFDE68A);

  static const Color error = Color(0xFFDC2626);
  static const Color errorSoft = Color(0xFFFEF2F2);
  static const Color errorBorder = Color(0xFFFECACA);
}
