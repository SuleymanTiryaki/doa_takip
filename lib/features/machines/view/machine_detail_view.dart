import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/service/interstitial_ad_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widget/banner_ad_slot.dart';
import '../cubit/machines_cubit.dart';
import '../model/bin_model.dart';
import '../model/machine_model.dart';
import '../model/opening_hours.dart';
import 'machine_maps.dart';
import 'widget/status_badge.dart';

/// Detay ekranını açar; kullanıcı geri döndüğünde bunu bir makine
/// kontrolü sayar (gerekirse geçiş reklamı burada, ekran kapanınca çıkar).
Future<void> openMachineDetail(BuildContext context, MachineModel machine) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => MachineDetailView(machine: machine)),
  );
  await InterstitialAdService.instance.onMachineChecked(machine.id);
}

/// Tek bir makinenin detay ekranı.
class MachineDetailView extends StatelessWidget {
  const MachineDetailView({required this.machine, super.key});

  final MachineModel machine;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MachinesCubit, MachinesState>(
      builder: (BuildContext context, MachinesState state) {
        // Liste güncellendikçe detay da tazelensin.
        final MachineModel m = state.machines.firstWhere(
          (MachineModel e) => e.id == machine.id,
          orElse: () => machine,
        );
        final ThemeData theme = Theme.of(context);

        return Scaffold(
          appBar: AppBar(title: Text(m.name)),
          bottomNavigationBar: const BannerAdSlot(),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: <Widget>[
              _HeroCard(machine: m),
              const SizedBox(height: 16),
              _Section(
                title: 'Durum bilgisi',
                children: <Widget>[
                  _Row(label: 'Durum', child: StatusBadge(status: m.status)),
                  _Row(
                    label: 'Kabul eden',
                    value: m.bins.isEmpty
                        ? '—'
                        : '${m.availableSlots} / ${m.totalSlots} hazne',
                  ),
                  _Row(label: 'Şu an', value: m.availabilityLabel),
                  _Row(label: 'Uzaklık', value: m.distanceLabel),
                ],
              ),
              if (m.bins.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                _Section(
                  title: 'Hazneler',
                  children: <Widget>[
                    for (final BinModel bin in m.bins)
                      _Row(
                        label: bin.content.label,
                        child: _BinStatus(bin: bin),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              _Section(
                title: 'Konum',
                children: <Widget>[
                  _Row(label: 'Tür', value: m.pointType.label),
                  _Row(label: 'İlçe', value: m.locationLabel),
                  _Row(label: 'Adres', value: m.address ?? '—'),
                  _Row(label: 'Ambalaj', value: m.contentLabel),
                  if (m.hasCoordinates)
                    _Row(
                      label: 'Koordinat',
                      value:
                          '${m.latitude!.toStringAsFixed(5)}, '
                          '${m.longitude!.toStringAsFixed(5)}',
                    ),
                  if (m.hasCoordinates)
                    _MapAction(
                      icon: Icons.map_outlined,
                      label: 'Haritada göster',
                      onTap: () => showMachineOnMap(context, m),
                    ),
                ],
              ),
              if (!m.openingHours.isEmpty) ...<Widget>[
                const SizedBox(height: 16),
                _Section(
                  title: 'Çalışma saatleri',
                  children: <Widget>[
                    for (final DaySchedule day in m.openingHours.days)
                      _Row(label: day.dayLabel, value: day.rangeLabel),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: m.hasCoordinates
                    ? () => openMachineDirections(context, m)
                    : null,
                icon: const Icon(Icons.directions_outlined),
                label: Text(
                  m.hasCoordinates
                      ? 'Yol tarifi al'
                      : 'Konum bilgisi paylaşılmıyor',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () =>
                    context.read<MachinesCubit>().toggleFavorite(m.id),
                icon: Icon(m.isFavorite ? Icons.star : Icons.star_border),
                label: Text(
                  m.isFavorite ? 'Favorilerden çıkar' : 'Favorilere ekle',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                m.isFavorite
                    ? 'Bu makine boşaldığında mesafeden bağımsız bildirim alırsın.'
                    : 'Favorilere eklersen uzakta olsan bile bildirim gönderilir.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Konum bölümünün altındaki "Haritada göster" satırı.
class _MapAction extends StatelessWidget {
  const _MapAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              Icons.open_in_new,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.machine});

  final MachineModel machine;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            machine.hasFreeSlot ? 'Şu an müsait' : machine.status.label,
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 6),
          Text(
            machine.hasFreeSlot && machine.bins.isNotEmpty
                ? '${machine.availableSlots} hazne uygun'
                : machine.availabilityLabel,
            style: theme.textTheme.displaySmall?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              const Icon(Icons.place_outlined, color: Colors.white, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${machine.locationLabel} • ${machine.distanceLabel}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tek bir haznenin doluluk oranı ve kabul durumu.
class _BinStatus extends StatelessWidget {
  const _BinStatus({required this.bin});

  final BinModel bin;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = bin.isAccepting ? AppColors.available : AppColors.busy;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          '%${bin.level}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(
            bin.statusLabel,
            style: theme.textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: theme.cardTheme.color,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, this.value, this.child});

  final String label;
  final String? value;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child:
                  child ??
                  Text(
                    value ?? '—',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
