import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:swara/core/routes/app_routes.dart';
import 'package:swara/core/theme/app_colors.dart';
import 'package:swara/core/theme/app_spacing.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/swara_widgets.dart';
import 'package:swara/features/explore/models/explore_item.dart';
import 'package:swara/features/explore/providers/explore_map_provider.dart';

/// Peta Lokasi Lokal berbasis GPS — Task T07 (PIC: Guntur).
///
/// Menggunakan `flutter_map` (OpenStreetMap) dan `geolocator` (via Repository)
/// untuk menampilkan marker barang `available` beserta estimasi jarak.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ExploreMapProvider>().loadMapData();
    });
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _handleActivateGps(ExploreMapProvider provider) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        await Geolocator.openLocationSettings();
      } else {
        final permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.deniedForever) {
          await Geolocator.openAppSettings();
        }
      }
    } catch (_) {
      // Lanjut muat ulang peta bila platform tidak mendukung buka pengaturan.
    }
    if (!mounted) return;
    await provider.loadMapData();
  }

  List<({ExploreItem item, LatLng point})> _spreadOverlappingMarkers(
    List<ExploreItem> items,
    String? selectedId,
  ) {
    final grouped = <String, List<ExploreItem>>{};
    for (final item in items) {
      if (item.lat == null || item.lng == null) continue;
      final key =
          '${item.lat!.toStringAsFixed(5)},${item.lng!.toStringAsFixed(5)}';
      grouped.putIfAbsent(key, () => []).add(item);
    }

    final placed = <({ExploreItem item, LatLng point})>[];
    for (final group in grouped.values) {
      if (group.length == 1) {
        final item = group.first;
        placed.add((item: item, point: LatLng(item.lat!, item.lng!)));
        continue;
      }
      // Sebar marker berkoordinat sama dalam lingkaran mikro (~30 meter)
      // agar seluruh barang di lokasi yang sama tetap dapat dipilih.
      const radiusDeg = 0.00028;
      for (var i = 0; i < group.length; i++) {
        final item = group[i];
        final angle = (2 * math.pi * i) / group.length;
        final latOffset = radiusDeg * math.cos(angle);
        final lngOffset = radiusDeg * math.sin(angle);
        placed.add((
          item: item,
          point: LatLng(item.lat! + latOffset, item.lng! + lngOffset),
        ));
      }
    }

    // Pastikan marker yang sedang terpilih selalu berada di paling atas (z-order).
    if (selectedId != null) {
      placed.sort((a, b) {
        if (a.item.id == selectedId) return 1;
        if (b.item.id == selectedId) return -1;
        return 0;
      });
    }
    return placed;
  }

  void _recenterToUser(double lat, double lng) {
    _mapController.move(LatLng(lat, lng), 13.5);
  }

  void _openItemDetail(ExploreItem item) {
    Navigator.of(context).pushNamed(AppRoutes.itemDetail, arguments: item);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExploreMapProvider>();
    final userLoc = provider.userLocation;
    final selected = provider.selectedItem;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Peta Barang Terdekat'),
        actions: [
          IconButton(
            onPressed: provider.isLoading ? null : provider.loadMapData,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Perbarui Peta & GPS',
          ),
        ],
      ),
      body: Column(
        children: [
          // Banner status GPS / Fallback izin lokasi (datar, tanpa gradien)
          _GpsStatusBanner(
            isFallback: userLoc.isFallback,
            message: userLoc.isFallback
                ? userLoc.statusMessage
                : 'GPS aktif · ${provider.items.length} barang tersedia di peta',
            onRetryLocation: provider.isLoading
                ? null
                : () => _handleActivateGps(provider),
          ),

          // Peta + 4 Kondisi UI Wajib (Loading, Empty, Error, Content)
          Expanded(
            child: SwaraStateView(
              isLoading: provider.isLoading,
              isEmpty: provider.isEmpty,
              errorMessage: provider.errorMessage,
              onRetry: provider.loadMapData,
              emptyIcon: Icons.location_off_rounded,
              emptyTitle: 'Belum ada barang di peta',
              emptySubtitle:
                  'Barang tersedia yang memiliki titik koordinat GPS akan tampil di sini.',
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: LatLng(userLoc.lat, userLoc.lng),
                      initialZoom: 13.0,
                      onTap: (_, _) => provider.selectItem(null),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'id.ac.undiksha.swara.swara',
                      ),
                      MarkerLayer(
                        markers: [
                          // Marker posisi pengguna (atau titik fallback Singaraja)
                          Marker(
                            point: LatLng(userLoc.lat, userLoc.lng),
                            width: 36,
                            height: 36,
                            child: const _UserLocationMarker(),
                          ),
                          // Marker setiap barang available (disebar bila koordinat sama)
                          ..._spreadOverlappingMarkers(
                            provider.items,
                            selected?.id,
                          ).map((entry) {
                            final item = entry.item;
                            final isSelected = selected?.id == item.id;
                            return Marker(
                              point: entry.point,
                              width: 104,
                              height: 44,
                              child: _ItemMapMarker(
                                distanceKm: item.distanceKm,
                                isSelected: isSelected,
                                onTap: () {
                                  provider.selectItem(item);
                                  _mapController.move(entry.point, 14.5);
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),

                  // Tombol cepat pusatkan ke posisi pengguna
                  Positioned(
                    top: AppSpacing.md,
                    right: AppSpacing.md,
                    child: SwaraPressable(
                      onTap: () => _recenterToUser(userLoc.lat, userLoc.lng),
                      borderRadius: AppSpacing.inputRadius,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppSpacing.inputRadius,
                          border: Border.all(color: AppColors.border, width: 1),
                        ),
                        child: const Icon(
                          Icons.my_location_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),

                  // Kartu pratinjau barang saat marker diklik
                  Positioned(
                    left: AppSpacing.lg,
                    right: AppSpacing.lg,
                    bottom: AppSpacing.lg,
                    child: AnimatedSwitcher(
                      duration: AppSpacing.animNormal,
                      switchInCurve: AppSpacing.animCurve,
                      switchOutCurve: AppSpacing.animCurve,
                      child: selected != null
                          ? _MapItemPreviewCard(
                              key: ValueKey(selected.id),
                              item: selected,
                              onClose: () => provider.selectItem(null),
                              onViewDetail: () => _openItemDetail(selected),
                            )
                          : const SizedBox.shrink(key: ValueKey('no-selected')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GpsStatusBanner extends StatelessWidget {
  const _GpsStatusBanner({
    required this.isFallback,
    required this.message,
    required this.onRetryLocation,
  });

  final bool isFallback;
  final String message;
  final VoidCallback? onRetryLocation;

  @override
  Widget build(BuildContext context) {
    final bgColor = isFallback ? AppColors.warningSoft : AppColors.primarySoft;
    final borderColor =
        isFallback ? AppColors.warningBorder : AppColors.primaryBorder;
    final fgColor = isFallback ? AppColors.warning : AppColors.primary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(bottom: BorderSide(color: borderColor, width: 1)),
      ),
      child: Row(
        children: [
          Icon(
            isFallback
                ? Icons.location_off_rounded
                : Icons.my_location_rounded,
            size: 18,
            color: fgColor,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (isFallback)
            TextButton(
              onPressed: onRetryLocation,
              style: TextButton.styleFrom(
                foregroundColor: fgColor,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                minimumSize: const Size(0, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Aktifkan'),
            ),
        ],
      ),
    );
  }
}

class _UserLocationMarker extends StatelessWidget {
  const _UserLocationMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primary, width: 2),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 12,
        height: 12,
        decoration: const BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _ItemMapMarker extends StatelessWidget {
  const _ItemMapMarker({
    required this.distanceKm,
    required this.isSelected,
    required this.onTap,
  });

  final double? distanceKm;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected ? AppColors.accent : AppColors.primary;
    final label =
        distanceKm != null ? '${distanceKm!.toStringAsFixed(1)} km' : 'Barang';

    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: isSelected ? 1.08 : 1.0,
        duration: AppSpacing.animFast,
        curve: AppSpacing.animCurve,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: AppSpacing.pillRadius,
                border: Border.all(color: AppColors.surface, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    size: 13,
                    color: AppColors.surface,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.surface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapItemPreviewCard extends StatelessWidget {
  const _MapItemPreviewCard({
    super.key,
    required this.item,
    required this.onClose,
    required this.onViewDetail,
  });

  final ExploreItem item;
  final VoidCallback onClose;
  final VoidCallback onViewDetail;

  SwaraBadgeTone _modeTone() {
    switch (item.primaryMode) {
      case 'barter':
        return SwaraBadgeTone.accent;
      case 'tukar_tambah':
        return SwaraBadgeTone.primary;
      default:
        return SwaraBadgeTone.neutral;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final priceText = item.primaryMode == 'beli'
        ? CurrencyFormatter.formatRupiah(item.estimatedValue)
        : CurrencyFormatter.formatEstimated(item.estimatedValue);

    return SwaraCard(
      onTap: onViewDetail,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thumbnail foto barang
              ClipRRect(
                borderRadius: AppSpacing.inputRadius,
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Hero(
                    tag: 'item-${item.id}',
                    child:
                        item.primaryPhotoUrl != null &&
                            item.primaryPhotoUrl!.isNotEmpty
                        ? Image.network(
                            item.primaryPhotoUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const _MiniPhotoFallback(),
                          )
                        : const _MiniPhotoFallback(),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),

              // Info ringkas (maks. 4 info + privasi terjaga)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium,
                          ),
                        ),
                        InkWell(
                          onTap: onClose,
                          borderRadius: AppSpacing.pillRadius,
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      priceText,
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs + 2),
                    Row(
                      children: [
                        SwaraBadge(
                          label: BusinessRules.transactionModeLabel(
                            item.primaryMode,
                          ),
                          tone: _modeTone(),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Row(
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 13,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 2),
                              Expanded(
                                child: Text(
                                  item.displayLocation,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall,
                                ),
                              ),
                            ],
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
          SwaraButton(
            label: 'Lihat Detail Barang',
            icon: Icons.arrow_forward_rounded,
            onPressed: onViewDetail,
          ),
        ],
      ),
    );
  }
}

class _MiniPhotoFallback extends StatelessWidget {
  const _MiniPhotoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceMuted,
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_rounded,
        size: 24,
        color: AppColors.textSecondary,
      ),
    );
  }
}
