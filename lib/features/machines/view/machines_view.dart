import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../cubit/machines_cubit.dart';
import '../model/machine_model.dart';
import 'machine_detail_view.dart';
import 'widget/empty_state.dart';
import 'widget/filter_bar.dart';
import 'widget/machine_card.dart';
import 'widget/summary_header.dart';

/// Makine listesi ana ekranı.
class MachinesView extends StatelessWidget {
  const MachinesView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MachinesCubit, MachinesState>(
      listenWhen: (MachinesState p, MachinesState c) =>
          p.errorMessage != c.errorMessage && c.errorMessage != null,
      listener: (BuildContext context, MachinesState state) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(state.errorMessage!)));
      },
      builder: (BuildContext context, MachinesState state) {
        final MachinesCubit cubit = context.read<MachinesCubit>();

        return Scaffold(
          body: RefreshIndicator(
            onRefresh: cubit.refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: <Widget>[
                SliverToBoxAdapter(
                  child: SummaryHeader(state: state, onRefresh: cubit.refresh),
                ),
                if (state.locationDenied)
                  SliverToBoxAdapter(
                    child: _Banner(
                      icon: Icons.location_off_outlined,
                      message:
                          'Konum izni kapalı. Mesafe ve yakınlık bildirimleri '
                          'çalışmıyor.',
                      actionLabel: 'İzin ver',
                      onAction: cubit.retryLocation,
                    ),
                  ),
                if (state.isStale)
                  SliverToBoxAdapter(
                    child: _Banner(
                      icon: Icons.cloud_off_outlined,
                      message:
                          'DOA servisine ulaşılamadı. Son alınan veriler '
                          'gösteriliyor.',
                      actionLabel: 'Yenile',
                      onAction: cubit.refresh,
                    ),
                  ),
                if (state.clusteredOnly)
                  SliverToBoxAdapter(
                    child: _Banner(
                      icon: Icons.zoom_out_map,
                      message:
                          'Bu bölge için servis yalnızca özet veri döndürdü. '
                          'Konumuna yaklaştıkça liste dolacak.',
                    ),
                  ),
                SliverToBoxAdapter(
                  child: FilterBar(
                    selected: state.filter,
                    onSelected: cubit.setFilter,
                    onSearch: cubit.search,
                    category: state.category,
                    onCategorySelected: cubit.setCategory,
                  ),
                ),
                // Boş makineler her filtrede en üste sıralandığı için filtre
                // değişince ekranın üstü çoğu zaman aynı kalıyor; bu satır
                // dokunuşun etkisini görünür kılar.
                if (state.visibleMachines.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            _resultLabel(state),
                            key: const ValueKey<String>('result-count'),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          if (state.isTruncated)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'Bölgede ${state.totalInArea} nokta var, en '
                                'yakın ${state.fetchedCount} tanesi gösteriliyor.',
                                key: const ValueKey<String>('truncated-note'),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                _buildBody(context, state, cubit),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Tür ve filtreye göre "kaç sonuç var" satırı.
  String _resultLabel(MachinesState state) {
    final int n = state.visibleMachines.length;
    final int total = state.categoryMachines.length;
    // Ünlü uyumu: "noktadan" ama "makineden", "işletmeden".
    final (String noun, String fromNoun) = switch (state.category) {
      PointCategory.all => ('nokta', 'noktadan'),
      PointCategory.machines => ('makine', 'makineden'),
      PointCategory.businesses => ('işletme', 'işletmeden'),
    };
    return switch (state.filter) {
      MachineFilter.all => '$n $noun',
      MachineFilter.available =>
        '$total $fromNoun $n tanesi şu an kabul ediyor',
      MachineFilter.nearby =>
        '${(AppConstants.defaultNearbyRadius / 1000).round()} km içinde $n $noun',
      MachineFilter.favorites => '$n favori $noun',
    };
  }

  Widget _buildBody(
    BuildContext context,
    MachinesState state,
    MachinesCubit cubit,
  ) {
    if (state.isLoading && state.machines.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: EdgeInsets.only(top: 60),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (state.status == MachinesStatus.failure && state.machines.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyState(
          // Başlık her hata türü için "Bağlantı kurulamadı" diyordu; 400/403
          // gibi bağlantıyla ilgisi olmayan hatalar da internet sorunu gibi
          // görünüyordu. Asıl sebep cubit'in ürettiği mesajda.
          icon: Icons.cloud_off_rounded,
          title: 'Makine bilgileri alınamadı',
          message: state.errorMessage ?? 'Lütfen tekrar dene.',
          actionLabel: 'Tekrar dene',
          onAction: cubit.refresh,
        ),
      );
    }

    final List<MachineModel> machines = state.visibleMachines;

    if (machines.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Sonuç bulunamadı',
          message: state.filter == MachineFilter.available
              ? 'Şu an boş makine yok. Boşalınca sana haber vereceğiz.'
              : 'Farklı bir filtre veya arama dene.',
          actionLabel: 'Filtreyi temizle',
          onAction: () => cubit.setFilter(MachineFilter.all),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      sliver: SliverList.separated(
        itemCount: machines.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (BuildContext context, int index) {
          final MachineModel machine = machines[index];
          return MachineCard(
            machine: machine,
            onFavoriteTap: () => cubit.toggleFavorite(machine.id),
            onTap: () => openMachineDetail(context, machine),
          );
        },
      ),
    );
  }
}

/// Liste üstünde gösterilen turuncu uyarı şeridi.
class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: Colors.orange),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: theme.textTheme.bodySmall)),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}
