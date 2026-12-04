import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'bin_model.dart';
import 'opening_hours.dart';

/// Makinenin uygulama içindeki anlık durumu.
///
/// DOA `status` kodları (kılavuz 5.1) ve hazne durumları birleştirilerek
/// hesaplanır; bkz. [MachineModel.fromJson].
enum MachineStatus {
  available('available', 'Boşta', AppColors.available, Icons.check_circle),
  busy('busy', 'Dolu', AppColors.busy, Icons.do_not_disturb_on_outlined),
  faulty(
    'faulty',
    'Arızalı olabilir',
    AppColors.maintenance,
    Icons.report_problem_outlined,
  ),
  closed('closed', 'Kapalı', AppColors.offline, Icons.lock_clock),
  maintenance(
    'maintenance',
    'Geçici kapalı',
    AppColors.maintenance,
    Icons.build,
  ),
  offline('offline', 'Pasif', AppColors.offline, Icons.cloud_off);

  const MachineStatus(this.key, this.label, this.color, this.icon);

  final String key;
  final String label;
  final Color color;
  final IconData icon;

  static MachineStatus fromKey(String? value) {
    return MachineStatus.values.firstWhere(
      (MachineStatus s) => s.key == value?.toLowerCase(),
      orElse: () => MachineStatus.offline,
    );
  }

  /// DOA `status` kodu → uygulama durumu (kılavuz 5.1).
  /// Kod 1 (Aktif) için karar hazne durumlarına bakılarak verilir.
  static MachineStatus? fromDoaCode(int? code) {
    switch (code) {
      case 2:
        return MachineStatus.closed;
      case 3:
        return MachineStatus.maintenance;
      case 4:
        return MachineStatus.offline;
      default:
        return null;
    }
  }
}

/// İade noktası türü (kılavuz 5.3).
enum PointType {
  dim('dim', 'Depozito İade Makinesi'),
  min('min', 'Manuel İade Noktası'),
  kim('kim', 'Kimlik Doğrulama Noktası'),

  /// Canlı API'de görülen, kılavuzda tanımı olmayan tür.
  sdm('sdm', 'İade Noktası'),
  unknown('unknown', 'İade Noktası');

  const PointType(this.key, this.label);

  final String key;
  final String label;

  static PointType fromKey(String? value) {
    final String key = (value ?? '').toLowerCase().trim();
    return PointType.values.firstWhere(
      (PointType t) => t.key == key,
      orElse: () => PointType.unknown,
    );
  }
}

/// Bir depozito iade noktası / makinesi.
class MachineModel extends Equatable {
  const MachineModel({
    required this.id,
    required this.name,
    required this.status,
    this.pointType = PointType.unknown,
    this.address,
    this.province,
    this.district,
    this.latitude,
    this.longitude,
    this.bins = const <BinModel>[],
    this.contentTypes = const <BinContent>[],
    this.openingHours = const OpeningHours.empty(),
    this.openingClosingHours,
    this.isActive = true,
    this.statusCode,
    this.distanceMeters,
    this.updatedAt,
    this.isFavorite = false,
    this.isFromCache = false,
  });

  final String id;
  final String name;
  final MachineStatus status;
  final PointType pointType;

  final String? address;

  /// Adresin sonundaki `ERZURUM/PALANDÖKEN` bölümünden çıkarılır (kılavuz 6).
  final String? province;
  final String? district;

  final double? latitude;
  final double? longitude;

  /// Ambalaj hazneleri. Manuel noktalarda boş gelebilir.
  final List<BinModel> bins;

  /// Noktanın genel olarak kabul ettiği ambalaj türleri (`contentType`).
  final List<BinContent> contentTypes;

  final OpeningHours openingHours;

  /// API'nin hazır verdiği kısa özet (`"17:00 'da kapanıyor"`). Boş gelebilir.
  final String? openingClosingHours;

  final bool isActive;

  /// Ham DOA `status` kodu; log ve teşhis için saklanır.
  final int? statusCode;

  /// Kullanıcıya uzaklık (metre). API `userDistanceKm` alanını km olarak verir.
  final double? distanceMeters;

  /// Verinin çekildiği an.
  final DateTime? updatedAt;

  final bool isFavorite;

  /// Kayıt servisten değil, yerel favori önbelleğinden geldi.
  ///
  /// Makine arama yarıçapının dışında kaldığında Favoriler sekmesi boş
  /// kalmasın diye son bilinen hâli gösterilir. Bu veri eski olabileceği için
  /// "dolu → boş" bildirimlerinde kullanılmaz.
  final bool isFromCache;

