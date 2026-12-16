import 'package:flutter/material.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';

/// Data identitas anggota tim pengembang SWARA (syarat wajib APK Release UAS).
class SwaraTeamMember {
  const SwaraTeamMember({
    required this.name,
    required this.nim,
    required this.role,
    required this.module,
    this.isLeader = false,
  });

  final String name;
  final String nim;
  final String role;
  final String module;
  final bool isLeader;
}

/// Halaman About Tim SWARA yang menampilkan informasi aplikasi serta
/// **Nama dan NIM seluruh 5 anggota tim** sesuai syarat wajib UAS Pemrograman Mobile.
class AboutTeamScreen extends StatelessWidget {
  const AboutTeamScreen({super.key});

  /// Daftar resmi 5 anggota tim pengembang SWARA (mudah diperbarui manual).
  static const List<SwaraTeamMember> teamMembers = [
    SwaraTeamMember(
      name: 'I Kadek Santa Buana Gotama',
      nim: '2415051019',
      role: 'Ketua / Project Manager',
      module: 'Core Theme & Widgets, Setup Supabase, Auth, KYC, Profil & About',
      isLeader: true,
    ),
    SwaraTeamMember(
      name: 'I Ketut Guntur Putra Dangin',
      nim: '2415051056',
      role: 'Anggota Tim',
      module: 'Explore (Golden Screen), Filter Biasa, Peta GPS & Detail Barang',
    ),
    SwaraTeamMember(
      name: 'I Gede Adiwidya Utama',
      nim: '2415051001',
      role: 'Anggota Tim',
      module: 'Upload Barang, Validation Survey Dinamis per Kategori & Etalase',
    ),
    SwaraTeamMember(
      name: 'Ni Kadek Intan Lestari',
      nim: '[Lengkapi NIM]',
      role: 'Anggota Tim',
      module: 'Transaksi Barter/Tukar Tambah/Beli, Reserved, Escrow/COD & Admin',
    ),
    SwaraTeamMember(
      name: 'Putu Indra Mahardika',
      nim: '2415051003',
      role: 'Anggota Tim',
      module: 'Chat Realtime, Kartu Tawaran, Simulasi Telepon & Pusat Notifikasi',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Tentang Tim SWARA')),
      body: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          // 1. Identitas Aplikasi SWARA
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
                        color: AppColors.primary,
                        borderRadius: AppSpacing.inputRadius,
                      ),
                      child: const Icon(
                        Icons.swap_horiz_rounded,
                        color: AppColors.surface,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('SWARA', style: textTheme.headlineSmall),
                          Text(
                            'Switch for All Product Era',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Platform barter digital, tukar tambah, dan preloved lokal dengan Validation Survey terstandar serta mekanisme Escrow & COD yang aman bagi Gen Z.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                const Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    SwaraBadge(
                      label: 'Versi 1.0.0 (UAS)',
                      icon: Icons.verified_rounded,
                      tone: SwaraBadgeTone.primary,
                    ),
                    SwaraBadge(
                      label: 'Universitas Pendidikan Ganesha',
                      icon: Icons.school_rounded,
                      tone: SwaraBadgeTone.neutral,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // 2. Judul Section Tim Pengembang
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tim Pengembang (5 Anggota)',
                  style: textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const SwaraBadge(
                label: 'Pemrograman Mobile',
                tone: SwaraBadgeTone.accent,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 3. Daftar 5 Anggota Tim (Nama & NIM eksplisit)
          ...teamMembers.asMap().entries.map((entry) {
            final index = entry.key + 1;
            final member = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: SwaraCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: member.isLeader
                            ? AppColors.primary
                            : AppColors.primarySoft,
                        borderRadius: AppSpacing.inputRadius,
                      ),
                      child: Text(
                        '$index',
                        style: textTheme.titleSmall?.copyWith(
                          color: member.isLeader
                              ? AppColors.surface
                              : AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(member.name, style: textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: [
                              SwaraBadge(
                                label: 'NIM: ${member.nim}',
                                icon: Icons.badge_rounded,
                                tone: SwaraBadgeTone.neutral,
                              ),
                              SwaraBadge(
                                label: member.role,
                                tone: member.isLeader
                                    ? SwaraBadgeTone.primary
                                    : SwaraBadgeTone.accent,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(member.module, style: textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),

          // 4. Info Arsitektur & Teknologi
          const SizedBox(height: AppSpacing.xs),
          SwaraCard(
            backgroundColor: AppColors.primarySoft,
            borderColor: AppColors.primaryBorder,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.layers_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Dibangun dengan Flutter Material 3 (Screen → Provider → Repository), Supabase (Auth, PostgreSQL + RLS, Storage, Realtime), dan OpenStreetMap.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}
