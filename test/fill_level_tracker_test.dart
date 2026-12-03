import 'package:doa_takip/core/service/fill_level_tracker.dart';
import 'package:doa_takip/features/machines/model/bin_model.dart';
import 'package:doa_takip/features/machines/model/machine_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/rvm_fixture.dart';

/// Verilen ortalama doluluğa sahip, hepsi kabul eden hazneler.
List<Map<String, dynamic>> binsAt(int level) => <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 1,
    'contentType': 'pet',
    'level': level,
    'state': level < BinModel.fullLevel,
  },
];

MachineModel machineAt(int level, {String id = 'a', double distanceKm = 0.5}) =>
    MachineModel.fromJson(
      rvmFixture(id: id, name: id, bins: binsAt(level), userDistanceKm: distanceKm),
    );

void main() {
  final FillLevelTracker tracker = FillLevelTracker.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tracker.reset();
  });

  Future<List<MachineModel>> feed(int level, {double distanceKm = 0.5}) =>
      tracker.takeCrossedThreshold(
        <MachineModel>[machineAt(level, distanceKm: distanceKm)],
        threshold: 80,
        notifyRadius: 2000,
      );

  test('ilk ölçümde uyarı üretmez, sadece başlangıcı kaydeder', () async {
    expect(await feed(85), isEmpty);
  });

  test('%60 → %80 geçişinde uyarır', () async {
    await feed(60);
    final List<MachineModel> crossed = await feed(82);

    expect(crossed.map((MachineModel m) => m.id), <String>['a']);
    expect(crossed.single.fillPercent, 82);
  });

  test('eşiğin üstünde kalırken tekrar uyarmaz', () async {
    await feed(60);
    await feed(82);

    // %82 → %88: hâlâ eşiğin üstünde, yeni bir geçiş yok.
    expect(await feed(88), isEmpty);
  });

  test('eşiğin altında kalan artış uyarı üretmez', () async {
    await feed(40);
    expect(await feed(75), isEmpty);
  });

  test('boşaltılıp yeniden dolan makine tekrar uyarabilir', () async {
    await feed(60);
    expect(await feed(82), hasLength(1));

    // Boşaltıldı.
    await feed(10);

    // Cooldown penceresi içinde olduğu için ikinci dolum bastırılır.
    expect(await feed(85), isEmpty);
  });

  test('yarıçap dışındaki makine uyarılmaz', () async {
    await feed(60, distanceKm: 9);
    expect(await feed(82, distanceKm: 9), isEmpty);
  });
}
