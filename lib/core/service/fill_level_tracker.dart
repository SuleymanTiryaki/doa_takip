import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/machines/model/machine_model.dart';
import '../constants/app_constants.dart';

/// Makinelerin doluluk oranını izleyip eşik geçişlerini yakalar.
///
/// Kural **eşik geçişi**, "şu kadar arttı" değil: makine eşiğin altındayken
/// üstüne çıktığında bir kez bildirilir. Artış miktarına baksaydık, dolum
/// sürerken her yenilemede yeni bildirim üretirdik.
///
/// Örnek: eşik %80 iken %60 → %82 geçişi bildirilir; %82 → %90 bildirilmez
/// (zaten eşiğin üstünde). Makine boşaltılıp %80'in altına indiğinde sayaç
/// sıfırlanır ve bir sonraki dolum yeniden bildirilebilir.
class FillLevelTracker {
  FillLevelTracker._();
  static final FillLevelTracker instance = FillLevelTracker._();

  /// Aynı makine için tekrar uyarmadan önce beklenecek süre.
  static const Duration cooldown = Duration(hours: 6);

  static const Duration _retention = Duration(days: 3);

  /// Eşiği yeni aşan makineleri döner ve durumu kaydeder.
  ///
  /// İlk çalıştırmada (kayıtlı geçmiş yoksa) bildirim üretilmez; yalnızca
  /// başlangıç durumu yazılır.
  Future<List<MachineModel>> takeCrossedThreshold(
    List<MachineModel> machines, {
    required int threshold,
    required double notifyRadius,
    Set<String> favoriteIds = const <String>{},
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final String? encoded = prefs.getString(PrefKeys.lastFillLevels);
    final Map<String, int> previous = _decode(encoded);
    final Map<String, int> next = Map<String, int>.from(previous);

    final List<MachineModel> crossed = <MachineModel>[];
    final Map<String, int> cooldowns = _decode(
      prefs.getString(PrefKeys.lastFillNotifiedAt),
    );
    final DateTime now = DateTime.now();

    for (final MachineModel m in machines) {
      final int? level = m.fillPercent;
      if (level == null) continue;

      final int? before = previous[m.id];
      next[m.id] = level;

      if (encoded == null || before == null) continue;
      if (before >= threshold || level < threshold) continue;
      if (!_isInScope(m, notifyRadius, favoriteIds)) continue;

      final int? lastMs = cooldowns[m.id];
      if (lastMs != null) {
        final DateTime last = DateTime.fromMillisecondsSinceEpoch(lastMs);
        if (now.difference(last) < cooldown) continue;
      }

      cooldowns[m.id] = now.millisecondsSinceEpoch;
      crossed.add(m);
    }

    await prefs.setString(PrefKeys.lastFillLevels, jsonEncode(next));
    if (crossed.isNotEmpty) {
      final int cutoff = now.subtract(_retention).millisecondsSinceEpoch;
      cooldowns.removeWhere((_, int ms) => ms < cutoff);
      await prefs.setString(
        PrefKeys.lastFillNotifiedAt,
        jsonEncode(cooldowns),
      );
    }

    return crossed;
  }

  /// Favoriler mesafeden bağımsız uyarılır; diğerleri yarıçap içinde olmalı.
  bool _isInScope(
    MachineModel machine,
    double notifyRadius,
    Set<String> favoriteIds,
  ) {
    if (favoriteIds.contains(machine.id)) return true;
    final double? distance = machine.distanceMeters;
    return distance != null && distance <= notifyRadius;
  }

  Future<void> reset() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(PrefKeys.lastFillLevels);
    await prefs.remove(PrefKeys.lastFillNotifiedAt);
  }

  Map<String, int> _decode(String? encoded) {
    if (encoded == null) return <String, int>{};
    try {
      final Map<String, dynamic> raw =
          jsonDecode(encoded) as Map<String, dynamic>;
      return raw.map(
        (String k, dynamic v) => MapEntry<String, int>(k, (v as num).toInt()),
      );
    } catch (e) {
      debugPrint('Doluluk geçmişi okunamadı: $e');
      return <String, int>{};
    }
  }
}