  /// Ambalaj kabul eden hazne sayısı — uygulamadaki "boş yer".
  int get availableSlots => bins.where((BinModel b) => b.isAccepting).length;

  /// Toplam hazne sayısı.
  int get totalSlots => bins.length;

  /// Takvime göre şu an açık mı? Takvim yoksa `null` (bilinmiyor).
  bool? get isOpenNow => openingHours.isOpenAt(DateTime.now());

  /// Kullanıcı şu an gidip ambalaj bırakabilir mi?
  ///
  /// Nokta aktif olmalı, en az bir hazne kabul ediyor olmalı ve çalışma
  /// saatleri dışında olmamalı. Takvim bilinmiyorsa saat koşulu aranmaz.
  bool get hasFreeSlot =>
      status == MachineStatus.available && isOpenNow != false;

  bool get hasCoordinates => latitude != null && longitude != null;

  /// Gerçek bir depozito iade makinesi mi?
  ///
  /// Yalnızca `dim` noktaları hazne doluluğunu bildirir. Manuel iade
  /// noktaları (büfe, market, kuaför…) hazneleri hep boş ve kabul ediyor
  /// gösterir; bunlar listede "İşletme" olarak ayrılır.
  bool get isMachine => pointType == PointType.dim;

  /// Haznelerin ortalama doluluk yüzdesi (0-100). Hazne yoksa null.
  int? get fillPercent =>
      bins.isEmpty ? null : (occupancyRatio * 100).round();

  /// Haznelerin ortalama doluluk oranı (0-1). Hazne yoksa 0.
  double get occupancyRatio {
    if (bins.isEmpty) return 0;
    final int total = bins.fold<int>(0, (int s, BinModel b) => s + b.level);
    return (total / bins.length / 100).clamp(0, 1);
  }

