import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

/// Haznenin kabul ettiği ambalaj türü.
enum BinContent {
  pet('pet', 'Plastik', Icons.local_drink_outlined),
  glass('glass', 'Cam', Icons.wine_bar_outlined),
  aluminum('aluminum', 'Alüminyum', Icons.propane_tank_outlined),
  can('can', 'Kutu', Icons.propane_tank_outlined),
  paper('paper', 'Kâğıt', Icons.description_outlined),
  other('other', 'Diğer', Icons.inventory_2_outlined);

  const BinContent(this.key, this.label, this.icon);

  final String key;
  final String label;
  final IconData icon;

  static BinContent fromKey(String? value) {
    final String key = (value ?? '').toLowerCase().trim();
    return BinContent.values.firstWhere(
      (BinContent c) => c.key == key,
      orElse: () => BinContent.other,
    );
  }
}

/// Bir makinedeki tek bir ambalaj haznesi (`rvmList[].binList[]`).
class BinModel extends Equatable {
  const BinModel({
    required this.id,
    required this.content,
    required this.level,
    required this.isAccepting,
  });

  final int id;
  final BinContent content;

  /// Yaklaşık doluluk oranı (0-100). 100 = dolu.
  final int level;

  /// API'deki `state` alanı: true = bu ambalaj türü kabul ediliyor.
  final bool isAccepting;

  /// Servisin "dolu" saydığı doluluk eşiği.
  ///
  /// 07.08.2026 ölçümü (Erzurum, 100 km, 84 hazne): kabul eden haznelerin en
  /// yükseği %88, kabul etmeyenlerin en düşüğü %90 — aralarında hiç örtüşme
  /// yok. Yani servis ~%90'da kabulü kesiyor.
  static const int fullLevel = 90;

  /// Hazne dolduğu için mi kabul etmiyor?
  bool get isLikelyFull => !isAccepting && level >= fullLevel;

  /// Kılavuz 5.2: `state=false` tek başına "dolu" demek değil; arıza, bakım
  /// veya manuel devre dışı bırakma da olabilir.
  ///
  /// Dolu sayılmayacak kadar boşken kabul etmiyorsa geriye bu ihtimaller
  /// kalır — ölçüme göre bu durum normal işleyişte hiç görülmüyor.
  bool get isLikelyFaulty => !isAccepting && level < fullLevel;

  /// Kılavuz 5.2 yorumuna göre kullanıcıya gösterilecek etiket.
  String get statusLabel {
    if (isAccepting) return 'Kabul ediyor';
    if (isLikelyFull) return 'Hazne dolu';
    return 'Arızalı olabilir';
  }

  factory BinModel.fromJson(Map<String, dynamic> json) {
    return BinModel(
      id: _toInt(json['id']) ?? 0,
      content: BinContent.fromKey(json['contentType'] as String?),
      level: (_toInt(json['level']) ?? 0).clamp(0, 100),
      isAccepting: json['state'] == true,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'contentType': content.key,
    'level': level,
    'state': isAccepting,
  };

  static int? _toInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.round();
    return int.tryParse('$v'.split('.').first);
  }

  @override
  List<Object?> get props => <Object?>[id, content, level, isAccepting];
}
