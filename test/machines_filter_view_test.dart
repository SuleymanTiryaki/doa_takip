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

MachineModel _machine(String id, {required bool available}) =>
    MachineModel.fromJson(
      rvmFixture(id: id, name: id, bins: available ? mixedBins : fullBins),
    );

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
}
