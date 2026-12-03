import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/machine_model.dart';

/// Favori makineleri saklayan depo.
///
/// İki şey tutar:
/// * **Kimlik kümesi** — hangi makineler favori. Tek doğru kaynak burasıdır;
///   ekrandaki listeden türetilmez. (Türetilirse, o an yüklü olmayan favoriler
///   ilk dokunuşta silinir.)
/// * **Son bilinen görüntü** — favori makinenin en son çekilen hâli. Makine
///   arama yarıçapının dışında kalsa veya servis çökse bile Favoriler
///   sekmesinde görünmeye devam eder.
///
/// Veri cihaza özel bir kullanıcı tercihi olduğu için sunucuda değil
/// SharedPreferences'ta durur; ağ bağlantısı gerektirmez.
class FavoritesStore {
  FavoritesStore._();
  static final FavoritesStore instance = FavoritesStore._();

  static const String _idsKey = 'favorite_machine_ids';
  static const String _snapshotsKey = 'favorite_machine_snapshots';

  Future<SharedPreferences> get _prefs async =>
      SharedPreferences.getInstance();

  Future<Set<String>> readIds() async {
    final SharedPreferences prefs = await _prefs;
    return (prefs.getStringList(_idsKey) ?? const <String>[]).toSet();
  }

  /// Tek bir kimliği ekler — diğer favorilere dokunmaz.
  Future<Set<String>> add(String id) async {
    final Set<String> ids = await readIds()..add(id);
    await _writeIds(ids);
    return ids;
  }

  /// Tek bir kimliği çıkarır ve önbelleğe alınmış görüntüsünü temizler.
  Future<Set<String>> remove(String id) async {
    final Set<String> ids = await readIds()..remove(id);
    await _writeIds(ids);

    final Map<String, dynamic> snapshots = await _readSnapshots();
    if (snapshots.remove(id) != null) await _writeSnapshots(snapshots);

    return ids;
  }

  Future<void> _writeIds(Set<String> ids) async =>
      (await _prefs).setStringList(_idsKey, ids.toList());

  /// Favori makinelerin güncel hâlini önbelleğe alır.
  ///
  /// Yalnızca favori olanlar saklanır; liste büyümez.
  Future<void> cacheSnapshots(Iterable<MachineModel> machines) async {
    final Set<String> ids = await readIds();
    final Map<String, dynamic> snapshots = await _readSnapshots();

    bool changed = false;
    for (final MachineModel m in machines) {
      if (!ids.contains(m.id)) continue;
      snapshots[m.id] = m.toJson();
      changed = true;
    }

    // Favorilikten çıkarılmış eski kayıtları at.
    changed |= snapshots.keys.toSet().difference(ids).isNotEmpty;
    snapshots.removeWhere((String id, _) => !ids.contains(id));

    if (changed) await _writeSnapshots(snapshots);
  }

  /// [exclude] içinde olmayan favorilerin son bilinen hâlini döner.
  ///
  /// Arama sonucunda dönmeyen favoriler için kullanılır.
  Future<List<MachineModel>> readMissing(Set<String> exclude) async {
    final Set<String> ids = await readIds();
    final Map<String, dynamic> snapshots = await _readSnapshots();
    final List<MachineModel> result = <MachineModel>[];

    for (final String id in ids) {
      if (exclude.contains(id)) continue;
      final Object? raw = snapshots[id];
      if (raw is! Map<String, dynamic>) continue;
      try {
        result.add(
          MachineModel.fromJson(raw).copyWith(isFavorite: true, isFromCache: true),
        );
      } catch (e) {
        debugPrint('Favori görüntüsü okunamadı ($id): $e');
      }
    }
    return result;
  }

  Future<Map<String, dynamic>> _readSnapshots() async {
    final String? encoded = (await _prefs).getString(_snapshotsKey);
    if (encoded == null) return <String, dynamic>{};
    try {
      return jsonDecode(encoded) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Favori önbelleği bozuk, sıfırlanıyor: $e');
      return <String, dynamic>{};
    }
  }

  Future<void> _writeSnapshots(Map<String, dynamic> snapshots) async =>
      (await _prefs).setString(_snapshotsKey, jsonEncode(snapshots));
}
