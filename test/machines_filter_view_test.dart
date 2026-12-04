import 'package:doa_takip/core/constants/app_constants.dart';
import 'package:doa_takip/core/service/location_service.dart';
import 'package:doa_takip/core/theme/app_theme.dart';
import 'package:doa_takip/features/machines/cubit/machines_cubit.dart';
import 'package:doa_takip/features/machines/model/machine_model.dart';
import 'package:doa_takip/features/machines/service/i_machine_service.dart';
import 'package:doa_takip/features/machines/view/machines_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/rvm_fixture.dart';

class _NoLocation extends LocationService {
  @override
  Future<bool> ensurePermission() async => false;

  @override
  Future<Position?> getCurrentPosition() async => null;

  @override
  Stream<Position> watchPosition({int distanceFilter = 50}) =>
      const Stream<Position>.empty();
}

class _FixedService implements IMachineService {
  _FixedService(this.machines);

  final List<MachineModel> machines;

  @override
  Future<MachineSearchResult> search({
    required double latitude,
    required double longitude,
    double radiusMeters = AppConstants.defaultSearchRadius,
    double? userLatitude,
    double? userLongitude,
    bool forceRefresh = false,
  }) async => MachineSearchResult(machines: machines, fetchedAt: DateTime.now());

  @override
  Future<MachineModel?> fetchMachine(String id) async => null;
}

MachineModel _machine(
  String id, {
  required bool available,
  String pointType = 'dim',
}) => MachineModel.fromJson(
  rvmFixture(
    id: id,
    name: id,
    bins: available ? mixedBins : fullBins,
    pointType: pointType,
  ),
);

Future<MachinesCubit> _pump(WidgetTester tester, List<MachineModel> list) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    PrefKeys.notificationsEnabled: false,
  });
  final MachinesCubit cubit = MachinesCubit(
    service: _FixedService(list),
    locationService: _NoLocation(),
    initialRetryDelays: const <Duration>[Duration.zero, Duration.zero],
  );
  await tester.runAsync(cubit.initialize);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: BlocProvider<MachinesCubit>.value(
        value: cubit,
        child: const MachinesView(),
      ),
    ),
  );
  await tester.pump();
  return cubit;
}

String _label(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey<String>('result-count')))
    .data!;

void main() {
  // Boş makineler en üste sıralandığından "Boşta"ya geçince ekranın üstü
  // değişmiyor ve dokunuş işe yaramamış gibi görünüyordu. Sonuç satırı
  // her filtre değişiminde görünür bir fark yaratmalı.
  testWidgets('filtre çipine dokununca sonuç satırı güncellenir', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrefKeys.notificationsEnabled: false,
    });
    final MachinesCubit cubit = MachinesCubit(
      service: _FixedService(<MachineModel>[
        _machine('a', available: true),
        _machine('b', available: true),
        _machine('c', available: false),
      ]),
      locationService: _NoLocation(),
      initialRetryDelays: const <Duration>[Duration.zero, Duration.zero],
    );
    await tester.runAsync(cubit.initialize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<MachinesCubit>.value(
          value: cubit,
          child: const MachinesView(),
        ),
      ),
    );
    await tester.pump();

    String label() =>
        tester.widget<Text>(find.byKey(const ValueKey<String>('result-count'))).data!;

    expect(label(), '3 nokta');

    await tester.tap(find.widgetWithText(ChoiceChip, MachineFilter.available.label));
    await tester.pump();
    expect(cubit.state.filter, MachineFilter.available);
    expect(label(), '3 noktadan 2 tanesi şu an kabul ediyor');

    await tester.tap(find.widgetWithText(ChoiceChip, MachineFilter.all.label));
    await tester.pump();
    expect(label(), '3 nokta');

    await cubit.close();
  });

  testWidgets('Makineler / İşletmeler seçimi listeyi türe göre ayırır', (
    WidgetTester tester,
  ) async {
    final MachinesCubit cubit = await _pump(tester, <MachineModel>[
      _machine('dim-bos', available: true),
      _machine('dim-dolu', available: false),
      _machine('bufe', available: true, pointType: 'min'),
      _machine('sdm', available: true, pointType: 'sdm'),
    ]);

    expect(_label(tester), '4 nokta');

    await tester.tap(find.text(PointCategory.machines.label));
    await tester.pump();
    expect(cubit.state.category, PointCategory.machines);
    expect(
      cubit.state.visibleMachines.map((MachineModel m) => m.id),
      unorderedEquals(<String>['dim-bos', 'dim-dolu']),
    );
    expect(_label(tester), '2 makine');

    // Tür ve durum filtresi birlikte uygulanır.
    await tester.tap(find.widgetWithText(ChoiceChip, MachineFilter.available.label));
    await tester.pump();
    expect(_label(tester), '2 makineden 1 tanesi şu an kabul ediyor');

    await tester.tap(find.text(PointCategory.businesses.label));
    await tester.pump();
    expect(
      cubit.state.visibleMachines.map((MachineModel m) => m.id),
      unorderedEquals(<String>['bufe', 'sdm']),
    );
    expect(_label(tester), '2 işletmeden 2 tanesi şu an kabul ediyor');
    expect(find.textContaining('İşletme • '), findsWidgets);

    await cubit.close();
  });
}
