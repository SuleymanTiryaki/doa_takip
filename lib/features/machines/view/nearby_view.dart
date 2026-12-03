import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../cubit/machines_cubit.dart';
import '../model/machine_model.dart';
import 'machine_detail_view.dart';
import 'machine_maps.dart';
import 'widget/empty_state.dart';
import 'widget/status_badge.dart';

/// Konuma göre en yakın makineleri sıralayan ekran.
class NearbyView extends StatelessWidget {
  const NearbyView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MachinesCubit, MachinesState>(
      builder: (BuildContext context, MachinesState state) {
        final MachinesCubit cubit = context.read<MachinesCubit>();

        final List<MachineModel> nearby =
            state.machines
                .where((MachineModel m) => m.distanceMeters != null)
                .toList()
              ..sort(
                (MachineModel a, MachineModel b) =>
                    a.distanceMeters!.compareTo(b.distanceMeters!),
              );

        return Scaffold(
          appBar: AppBar(
            title: const Text('Yakınımda'),
            actions: <Widget>[
              IconButton(
                onPressed: cubit.refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: state.locationDenied || nearby.isEmpty
              ? EmptyState(
                  icon: Icons.location_searching,
                  title: state.locationDenied
                      ? 'Konum izni gerekli'
                      : 'Yakında makine bulunamadı',
                  message: state.locationDenied
                      ? 'Yakınındaki boş makineleri görebilmek için konum '
                            'iznine ihtiyacımız var.'
                      : 'Konumuna yakın kayıtlı bir makine yok.',
                  actionLabel: state.locationDenied ? 'İzin ver' : 'Yenile',
                  onAction: state.locationDenied
                      ? cubit.retryLocation
                      : cubit.refresh,
                )
              : RefreshIndicator(
                  onRefresh: cubit.refresh,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    itemCount: nearby.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext context, int index) =>
                        _NearbyTile(machine: nearby[index], rank: index + 1),
                  ),
                ),
        );
      },
    );
  }
}

class _NearbyTile extends StatelessWidget {
  const _NearbyTile({required this.machine, required this.rank});

  final MachineModel machine;
  final int rank;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool inRange =
        (machine.distanceMeters ?? double.maxFinite) <=
        AppConstants.defaultNearbyRadius;

    return Material(
      color: theme.cardTheme.color,
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MachineDetailView(machine: machine),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: inRange
                      ? AppColors.primary.withValues(alpha: 0.12)
                      : theme.dividerColor.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$rank',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: inRange
                        ? AppColors.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      machine.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${machine.locationLabel} • ${machine.distanceLabel}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(status: machine.status, compact: true),
              if (machine.hasCoordinates)
                IconButton(
                  onPressed: () => openMachineDirections(context, machine),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Yol tarifi al',
                  icon: const Icon(
                    Icons.directions_outlined,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
