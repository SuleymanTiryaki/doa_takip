import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/service/interstitial_ad_service.dart';
import '../../../core/theme/app_colors.dart';
import '../cubit/machines_cubit.dart';
import '../model/bin_model.dart';
import '../model/machine_model.dart';
import 'machine_detail_view.dart';
import 'machine_maps.dart';
import 'widget/status_badge.dart';

/// Tüm noktaları haritada gösteren ekran.
///
/// İşaretçi rengi durumu gösterir; işarete basınca hazne doluluk
/// yüzdeleriyle bir alt panel açılır.
class MapView extends StatefulWidget {
  const MapView({super.key});

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  GoogleMapController? _controller;

  /// Konum ilk kez geldiğinde kamerayı oraya taşımak için.
  bool _centeredOnUser = false;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  LatLng _initialTarget(MachinesState state) {
    if (state.position != null) {
      return LatLng(state.position!.latitude, state.position!.longitude);
    }
    for (final MachineModel m in state.machines) {
      if (m.hasCoordinates) return LatLng(m.latitude!, m.longitude!);
    }
    return const LatLng(
      AppConstants.fallbackLatitude,
      AppConstants.fallbackLongitude,
    );
  }

  void _maybeCenterOnUser(MachinesState state) {
    final GoogleMapController? controller = _controller;
    if (_centeredOnUser || controller == null || state.position == null) {
      return;
    }
    _centeredOnUser = true;
    controller.animateCamera(
      CameraUpdate.newLatLng(
        LatLng(state.position!.latitude, state.position!.longitude),
      ),
    );
  }

