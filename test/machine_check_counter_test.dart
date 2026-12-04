import 'package:doa_takip/core/service/interstitial_ad_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ikinci farklı makineden sonra reklam zamanı gelir', () {
    final MachineCheckCounter c = MachineCheckCounter(threshold: 2);

    expect(c.register('a'), isFalse);
    expect(c.register('b'), isTrue);
  });

  test('aynı makine arka arkaya iki kez sayılmaz', () {
    final MachineCheckCounter c = MachineCheckCounter(threshold: 2);

    expect(c.register('a'), isFalse);
    // Haritadaki panel → Detaylar → geri: aynı makine.
    expect(c.register('a'), isFalse);
    expect(c.count, 1);
    expect(c.register('b'), isTrue);
  });

  test('reklamdan sonra sayım baştan başlar', () {
    final MachineCheckCounter c = MachineCheckCounter(threshold: 2);
    c
      ..register('a')
      ..register('b')
      ..reset();

    // Son bakılan makine yeniden açılsa da yeni turun ilk kontrolüdür.
    expect(c.register('b'), isFalse);
    expect(c.register('c'), isTrue);
  });

  test('reklam yüklenmediyse eşik aşılmış kalır, sonraki kontrolde gösterilir', () {
    final MachineCheckCounter c = MachineCheckCounter(threshold: 2);
    c
      ..register('a')
      ..register('b'); // reklam hazır değildi, reset çağrılmadı

    expect(c.register('c'), isTrue);
  });
}
