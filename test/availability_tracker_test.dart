import 'package:doa_takip/core/service/availability_tracker.dart';
import 'package:doa_takip/features/machines/model/machine_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/rvm_fixture.dart';

MachineModel machine({
  required String id,
  required bool available,
  double distanceKm = 0.5,
  bool open = true,
}) {
  return MachineModel.fromJson(
    rvmFixture(
      id: id,
      name: id,
      bins: available ? mixedBins : fullBins,
      userDistanceKm: distanceKm,
      // Kapalı senaryosu: bugün hiç açılmayan bir takvim.
      weeklySchedule: open ? null : closedSchedule,
    ),
  );
}

void main() {
  final AvailabilityTracker tracker = AvailabilityTracker.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tracker.reset();
  });

  test('ilk çalıştırmada bildirim üretmez, yalnızca durumu kaydeder', () async {
    final List<MachineModel> result = await tracker.takeNewlyAvailable(
      <MachineModel>[machine(id: 'a', available: true)],
      notifyRadius: 2000,
    );

    expect(result, isEmpty);
  });

  test('dolu makine boşalınca bildirim listesine girer', () async {
    await tracker.takeNewlyAvailable(<MachineModel>[
      machine(id: 'a', available: false),
    ], notifyRadius: 2000);

    final List<MachineModel> result = await tracker.takeNewlyAvailable(
      <MachineModel>[machine(id: 'a', available: true)],
      notifyRadius: 2000,
    );

    expect(result.map((MachineModel m) => m.id), <String>['a']);
  });

  test('zaten boş olan makine için tekrar bildirim üretmez', () async {
    await tracker.takeNewlyAvailable(<MachineModel>[
      machine(id: 'a', available: false),
    ], notifyRadius: 2000);
    await tracker.takeNewlyAvailable(<MachineModel>[
      machine(id: 'a', available: true),
    ], notifyRadius: 2000);

    final List<MachineModel> again = await tracker.takeNewlyAvailable(
      <MachineModel>[machine(id: 'a', available: true)],
      notifyRadius: 2000,
    );

    expect(again, isEmpty);
  });

  test('cooldown süresi dolmadan aynı makine iki kez bildirilmez', () async {
    // boş → dolu → boş döngüsü cooldown içinde ikinci bildirimi engellemeli.
    await tracker.takeNewlyAvailable(<MachineModel>[
      machine(id: 'a', available: false),
    ], notifyRadius: 2000);

    final List<MachineModel> first = await tracker.takeNewlyAvailable(
      <MachineModel>[machine(id: 'a', available: true)],
      notifyRadius: 2000,
    );
    await tracker.takeNewlyAvailable(<MachineModel>[
      machine(id: 'a', available: false),
    ], notifyRadius: 2000);
    final List<MachineModel> second = await tracker.takeNewlyAvailable(
      <MachineModel>[machine(id: 'a', available: true)],
      notifyRadius: 2000,
    );

    expect(first, hasLength(1));
    expect(second, isEmpty);
  });

  test('yarıçap dışındaki makine bildirilmez', () async {
    await tracker.takeNewlyAvailable(<MachineModel>[
      machine(id: 'a', available: false, distanceKm: 9),
    ], notifyRadius: 2000);

    final List<MachineModel> result = await tracker.takeNewlyAvailable(
      <MachineModel>[machine(id: 'a', available: true, distanceKm: 9)],
      notifyRadius: 2000,
    );

    expect(result, isEmpty);
  });

  group('çalışma saatleri', () {
    test('kapalı makine bildirim üretmez', () async {
      await tracker.takeNewlyAvailable(<MachineModel>[
        machine(id: 'a', available: false, open: false),
      ], notifyRadius: 2000);

      final List<MachineModel> result = await tracker.takeNewlyAvailable(
        <MachineModel>[machine(id: 'a', available: true, open: false)],
        notifyRadius: 2000,
      );

      expect(result, isEmpty);
    });

    // Asıl hata: kapanışta makine "dolu" damgası yiyordu, sabah açılışta da
    // hiçbir şey boşalmadığı hâlde "yeniden açıldı" bildirimi çıkıyordu.
    test('gece kapanıp sabah açılan makine sahte bildirim üretmez', () async {
      // Gündüz: makine açık ve kabul ediyor.
      await tracker.takeNewlyAvailable(<MachineModel>[
        machine(id: 'a', available: true),
      ], notifyRadius: 2000);

      // Gece: aynı makine kapalı. Durumu korunmalı, sıfırlanmamalı.
      await tracker.takeNewlyAvailable(<MachineModel>[
        machine(id: 'a', available: true, open: false),
      ], notifyRadius: 2000);

      // Sabah: yeniden açıldı ama hazne durumu değişmedi.
      final List<MachineModel> morning = await tracker.takeNewlyAvailable(
        <MachineModel>[machine(id: 'a', available: true)],
        notifyRadius: 2000,
      );

      expect(morning, isEmpty);
    });

    test('kapalıyken boşalan makine açılışta bildirilir', () async {
      // Gündüz dolu.
      await tracker.takeNewlyAvailable(<MachineModel>[
        machine(id: 'a', available: false),
      ], notifyRadius: 2000);

      // Gece boşaltıldı ama kapalı: henüz bildirim yok.
      final List<MachineModel> atNight = await tracker.takeNewlyAvailable(
        <MachineModel>[machine(id: 'a', available: true, open: false)],
        notifyRadius: 2000,
      );

      // Sabah açıldı: gerçek bir geçiş olduğu için bildirilmeli.
      final List<MachineModel> morning = await tracker.takeNewlyAvailable(
        <MachineModel>[machine(id: 'a', available: true)],
        notifyRadius: 2000,
      );

      expect(atNight, isEmpty);
      expect(morning.map((MachineModel m) => m.id), <String>['a']);
    });
  });

  test('favori makine mesafeden bağımsız bildirilir', () async {
    await tracker.takeNewlyAvailable(<MachineModel>[
      machine(id: 'a', available: false, distanceKm: 9),
    ], notifyRadius: 2000);

    final List<MachineModel> result = await tracker.takeNewlyAvailable(
      <MachineModel>[machine(id: 'a', available: true, distanceKm: 9)],
      notifyRadius: 2000,
      favoriteIds: <String>{'a'},
    );

    expect(result.map((MachineModel m) => m.id), <String>['a']);
  });
}
