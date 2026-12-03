import 'package:doa_takip/features/machines/model/machine_model.dart';
import 'package:doa_takip/features/machines/service/favorites_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/rvm_fixture.dart';

MachineModel machine(String id) =>
    MachineModel.fromJson(rvmFixture(id: id, name: 'Makine $id'));

void main() {
  final FavoritesStore store = FavoritesStore.instance;

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('favori kimlikleri', () {
    test('eklenen kimlik kalıcı olur', () async {
      await store.add('a');
      expect(await store.readIds(), <String>{'a'});
    });

    // Asıl hata buydu: kayıtlı küme ekrandaki listeden yeniden türetildiği
    // için, o an yüklü olmayan favoriler ilk dokunuşta siliniyordu.
    test('yeni favori eklemek eskileri silmez', () async {
      await store.add('a');
      await store.add('b');
      await store.add('c');

      expect(await store.readIds(), <String>{'a', 'b', 'c'});
    });

    test('çıkarma yalnızca hedefi etkiler', () async {
      await store.add('a');
      await store.add('b');

      await store.remove('a');

      expect(await store.readIds(), <String>{'b'});
    });

    test('aynı kimlik iki kez eklenince tekrarlamaz', () async {
      await store.add('a');
      await store.add('a');

      expect(await store.readIds(), hasLength(1));
    });
  });

  group('son bilinen görüntü', () {
    test('favori olmayan makine önbelleğe alınmaz', () async {
      await store.add('a');
      await store.cacheSnapshots(<MachineModel>[machine('a'), machine('z')]);

      final List<MachineModel> missing = await store.readMissing(<String>{});
      expect(missing.map((MachineModel m) => m.id), <String>['a']);
    });

    test('aramada dönmeyen favori önbellekten tamamlanır', () async {
      await store.add('a');
      await store.add('b');
      await store.cacheSnapshots(<MachineModel>[machine('a'), machine('b')]);

      // 'a' bu aramada döndü, 'b' dönmedi.
      final List<MachineModel> missing = await store.readMissing(<String>{'a'});

      expect(missing, hasLength(1));
      expect(missing.single.id, 'b');
      expect(missing.single.isFavorite, isTrue);
      expect(missing.single.isFromCache, isTrue);
    });

    test('favorilikten çıkan makinenin görüntüsü silinir', () async {
      await store.add('a');
      await store.cacheSnapshots(<MachineModel>[machine('a')]);
      await store.remove('a');

      expect(await store.readMissing(<String>{}), isEmpty);
    });

    test('bozuk önbellek verisi çökmeye yol açmaz', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'favorite_machine_ids': <String>['a'],
        'favorite_machine_snapshots': 'bu json değil',
      });

      expect(await store.readMissing(<String>{}), isEmpty);
      expect(await store.readIds(), <String>{'a'});
    });
  });
}
