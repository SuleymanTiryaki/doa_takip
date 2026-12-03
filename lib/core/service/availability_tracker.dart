import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/machines/model/machine_model.dart';
import '../constants/app_constants.dart';

/// "Dolu makine boşaldı" geçişini tespit eden ortak mantık.
///
/// Durum SharedPreferences'ta tutulur; böylece ön plandaki Cubit ile arka plan
/// görevi (ayrı izolat) aynı geçmişi paylaşır ve kullanıcı aynı makine için
/// iki bildirim almaz.
class AvailabilityTracker {
  AvailabilityTracker._();
  static final AvailabilityTracker instance = AvailabilityTracker._();

  /// Aynı makine için tekrar bildirim göndermeden önce beklenecek süre.
  static const Duration cooldown = Duration(minutes: 30);

  /// Kaydın bayatladığı süre — bu süre sonra makine yeniden "yeni boşaldı"
  /// sayılabilir.
  static const Duration _cooldownRetention = Duration(hours: 12);

  /// Yeni listeyi önceki durumla karşılaştırıp bildirilecek makineleri döner.
  ///
  /// İlk çalıştırmada (kayıtlı geçmiş yoksa) hiçbir bildirim üretilmez;
  /// yalnızca başlangıç durumu kaydedilir.
  Future<List<MachineModel>> takeNewlyAvailable(
    List<MachineModel> machines, {
    required double notifyRadius,
    Set<String> favoriteIds = const <String>{},
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    // Çalışma saati dışındaki makineler hiç görülmemiş sayılır: önceki
    // durumları korunur, karşılaştırmaya girmezler.
    //
    // Aksi hâlde her akşam kapanışta "dolu" damgası yiyor, her sabah açılışta
    // toplu "yeniden açıldı" bildirimi üretiyor ve bu sahte olay 30 dakikalık
    // cooldown'ı yakarak aynı sabah gerçekleşen gerçek boşalmaları gizliyorlar.
    final List<MachineModel> considered = machines
        .where((MachineModel m) => m.isOpenNow != false)
        .toList();

    final Set<String> seenIds = considered
        .map((MachineModel m) => m.id)
        .toSet();
    final Set<String> currentlyAvailable = considered
        .where((MachineModel m) => m.hasFreeSlot)
        .map((MachineModel m) => m.id)
        .toSet();

    final List<String>? previousRaw = prefs.getStringList(
      PrefKeys.previouslyAvailableIds,
    );
    final Set<String> previous = previousRaw?.toSet() ?? <String>{};

    // Bu aramada dönmeyen makinelerin (yarıçap değişmiş, servis kısmi yanıt
    // vermiş olabilir) önceki durumu korunur; aksi halde tekrar göründüklerinde
    // yanlışlıkla "yeni boşaldı" sayılırlar.
    final Set<String> nextState = <String>{
      ...currentlyAvailable,
      ...previous.where((String id) => !seenIds.contains(id)),
    };
    await prefs.setStringList(
      PrefKeys.previouslyAvailableIds,
      nextState.toList(),
    );

    // İlk kurulum: karşılaştırılacak geçmiş yok.
    if (previousRaw == null) return const <MachineModel>[];

    final Map<String, int> cooldowns = _readCooldowns(prefs);
    final DateTime now = DateTime.now();
    final List<MachineModel> result = <MachineModel>[];

    for (final MachineModel m in considered) {
      if (!m.hasFreeSlot || previous.contains(m.id)) continue;
      if (!_isInScope(m, notifyRadius, favoriteIds)) continue;

      final int? lastMs = cooldowns[m.id];
      if (lastMs != null) {
        final DateTime last = DateTime.fromMillisecondsSinceEpoch(lastMs);
        if (now.difference(last) < cooldown) continue;
      }

      cooldowns[m.id] = now.millisecondsSinceEpoch;
      result.add(m);
    }

    if (result.isNotEmpty) await _writeCooldowns(prefs, cooldowns, now);
    return result;
  }

  /// Favoriler mesafeden bağımsız bildirilir; diğerleri yarıçap içinde olmalı.
  bool _isInScope(
    MachineModel machine,
    double notifyRadius,
    Set<String> favoriteIds,
  ) {
    if (favoriteIds.contains(machine.id)) return true;
    final double? distance = machine.distanceMeters;
    return distance != null && distance <= notifyRadius;
  }

  /// Geçmişi sıfırlar; kullanıcı bildirimleri kapatıp açtığında çağrılır.
  Future<void> reset() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(PrefKeys.previouslyAvailableIds);
    await prefs.remove(PrefKeys.lastNotifiedAt);
  }

  Map<String, int> _readCooldowns(SharedPreferences prefs) {
    final String? encoded = prefs.getString(PrefKeys.lastNotifiedAt);
    if (encoded == null) return <String, int>{};
    try {
      final Map<String, dynamic> raw =
          jsonDecode(encoded) as Map<String, dynamic>;
      return raw.map(
        (String k, dynamic v) => MapEntry<String, int>(k, (v as num).toInt()),
      );
    } catch (e) {
      debugPrint('Bildirim geçmişi okunamadı: $e');
      return <String, int>{};
    }
  }

  Future<void> _writeCooldowns(
    SharedPreferences prefs,
    Map<String, int> cooldowns,
    DateTime now,
  ) async {
    final int cutoff = now.subtract(_cooldownRetention).millisecondsSinceEpoch;
    cooldowns.removeWhere((_, int ms) => ms < cutoff);
    await prefs.setString(PrefKeys.lastNotifiedAt, jsonEncode(cooldowns));
  }
}
