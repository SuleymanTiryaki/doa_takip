/// DOA `rvmList[]` kayıtlarının test verisi.
///
/// 05.08.2026 tarihli gerçek yanıttan alınmış, okunabilirlik için kısaltılmış
/// bir kayıt üzerine kurulu.
library;

const List<String> _dayNames = <String>[
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

/// Verilen saat aralığında her gün açık bir haftalık takvim üretir.
List<Map<String, dynamic>> scheduleBetween(String start, String end) {
  return _dayNames
      .map(
        (String day) => <String, dynamic>{
          'startTime': start,
          'endTime': end,
          'overnight': false,
          'day': day,
        },
      )
      .toList();
}

/// Günün her saati açık takvim — saat koşulunun testi etkilememesi için.
List<Map<String, dynamic>> get alwaysOpenSchedule =>
    scheduleBetween('00:00:00', '23:59:00');

/// Her gün kapalı takvim (`startTime`/`endTime` null).
List<Map<String, dynamic>> get closedSchedule => _dayNames
    .map(
      (String day) => <String, dynamic>{
        'startTime': null,
        'endTime': null,
        'overnight': false,
        'day': day,
      },
    )
    .toList();

/// İki haznesi de dolu ve kabul etmiyor.
const List<Map<String, dynamic>> fullBins = <Map<String, dynamic>>[
  <String, dynamic>{'id': 1, 'contentType': 'pet', 'level': 100, 'state': false},
  <String, dynamic>{
    'id': 2,
    'contentType': 'glass',
    'level': 96,
    'state': false,
  },
];

/// Biri dolu, ikisi kabul eden hazne dizisi.
const List<Map<String, dynamic>> mixedBins = <Map<String, dynamic>>[
  <String, dynamic>{'id': 1, 'contentType': 'pet', 'level': 64, 'state': true},
  <String, dynamic>{
    'id': 2,
    'contentType': 'glass',
    'level': 100,
    'state': false,
  },
  <String, dynamic>{
    'id': 3,
    'contentType': 'aluminum',
    'level': 87,
    'state': true,
  },
];

Map<String, dynamic> rvmFixture({
  String id = 'd1bfaed7-f391-4a61-8756-32556a89a35a',
  String name = 'Palandöken Belediyesi',
  int status = 1,
  bool active = true,
  List<Map<String, dynamic>>? bins,
  List<Map<String, dynamic>>? weeklySchedule,
  double userDistanceKm = 0.51450750986,
  String pointType = 'dim',
}) {
  return <String, dynamic>{
    'id': id,
    'longitude': 41.26797103881836,
    'latitude': 39.89381408691406,
    'contentType': <String>['pet', 'glass', 'can'],
    'address':
        'ADNAN MENDERES MAH YAVUZ SULTAN SELİM BULVARI No:4// ERZURUM/PALANDÖKEN',
    'definition': <String, dynamic>{'name': name, 'serialNumber': null},
    'depositPointType': <String, dynamic>{'id': 1, 'name': pointType},
    'openingClosingHours': "17:00 'da kapanıyor",
    'binList': bins ?? mixedBins,
    'machineStatus': 0,
    'searchDistanceKm': userDistanceKm,
    'userDistanceKm': userDistanceKm,
    'weeklySchedule': weeklySchedule ?? alwaysOpenSchedule,
    'active': active,
    'status': status,
  };
}
