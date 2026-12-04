import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../cubit/machines_cubit.dart';

/// Filtre çipleri ve arama alanı.
class FilterBar extends StatelessWidget {
  const FilterBar({
    required this.selected,
    required this.onSelected,
    required this.onSearch,
    this.category = PointCategory.all,
    this.onCategorySelected,
    super.key,
  });

  final MachineFilter selected;
  final ValueChanged<MachineFilter> onSelected;
  final PointCategory category;
  final ValueChanged<PointCategory>? onCategorySelected;
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: TextField(
            onChanged: onSearch,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Makine veya konum ara',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        if (onCategorySelected != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<PointCategory>(
                segments: <ButtonSegment<PointCategory>>[
                  for (final PointCategory c in PointCategory.values)
                    ButtonSegment<PointCategory>(
                      value: c,
                      label: Text(c.label),
                    ),
                ],
                selected: <PointCategory>{category},
                onSelectionChanged: (Set<PointCategory> s) =>
                    onCategorySelected!(s.first),
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppColors.primary,
                  selectedForegroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: MachineFilter.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (BuildContext context, int index) {
              final MachineFilter filter = MachineFilter.values[index];
              final bool isActive = filter == selected;
              return ChoiceChip(
                label: Text(filter.label),
                selected: isActive,
                onSelected: (_) => onSelected(filter),
                showCheckmark: false,
                backgroundColor: theme.cardTheme.color,
                selectedColor: AppColors.primary,
                labelStyle: theme.textTheme.labelMedium?.copyWith(
                  color: isActive
                      ? Colors.white
                      : theme.colorScheme.onSurfaceVariant,
                ),
                side: BorderSide(
                  color: isActive ? AppColors.primary : theme.dividerColor,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