  Set<Marker> _markers(BuildContext context, MachinesState state) {
    return <Marker>{
      for (final MachineModel m in state.categoryMachines)
        if (m.hasCoordinates)
          Marker(
            markerId: MarkerId(m.id),
            position: LatLng(m.latitude!, m.longitude!),
            icon: BitmapDescriptor.defaultMarkerWithHue(markerHue(m.status)),
            // İşletmeler doluluk bildirmiyor; makinelerden ayırt edilsin.
            alpha: m.isMachine ? 1 : 0.7,
            consumeTapEvents: true,
            onTap: () => showMachineMapSheet(context, m),
          ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MachinesCubit, MachinesState>(
      listenWhen: (MachinesState p, MachinesState c) =>
          p.position == null && c.position != null,
      listener: (_, MachinesState state) => _maybeCenterOnUser(state),
      builder: (BuildContext context, MachinesState state) {
        final MachinesCubit cubit = context.read<MachinesCubit>();
        final ThemeData theme = Theme.of(context);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Harita'),
            actions: <Widget>[
              IconButton(
                onPressed: cubit.refresh,
                tooltip: 'Yenile',
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: Stack(
            children: <Widget>[
              GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: _initialTarget(state),
                  zoom: 13,
                ),
                markers: _markers(context, state),
                myLocationEnabled:
                    !state.locationDenied && state.position != null,
                myLocationButtonEnabled: true,
                mapToolbarEnabled: false,
                zoomControlsEnabled: false,
                onMapCreated: (GoogleMapController c) {
                  _controller = c;
                  _maybeCenterOnUser(state);
                },
              ),
              Positioned(
                left: 16,
                right: 16,
                top: 12,
                child: Material(
                  color: theme.cardTheme.color,
                  elevation: 2,
                  borderRadius: BorderRadius.circular(24),
                  child: SegmentedButton<PointCategory>(
                    segments: <ButtonSegment<PointCategory>>[
                      for (final PointCategory c in PointCategory.values)
                        ButtonSegment<PointCategory>(
                          value: c,
                          label: Text(c.label),
                        ),
                    ],
                    selected: <PointCategory>{state.category},
                    onSelectionChanged: (Set<PointCategory> s) =>
                        cubit.setCategory(s.first),
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      selectedBackgroundColor: AppColors.primary,
                      selectedForegroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ),
              // Google logosu sol altta ve görünür kalmalı (kullanım şartları);
              // lejant onun üstünde durur.
              const Positioned(left: 16, bottom: 48, child: _Legend()),
              if (state.isLoading && state.machines.isEmpty)
                const Center(child: CircularProgressIndicator()),
            ],
          ),
        );
      },
    );
  }
}

/// Durum → Google Maps işaretçi tonu (0-360).
double markerHue(MachineStatus status) => switch (status) {
  MachineStatus.available => BitmapDescriptor.hueGreen,
  MachineStatus.busy => BitmapDescriptor.hueOrange,
  MachineStatus.faulty || MachineStatus.maintenance => BitmapDescriptor.hueRed,
  MachineStatus.closed || MachineStatus.offline => BitmapDescriptor.hueAzure,
};

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    const List<(String, Color)> items = <(String, Color)>[
      ('Boşta', Color(0xFF34A853)),
      ('Dolu', Color(0xFFFF9800)),
      ('Arızalı', Color(0xFFEA4335)),
      ('Kapalı / pasif', Color(0xFF4FA3F7)),
    ];

    return Material(
      color: theme.cardTheme.color,
      elevation: 2,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (String label, Color color) in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.location_on, size: 16, color: color),
                    const SizedBox(width: 4),
                    Text(label, style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// İşaretçiye basınca açılan, doluluk yüzdelerini gösteren alt panel.
///
/// Panel kapanınca bir makine kontrolü sayılır. "Detaylar"a geçildiyse
/// sayım detay ekranı kapanınca yapılır; reklam detay açılırken araya girmez.
Future<void> showMachineMapSheet(
  BuildContext context,
  MachineModel machine,
) async {
  final bool? openDetail = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => MachineMapSheet(machine: machine),
  );
  if (!context.mounted) return;

  if (openDetail == true) {
    await openMachineDetail(context, machine);
  } else {
    await InterstitialAdService.instance.onMachineChecked(machine.id);
  }
}

class MachineMapSheet extends StatelessWidget {
  const MachineMapSheet({required this.machine, super.key});

  final MachineModel machine;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final MachineModel m = machine;
    final int? fill = m.fillPercent;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              m.name,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${m.pointType.label} • ${m.locationLabel}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                StatusBadge(status: m.status),
                Text(m.distanceLabel, style: theme.textTheme.bodyMedium),
                Text('•', style: theme.textTheme.bodyMedium),
                Text(m.availabilityLabel, style: theme.textTheme.bodyMedium),
              ],
            ),
            const SizedBox(height: 16),
            if (!m.isMachine)
              Text(
                'Bu nokta bir işletme. İşletmeler hazne doluluğu bildirmiyor.',
                key: const ValueKey<String>('no-fill-info'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else if (m.bins.isEmpty)
              Text(
                'Hazne bilgisi yok.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else ...<Widget>[
              if (fill != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Ortalama doluluk %$fill',
                    key: const ValueKey<String>('avg-fill'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              for (final BinModel bin in m.bins) _BinFillRow(bin: bin),
            ],
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                if (m.hasCoordinates)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => openMachineDirections(context, m),
                      icon: const Icon(Icons.directions_outlined),
                      label: const Text('Yol tarifi'),
                    ),
                  ),
                if (m.hasCoordinates) const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    // Detay, paneli açan ekran tarafından açılır
                    // (bkz. showMachineMapSheet).
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Detaylar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BinFillRow extends StatelessWidget {
  const _BinFillRow({required this.bin});

  final BinModel bin;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = bin.isAccepting
        ? AppColors.available
        : bin.isLikelyFull
        ? AppColors.busy
        : AppColors.maintenance;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(bin.content.icon, size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${bin.content.label} • ${bin.statusLabel}',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Text(
                '%${bin.level}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: bin.level / 100,
              minHeight: 8,
              backgroundColor: theme.dividerColor,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}