  /// "350 m" / "1,2 km" biçiminde okunabilir mesafe.
  String get distanceLabel {
    final double? d = distanceMeters;
    if (d == null) return '—';
    if (d < 1000) return '${d.round()} m';
    return '${(d / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  /// Kart ve detayda gösterilen kısa durum cümlesi.
  String get availabilityLabel {
    final DateTime now = DateTime.now();
    if (isOpenNow == false) {
      final String? opening = openingHours.openingLabelFor(now);
      return opening == null ? 'Bugün kapalı' : "$opening'da açılıyor";
    }
    if (status == MachineStatus.available) {
      final String? closing = openingHours.closingLabelFor(now);
      return closing == null ? 'Şu an kabul ediyor' : "$closing'a kadar açık";
    }
    if (status == MachineStatus.busy) {
      return bins.isEmpty ? 'Hazne bilgisi yok' : 'Hazneler dolu';
    }
    if (status == MachineStatus.faulty) {
      return 'Aktif görünüyor ama kabul etmiyor';
    }
    return status.label;
  }

  /// Kabul edilen ambalaj türlerinin kısa listesi: "Plastik, Cam".
  String get contentLabel {
    final Iterable<BinContent> source = bins.isEmpty
        ? contentTypes
        : bins.map((BinModel b) => b.content);
    final List<String> labels = source
        .toSet()
        .map((BinContent c) => c.label)
        .toList();
    return labels.isEmpty ? '—' : labels.join(', ');
  }

  /// Listede alt satırda gösterilen konum metni.
  String get locationLabel {
    if (district != null && province != null) return '$district, $province';
    return district ?? province ?? address ?? 'Konum bilinmiyor';
  }

  /// DOA `rvmList[]` kaydını modele çevirir.
  ///
  /// Bilinmeyen yeni alanlar yok sayılır (kılavuz 8).
  factory MachineModel.fromJson(Map<String, dynamic> json) {
    final List<BinModel> bins =
        (json['binList'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(BinModel.fromJson)
            .toList(growable: false);

    final String? address = json['address'] as String?;
    final (String?, String?) place = _splitProvinceDistrict(address);
    final bool isActive = json['active'] != false;
    final int? statusCode = _toInt(json['status']);

    return MachineModel(
      id: '${json['id'] ?? ''}',
      name: _nameOf(json),
      status: _resolveStatus(
        statusCode: statusCode,
        isActive: isActive,
        bins: bins,
      ),
      pointType: PointType.fromKey(
        (json['depositPointType'] as Map<String, dynamic>?)?['name'] as String?,
      ),
      address: address,
      province: place.$1,
      district: place.$2,
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      bins: bins,
      contentTypes: (json['contentType'] as List<dynamic>? ?? const <dynamic>[])
          .map((dynamic e) => BinContent.fromKey('$e'))
          .toList(growable: false),
      openingHours: OpeningHours.fromJson(json['weeklySchedule']),
      openingClosingHours: json['openingClosingHours'] as String?,
      isActive: isActive,
      statusCode: statusCode,
      // API kilometre veriyor; uygulama her yerde metre kullanıyor.
      distanceMeters: _kmToMeters(
        _toDouble(json['userDistanceKm'] ?? json['searchDistanceKm']),
      ),
      updatedAt: _toDate(json['fetchedAt']) ?? DateTime.now(),
    );
  }

  /// Kılavuz 5.1 + 5.2: kod ve hazne durumları birlikte değerlendirilir.
  static MachineStatus _resolveStatus({
    required int? statusCode,
    required bool isActive,
    required List<BinModel> bins,
  }) {
    if (!isActive) return MachineStatus.offline;

    final MachineStatus? byCode = MachineStatus.fromDoaCode(statusCode);
    if (byCode != null) return byCode;

    // Kod 1 (Aktif) veya bilinmeyen kod: karar haznelere göre verilir.
    if (bins.isEmpty) return MachineStatus.available;
    if (bins.any((BinModel b) => b.isAccepting)) return MachineStatus.available;

    // Hiçbir hazne kabul etmiyor. Doluluk bunu açıklıyorsa "dolu"; hiçbiri
    // dolu sayılmayacak kadar boşken kabul etmiyorsa arıza şüphesi var —
    // servis "aktif" dese bile kullanıcı gidip boşuna uğraşmasın.
    return bins.any((BinModel b) => b.isLikelyFull)
        ? MachineStatus.busy
        : MachineStatus.faulty;
  }

  static String _nameOf(Map<String, dynamic> json) {
    final Map<String, dynamic>? definition =
        json['definition'] as Map<String, dynamic>?;
    final String? name = definition?['name'] as String?;
    if (name != null && name.trim().isNotEmpty) return name.trim();
    final String? serial = definition?['serialNumber'] as String?;
    if (serial != null && serial.trim().isNotEmpty) return serial.trim();
    return 'İade Noktası';
  }

  /// `"… No:4// ERZURUM/PALANDÖKEN"` → `('ERZURUM', 'PALANDÖKEN')`.
  static (String?, String?) _splitProvinceDistrict(String? address) {
    if (address == null || !address.contains('/')) return (null, null);

    final List<String> parts = address.trim().split('/');
    if (parts.length < 2) return (null, null);

    final String district = parts.last.trim();
    // İl adı, ilçeden önceki parçanın son kelimesidir.
    final String beforeDistrict = parts[parts.length - 2].trim();
    final String province = beforeDistrict.split(RegExp(r'\s+')).last.trim();

    if (district.isEmpty) return (null, null);
    return (province.isEmpty ? null : province, district);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'definition': <String, dynamic>{'name': name},
    'depositPointType': <String, dynamic>{'name': pointType.key},
    'address': address,
    'latitude': latitude,
    'longitude': longitude,
    'binList': bins.map((BinModel b) => b.toJson()).toList(),
    'contentType': contentTypes.map((BinContent c) => c.key).toList(),
    'weeklySchedule': openingHours.toJson(),
    'openingClosingHours': openingClosingHours,
    'active': isActive,
    'status': statusCode,
    'userDistanceKm': distanceMeters == null ? null : distanceMeters! / 1000,
    'fetchedAt': updatedAt?.toIso8601String(),
  };

  MachineModel copyWith({
    MachineStatus? status,
    List<BinModel>? bins,
    double? distanceMeters,
    bool? isFavorite,
    bool? isFromCache,
    DateTime? updatedAt,
  }) {
    return MachineModel(
      id: id,
      name: name,
      status: status ?? this.status,
      pointType: pointType,
      address: address,
      province: province,
      district: district,
      latitude: latitude,
      longitude: longitude,
      bins: bins ?? this.bins,
      contentTypes: contentTypes,
      openingHours: openingHours,
      openingClosingHours: openingClosingHours,
      isActive: isActive,
      statusCode: statusCode,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      updatedAt: updatedAt ?? this.updatedAt,
      isFavorite: isFavorite ?? this.isFavorite,
      isFromCache: isFromCache ?? this.isFromCache,
    );
  }

  static double? _toDouble(Object? v) {
    if (v is num) return v.toDouble();
    return v == null ? null : double.tryParse('$v');
  }

  static double? _kmToMeters(double? km) => km == null ? null : km * 1000;

  static int? _toInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.round();
    return v == null ? null : int.tryParse('$v'.split('.').first);
  }

  static DateTime? _toDate(Object? v) =>
      v == null ? null : DateTime.tryParse('$v');

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    status,
    bins,
    distanceMeters,
    isFavorite,
    isFromCache,
    updatedAt,
  ];
}
