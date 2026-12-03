import 'package:doa_takip/features/machines/model/bin_model.dart';
import 'package:doa_takip/features/machines/model/machine_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/rvm_fixture.dart';

void main() {
  group('MachineModel.fromJson', () {
    test('DOA kaydının temel alanlarını okur', () {
      final MachineModel m = MachineModel.fromJson(rvmFixture());

      expect(m.id, 'd1bfaed7-f391-4a61-8756-32556a89a35a');
      expect(m.name, 'Palandöken Belediyesi');
      expect(m.pointType, PointType.dim);
      expect(m.latitude, closeTo(39.8938, 0.001));
      expect(m.contentTypes, contains(BinContent.pet));
      expect(m.openingClosingHours, "17:00 'da kapanıyor");
    });

    test('adresin sonundan il ve ilçeyi ayırır', () {
      final MachineModel m = MachineModel.fromJson(rvmFixture());

      expect(m.province, 'ERZURUM');
      expect(m.district, 'PALANDÖKEN');
      expect(m.locationLabel, 'PALANDÖKEN, ERZURUM');
    });

    test('userDistanceKm alanını metreye çevirir', () {
      final MachineModel m = MachineModel.fromJson(rvmFixture());

      expect(m.distanceMeters, closeTo(514.5, 0.1));
      expect(m.distanceLabel, '515 m');
    });

    test('kabul eden hazneleri boş yer olarak sayar', () {
      final MachineModel m = MachineModel.fromJson(rvmFixture());

      expect(m.totalSlots, 3);
      expect(m.availableSlots, 2);
      expect(m.status, MachineStatus.available);
      expect(m.hasFreeSlot, isTrue);
    });

    test('tüm hazneler kabul etmiyorsa durum dolu olur', () {
      final MachineModel m = MachineModel.fromJson(rvmFixture(bins: fullBins));

      expect(m.status, MachineStatus.busy);
      expect(m.hasFreeSlot, isFalse);
      expect(m.availabilityLabel, 'Hazneler dolu');
    });

    // "Aktif" görünen ama kabul etmeyen makine: hazneler dolu değilse
    // dolulukla açıklanamaz, arıza şüphesi vardır.
    test('dolu olmadığı hâlde kabul etmeyen makine arızalı sayılır', () {
      final MachineModel m = MachineModel.fromJson(
        rvmFixture(
          bins: <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'contentType': 'pet',
              'level': 12,
              'state': false,
            },
            <String, dynamic>{
              'id': 2,
              'contentType': 'glass',
              'level': 40,
              'state': false,
            },
          ],
        ),
      );

      expect(m.status, MachineStatus.faulty);
      expect(m.hasFreeSlot, isFalse);
      expect(m.availabilityLabel, 'Aktif görünüyor ama kabul etmiyor');
      expect(m.bins.every((BinModel b) => b.isLikelyFaulty), isTrue);
    });

    test('bir hazne gerçekten doluysa arıza değil dolu sayılır', () {
      final MachineModel m = MachineModel.fromJson(rvmFixture(bins: fullBins));

      expect(m.status, MachineStatus.busy);
    });

    test('ortalama doluluk yüzdesi hesaplanır', () {
      final MachineModel m = MachineModel.fromJson(
        rvmFixture(
          bins: <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'contentType': 'pet',
              'level': 70,
              'state': true,
            },
            <String, dynamic>{
              'id': 2,
              'contentType': 'glass',
              'level': 90,
              'state': false,
            },
          ],
        ),
      );

      expect(m.fillPercent, 80);
    });

    test('status kodları kılavuz 5.1 tablosuna göre eşlenir', () {
      MachineStatus statusFor(int code) =>
          MachineModel.fromJson(rvmFixture(status: code)).status;

      expect(statusFor(2), MachineStatus.closed);
      expect(statusFor(3), MachineStatus.maintenance);
      expect(statusFor(4), MachineStatus.offline);
    });

    test('active=false her durumda pasif kabul edilir', () {
      final MachineModel m = MachineModel.fromJson(
        rvmFixture(status: 1, active: false),
      );

      expect(m.status, MachineStatus.offline);
      expect(m.hasFreeSlot, isFalse);
    });

    test('çalışma saatleri dışındaki makine kullanılabilir sayılmaz', () {
      // Yalnızca 03:00-03:30 arası açık bir takvim kurgulanıyor.
      final MachineModel m = MachineModel.fromJson(
        rvmFixture(weeklySchedule: scheduleBetween('03:00:00', '03:30:00')),
      );

      final DateTime now = DateTime.now();
      final bool inWindow = now.hour == 3 && now.minute < 30;

      expect(m.status, MachineStatus.available);
      expect(m.isOpenNow, inWindow);
      expect(m.hasFreeSlot, inWindow);
    });

    test('takvim yoksa saat koşulu aranmaz', () {
      final MachineModel m = MachineModel.fromJson(
        rvmFixture(weeklySchedule: <Map<String, dynamic>>[]),
      );

      expect(m.isOpenNow, isNull);
      expect(m.hasFreeSlot, isTrue);
    });

    test('hazne listesi boş gelen kayıtta çökmez', () {
      final MachineModel m = MachineModel.fromJson(
        rvmFixture(status: 4, bins: <Map<String, dynamic>>[]),
      );

      expect(m.totalSlots, 0);
      expect(m.occupancyRatio, 0);
      expect(m.status, MachineStatus.offline);
    });

    test('bilinmeyen ek alanlar yok sayılır', () {
      final Map<String, dynamic> withExtras = <String, dynamic>{
        ...rvmFixture(),
        'yeniAlan': <String, dynamic>{'x': 1},
        'machineStatus': 7,
      };

      expect(
        () => MachineModel.fromJson(withExtras),
        returnsNormally,
      );
    });
  });

  group('BinModel', () {
    test('kılavuz 5.2 yorumuna göre etiket üretir', () {
      const BinModel accepting = BinModel(
        id: 1,
        content: BinContent.pet,
        level: 64,
        isAccepting: true,
      );
      const BinModel full = BinModel(
        id: 2,
        content: BinContent.glass,
        level: 100,
        isAccepting: false,
      );
      // Dolu sayılmayacak kadar boşken kabul etmiyor → arıza şüphesi.
      const BinModel faulty = BinModel(
        id: 3,
        content: BinContent.aluminum,
        level: 12,
        isAccepting: false,
      );

      expect(accepting.statusLabel, 'Kabul ediyor');
      expect(full.statusLabel, 'Hazne dolu');
      expect(faulty.statusLabel, 'Arızalı olabilir');

      expect(full.isLikelyFull, isTrue);
      expect(full.isLikelyFaulty, isFalse);
      expect(faulty.isLikelyFaulty, isTrue);
      expect(accepting.isLikelyFull, isFalse);
    });
  });
}
