import 'dart:math';

import '../../../core/constants/app_constants.dart';
import '../model/machine_model.dart';
import 'i_machine_service.dart';

/// Ağ olmadan geliştirme/test için sahte veri servisi.
///
/// Gerçek servisle aynı ayrıştırıcıyı kullanabilmek adına DOA yanıt
/// biçiminde JSON üretir; her yenilemede birkaç haznenin durumu değişir,
/// böylece "boşaldı" bildirimleri denenebilir.
class MockMachineService implements IMachineService {
  MockMachineService();

  final Random _random = Random();
  List<Map<String, dynamic>>? _payload;

  static const List<({String name, String district})> _seed =
      <({String name, String district})>[
        (name: 'Palandöken Belediyesi', district: 'PALANDÖKEN'),
        (name: 'İklim ve Sıfır Atık Kafe', district: 'YAKUTİYE'),
        (name: 'Atatürk Üniversitesi 2', district: 'YAKUTİYE'),
        (name: 'BİM- Yıldızkent', district: 'PALANDÖKEN'),
        (name: 'Erzurum H.Avni Ulaş Market', district: 'YAKUTİYE'),
        (name: 'Erzurum Teknik Üniversitesi', district: 'YAKUTİYE'),
        (name: 'Erzurum Aziziye Market', district: 'AZİZİYE'),
        (name: 'MİGROS MJET DADAŞKENT', district: 'YAKUTİYE'),
      ];

  @override
  Future<MachineSearchResult> search({
    required double latitude,
    required double longitude,
    double radiusMeters = AppConstants.defaultSearchRadius,
    double? userLatitude,
    double? userLongitude,
    bool forceRefresh = false,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    _payload = _payload == null ? _generate(latitude, longitude) : _mutate(_payload!);

    return MachineSearchResult(
      machines: _payload!.map(MachineModel.fromJson).toList(),
      fetchedAt: DateTime.now(),
    );
  }

  @override
  Future<MachineModel?> fetchMachine(String id) async {
    for (final Map<String, dynamic> item in _payload ?? const []) {
      if ('${item['id']}' == id) return MachineModel.fromJson(item);
    }
    return null;
  }

  List<Map<String, dynamic>> _generate(double lat, double lon) {
    return List<Map<String, dynamic>>.generate(_seed.length, (int i) {
      final ({String district, String name}) s = _seed[i];
      final bool passive = i % 5 == 4;
      final double distanceKm = 0.4 + i * 0.6;

      return <String, dynamic>{
        'id': 'mock-${i + 1}',
        'latitude': lat + (_random.nextDouble() - 0.5) * 0.05,
        'longitude': lon + (_random.nextDouble() - 0.5) * 0.05,
        'contentType': <String>['pet', 'glass', 'can'],
        'address': 'ÖRNEK MAH. No:${10 + i}// ERZURUM/${s.district}',
        'definition': <String, dynamic>{'name': s.name, 'serialNumber': null},
        'depositPointType': <String, dynamic>{'id': 1, 'name': 'dim'},
        'openingClosingHours': passive ? null : "17:00 'da kapanıyor",
        'binList': passive ? <dynamic>[] : _randomBins(),
        'searchDistanceKm': distanceKm,
        'userDistanceKm': distanceKm,
        'weeklySchedule': _weeklySchedule(),
        'active': true,
        'status': passive ? 4 : 1,
      };
    });
  }

  /// Yenilemede birkaç haznenin kabul durumunu değiştirir.
  List<Map<String, dynamic>> _mutate(List<Map<String, dynamic>> current) {
    for (final Map<String, dynamic> item in current) {
      if (_random.nextDouble() > 0.4) continue;
      item['binList'] = _randomBins();
    }
    return current;
  }

  List<Map<String, dynamic>> _randomBins() {
    const List<String> types = <String>['pet', 'glass', 'aluminum'];
    return List<Map<String, dynamic>>.generate(types.length, (int i) {
      final int level = _random.nextInt(101);
      return <String, dynamic>{
        'id': i + 1,
        'contentType': types[i],
        'level': level,
        'state': level < 90,
      };
    });
  }

  List<Map<String, dynamic>> _weeklySchedule() {
    const List<String> days = <String>[
      'Pazartesi',
      'Salı',
      'Çarşamba',
      'Perşembe',
      'Cuma',
      'Cumartesi',
      'Pazar',
    ];
    return days
        .map(
          (String d) => <String, dynamic>{
            'startTime': '00:00:00',
            'endTime': '23:59:00',
            'overnight': false,
            'day': d,
          },
        )
        .toList();
  }
}
