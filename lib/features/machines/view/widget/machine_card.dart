import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../model/bin_model.dart';
import '../../model/machine_model.dart';
import '../machine_maps.dart';
import 'status_badge.dart';

/// Listede tek bir makineyi gösteren kart.
class MachineCard extends StatelessWidget {
  const MachineCard({
    required this.machine,
    this.onTap,
    this.onFavoriteTap,
    super.key,
  });

  final MachineModel machine;
  final VoidCallback? onTap;
  final VoidCallback? onFavoriteTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isFree = machine.hasFreeSlot;

    return Material(
      color: theme.cardTheme.color,
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(
              color: isFree
                  ? AppColors.available.withValues(alpha: 0.45)
                  : theme.dividerColor,
              width: isFree ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _Avatar(status: machine.status),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          machine.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.place_outlined,
                              size: 14,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                machine.isMachine
                                    ? machine.locationLabel
                                    : 'İşletme • ${machine.locationLabel}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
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
                  IconButton(
                    onPressed: onFavoriteTap,
                    visualDensity: VisualDensity.compact,
                    tooltip: machine.isFavorite
                        ? 'Favorilerden çıkar'
                        : 'Favorilere ekle',
                    icon: Icon(
                      machine.isFavorite ? Icons.star : Icons.star_border,
                      color: machine.isFavorite
                          ? AppColors.busy
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  StatusBadge(status: machine.status),
                  const SizedBox(width: 8),
                  _InfoPill(
                    icon: Icons.near_me_outlined,
                    text: machine.distanceLabel,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _InfoPill(
                      icon: machine.isFromCache
                          ? Icons.history
                          : Icons.schedule,
                      // Önbellekten gelen kayıt kapsama dışında: gösterilen
                      // durum en son görüldüğü andan kalma.
                      text: machine.isFromCache
                          ? 'Son bilinen durum'
                          : machine.availabilityLabel,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _SlotBar(machine: machine),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.status});

  final MachineStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(Icons.recycling, color: status.color, size: 24),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// Hazne başına doluluk oranını gösteren ince çubuklar.
class _SlotBar extends StatelessWidget {
  const _SlotBar({required this.machine});

  final MachineModel machine;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    if (machine.bins.isEmpty) {
      return Text(
        'Hazne doluluk bilgisi paylaşılmıyor',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              'Kabul eden hazne',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              '${machine.availableSlots} / ${machine.totalSlots}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: machine.hasFreeSlot
                    ? AppColors.available
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            for (final BinModel bin in machine.bins) ...<Widget>[
              Expanded(child: _BinGauge(bin: bin)),
              if (bin != machine.bins.last) const SizedBox(width: 8),
            ],
          ],
        ),
      ],
    );
  }
}

/// Tek bir haznenin türü, doluluk çubuğu ve kabul durumu.
class _BinGauge extends StatelessWidget {
  const _BinGauge({required this.bin});

  final BinModel bin;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = bin.isAccepting ? AppColors.available : AppColors.busy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(bin.content.icon, size: 12, color: color),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                bin.content.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          // Çubuk doluluğu gösterir: doluysa kırmızıya yakın ve tam dolu.
          child: LinearProgressIndicator(
            value: bin.level / 100,
            minHeight: 6,
            backgroundColor: theme.dividerColor,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
