import 'package:doa_takip/core/constants/app_constants.dart';
import 'package:doa_takip/core/service/location_service.dart';
import 'package:doa_takip/core/service/notification_service.dart';
import 'package:doa_takip/features/machines/cubit/machines_cubit.dart';
import 'package:doa_takip/features/machines/model/machine_model.dart';
import 'package:doa_takip/features/machines/service/i_machine_service.dart';
import 'package:doa_takip/features/settings/service/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/rvm_fixture.dart';

/// Cubit → AvailabilityTracker → NotificationService zincirinin, gerçek bir
/// "dolu → boş" geçişinde bildirimi gerçekten tetiklediğini doğrular.

class _NoLocation extends LocationService {
  @override
  Future<bool> ensurePermission() async => false;

  @override
  Future<Position?> getCurrentPosition() async => null;

  @override
  Stream<Position> watchPosition({int distanceFilter = 50}) =>
      const Stream<Position>.empty();
}

/// Her `search` çağrısında sıradaki senaryo adımını döner.
class _ScriptedService implements IMachineService {
  _ScriptedService(this.steps);

  final List<List<MachineModel>> steps;
  int _i = 0;

  @override
  Future<MachineSearchResult> search({
    required double latitude,
    required double longitude,
    double radiusMeters = AppConstants.defaultSearchRadius,
    double? userLatitude,
    double? userLongitude,
    bool forceRefresh = false,
  }) async {
    final List<MachineModel> machines =
        steps[_i < steps.length ? _i : steps.length - 1];
    _i++;
    return MachineSearchResult(machines: machines, fetchedAt: DateTime.now());
  }

  @override
  Future<MachineModel?> fetchMachine(String id) async => null;
}

/// Platform kanalına gitmeden hangi bildirimlerin istendiğini kaydeder.
class _SpyNotifications implements NotificationService {
  final List<List<String>> available = <List<String>>[];

  @override
  Future<void> notifyManyAvailable(List<MachineModel> machines) async {
    if (machines.isNotEmpty) {
      available.add(machines.map((MachineModel m) => m.id).toList());
    }
  }

  @override
  Future<void> notifyManyFillingUp(List<MachineModel> machines) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

MachineModel _machine(
  String id, {
  required bool available,
  double distanceKm = 0.5,
}) => MachineModel.fromJson(
  rvmFixture(
    id: id,
    name: id,
    bins: available ? mixedBins : fullBins,
    userDistanceKm: distanceKm,
  ),
);

Future<_SpyNotifications> _run(
  List<List<MachineModel>> steps, {
  Map<String, Object> prefs = const <String, Object>{},
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    PrefKeys.fillWarningEnabled: false,
    ...prefs,
  });
  // SettingsService prefs örneğini önbellekte tutuyor; testler arası sızmasın.
  await SettingsService.instance.reload();
  final _SpyNotifications spy = _SpyNotifications();
  final MachinesCubit cubit = MachinesCubit(
    service: _ScriptedService(steps),
    locationService: _NoLocation(),
    notificationService: spy,
    initialRetryDelays: const <Duration>[Duration.zero, Duration.zero],
  );

  await cubit.initialize();
  for (int i = 1; i < steps.length; i++) {
    await cubit.refresh();
  }
  await cubit.close();
  return spy;
}

void main() {
  test('dolu makine boşalınca bildirim gönderilir', () async {
    final _SpyNotifications spy = await _run(<List<MachineModel>>[
      <MachineModel>[_machine('a', available: false)],
      <MachineModel>[_machine('a', available: true)],
    ]);

    expect(spy.available, <List<String>>[
      <String>['a'],
    ]);
  });

  test('hep boş olan makine için bildirim gönderilmez', () async {
    final _SpyNotifications spy = await _run(<List<MachineModel>>[
      <MachineModel>[_machine('a', available: true)],
      <MachineModel>[_machine('a', available: true)],
    ]);

    expect(spy.available, isEmpty);
  });

  test('bildirim yarıçapı dışındaki makine için gönderilmez', () async {
    final _SpyNotifications spy = await _run(
      <List<MachineModel>>[
        <MachineModel>[_machine('a', available: false, distanceKm: 5)],
        <MachineModel>[_machine('a', available: true, distanceKm: 5)],
      ],
      prefs: <String, Object>{PrefKeys.notifyRadius: 2000.0},
    );

    expect(spy.available, isEmpty);
  });

  test('bildirimler kapalıyken gönderilmez', () async {
    final _SpyNotifications spy = await _run(
      <List<MachineModel>>[
        <MachineModel>[_machine('a', available: false)],
        <MachineModel>[_machine('a', available: true)],
      ],
      prefs: <String, Object>{PrefKeys.notificationsEnabled: false},
    );

    expect(spy.available, isEmpty);
  });

  test('dolu → boş → dolu → boş: cooldown ikinci bildirimi engeller', () async {
    final _SpyNotifications spy = await _run(<List<MachineModel>>[
      <MachineModel>[_machine('a', available: false)],
      <MachineModel>[_machine('a', available: true)],
      <MachineModel>[_machine('a', available: false)],
      <MachineModel>[_machine('a', available: true)],
    ]);

    expect(spy.available, <List<String>>[
      <String>['a'],
    ]);
  });
}
