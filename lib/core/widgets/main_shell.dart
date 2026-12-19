import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/communication/providers/notification_provider.dart';
import 'package:swara/features/transaction/providers/transaction_provider.dart';

/// Kerangka navigasi utama SWARA dengan 5 tab Material 3 (`NavigationBar`):
/// 0: Beranda (Explore - PIC Guntur)
/// 1: Upload (Listing & Survey - PIC Adiwidya)
/// 2: Transaksi (Persetujuan Penawaran, Escrow & COD - PIC Intan)
/// 3: Chat (Komunikasi & Notifikasi - PIC Indra)
/// 4: Profil (Auth, KYC, Admin & About - PIC Santa)
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    this.exploreTab,
    this.uploadTab,
    this.transactionsTab,
    this.chatTab,
    this.profileTab,
  });

  final Widget? exploreTab;
  final Widget? uploadTab;
  final Widget? transactionsTab;
  final Widget? chatTab;
  final Widget? profileTab;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!SupabaseConfig.isConfigured ||
          Supabase.instance.client.auth.currentUser == null) {
        return;
      }
      try {
        unawaited(context.read<NotificationProvider>().initializeAndLoad());
      } on ProviderNotFoundException {
        // Aman bila MainShell diuji terisolasi.
      }
      try {
        unawaited(context.read<TransactionProvider>().loadOffers());
      } on ProviderNotFoundException {
        // Aman bila MainShell diuji terisolasi.
      }
    });
  }

  int _readPendingTransactionCount(BuildContext context) {
    try {
      return context.watch<TransactionProvider>().pendingIncomingCount;
    } on ProviderNotFoundException {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingTxCount = _readPendingTransactionCount(context);

    final pages = <Widget>[
      widget.exploreTab ?? const _GoldenExplorePreview(),
      widget.uploadTab ??
          const _ModulePlaceholder(
            title: 'Upload & Validation Survey',
            moduleLabel: 'Modul Listing · Task T09–T11 (PIC: Adiwidya)',
            description:
                'Halaman unggah foto kamera/galeri, estimasi nilai manual, GPS otomatis, dan checklist Validation Survey per kategori.',
            icon: Icons.add_box_rounded,
          ),
      widget.transactionsTab ??
          const _ModulePlaceholder(
            title: 'Penawaran & Transaksi',
            moduleLabel: 'Modul Transaksi · Task T12–T14 (PIC: Intan)',
            description:
                'Persetujuan penawaran masuk/keluar, penguncian status reserved, pembayaran Escrow (QRIS/OVO/Transfer), dan alur COD.',
            icon: Icons.receipt_long_rounded,
          ),
      widget.chatTab ??
          const _ModulePlaceholder(
            title: 'Chat Negosiasi & Notifikasi',
            moduleLabel: 'Modul Komunikasi · Task T16–T18 (PIC: Indra)',
            description:
                'Daftar percakapan real-time, kartu penawaran barter/tukar tambah, simulasi telepon, dan notifikasi status.',
            icon: Icons.chat_bubble_rounded,
          ),
      widget.profileTab ??
          const _ModulePlaceholder(
            title: 'Profil, KYC & Tentang Tim',
            moduleLabel: 'Modul Auth/Profil · Task T04–T05 (PIC: Santa)',
            description:
                'Status verifikasi KYC (<17 vs >=17 tahun), Panel Admin Escrow, dan Halaman About (Nama & NIM tim).',
            icon: Icons.person_rounded,
          ),
    ];

    return Scaffold(
      body: AnimatedSwitcher(
        duration: AppSpacing.animNormal,
        switchInCurve: AppSpacing.animCurve,
        switchOutCurve: AppSpacing.animCurve,
        child: KeyedSubtree(
          key: ValueKey(_selectedIndex),
          child: pages[_selectedIndex],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            setState(() => _selectedIndex = index);
          },
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.explore_rounded),
              label: 'Beranda',
            ),
            const NavigationDestination(
              icon: Icon(Icons.add_circle_rounded),
              label: 'Upload',
            ),
            NavigationDestination(
              icon: pendingTxCount > 0
                  ? Badge.count(
                      count: pendingTxCount,
                      backgroundColor: AppColors.error,
                      child: const Icon(Icons.receipt_long_rounded),
                    )
                  : const Icon(Icons.receipt_long_rounded),
              label: 'Transaksi',
            ),
            const NavigationDestination(
              icon: Icon(Icons.chat_bubble_rounded),
              label: 'Chat',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_rounded),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}

/// Referensi visual **Golden Screen** SWARA agar seluruh 5 anggota melihat
/// standar estetika anti-slop (`Outfit + Inter`, border 1px, maks 4 info per kartu)
/// sebelum menggantinya dengan data nyata Supabase di `T06`.
class _GoldenExplorePreview extends StatefulWidget {
  const _GoldenExplorePreview();

  @override
  State<_GoldenExplorePreview> createState() => _GoldenExplorePreviewState();
}

class _GoldenExplorePreviewState extends State<_GoldenExplorePreview> {
  static const _categories = ['Semua', 'Fashion', 'Elektronik', 'Rumah Tangga', 'Hobi'];
  String _selectedCategory = 'Semua';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.swap_horiz_rounded,
                size: 18,
                color: AppColors.surface,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text('SWARA', style: textTheme.titleLarge),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.lg),
            child: Center(
              child: SwaraBadge(
                label: SupabaseConfig.isConfigured
                    ? 'Supabase Aktif'
                    : 'Mode Preview',
                icon: Icons.location_on_rounded,
                tone: SupabaseConfig.isConfigured
                    ? SwaraBadgeTone.success
                    : SwaraBadgeTone.primary,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          // Filter kategori horizontal
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isSelected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(cat),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Banner status ringan (tanpa gradien)
          SwaraCard(
            backgroundColor: AppColors.primarySoft,
            borderColor: AppColors.primaryBorder,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                const Icon(
                  Icons.verified_user_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Golden Screen Fondasi T03',
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tampilan contoh ini akan diganti dengan feed Supabase & Peta GPS pada modul Explore (T06–T08).',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Contoh Kartu Produk', style: textTheme.titleMedium),
              Text(
                'Maks. 4 info / kartu',
                style: textTheme.bodySmall?.copyWith(color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.md,
            childAspectRatio: 0.72,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: const [
              SwaraProductCard(
                itemId: 'sample-1',
                title: 'Jaket Denim Vintage',
                estimatedValue: 280000,
                primaryMode: 'barter',
                locationLabel: 'Singaraja · 1.2 km',
                surveyScore: 92,
              ),
              SwaraProductCard(
                itemId: 'sample-2',
                title: 'Keychron K2 Wireless',
                estimatedValue: 650000,
                primaryMode: 'tukar_tambah',
                locationLabel: 'Buleleng · 2.4 km',
                surveyScore: 95,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModulePlaceholder extends StatelessWidget {
  const _ModulePlaceholder({
    required this.title,
    required this.moduleLabel,
    required this.description,
    required this.icon,
  });

  final String title;
  final String moduleLabel;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: SwaraCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: AppSpacing.cardRadius,
                  ),
                  child: Icon(icon, size: 26, color: AppColors.primary),
                ),
                const SizedBox(height: AppSpacing.md),
                SwaraBadge(label: moduleLabel, tone: SwaraBadgeTone.primary),
                const SizedBox(height: AppSpacing.md),
                Text(
                  title,
                  style: textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  description,
                  style: textTheme.bodySmall?.copyWith(fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
