import 'package:equatable/equatable.dart';

/// Tek bir günün çalışma saati (`rvmList[].weeklySchedule[]`).
///
/// Kılavuz 4.2: `startTime` / `endTime` null olabilir — o gün kapalı demektir.
class DaySchedule extends Equatable {
  const DaySchedule({
    required this.weekday,
    this.startMinutes,
    this.endMinutes,
    this.overnight = false,
  });

  /// [DateTime.weekday] ile aynı: 1 = Pazartesi … 7 = Pazar.
  final int weekday;

  /// Gün başlangıcından itibaren dakika. Kapalıysa null.
  final int? startMinutes;
  final int? endMinutes;

  /// Kapanış ertesi güne sarkıyorsa true.
  final bool overnight;

  bool get isClosedAllDay => startMinutes == null || endMinutes == null;

  String get dayLabel => _dayNames[weekday - 1];

  String get rangeLabel => isClosedAllDay
      ? 'Kapalı'
      : '${_hhmm(startMinutes!)} - ${_hhmm(endMinutes!)}';

  /// Verilen dakikada (gün içi dakika) açık mı?
  bool containsMinute(int minuteOfDay) {
    if (isClosedAllDay) return false;
    final int start = startMinutes!;
    final int end = endMinutes!;
    if (overnight || end <= start) {
      // 22:00 - 06:00 gibi gece aşırı aralık.
      return minuteOfDay >= start || minuteOfDay < end;
    }
    return minuteOfDay >= start && minuteOfDay < end;
  }

  factory DaySchedule.fromJson(Map<String, dynamic> json) {
    return DaySchedule(
      weekday: _weekdayFromName(json['day'] as String?),
      startMinutes: _minutesFromTime(json['startTime'] as String?),
      endMinutes: _minutesFromTime(json['endTime'] as String?),
      overnight: json['overnight'] == true,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'day': dayLabel,
    'startTime': startMinutes == null ? null : '${_hhmm(startMinutes!)}:00',
    'endTime': endMinutes == null ? null : '${_hhmm(endMinutes!)}:00',
    'overnight': overnight,
  };

  static const List<String> _dayNames = <String>[
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];

  static int _weekdayFromName(String? name) {
    final int index = _dayNames.indexWhere(
      (String d) => d.toLowerCase() == (name ?? '').toLowerCase().trim(),
    );
    return index == -1 ? 1 : index + 1;
  }

  /// `"09:00:00"` → 540. Bozuk/boş değerlerde null.
  static int? _minutesFromTime(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final List<String> parts = value.split(':');
    if (parts.length < 2) return null;
    final int? h = int.tryParse(parts[0]);
    final int? m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return (h * 60 + m).clamp(0, 24 * 60);
  }

  static String _hhmm(int minutes) {
    final int h = minutes ~/ 60;
    final int m = minutes % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  @override
  List<Object?> get props => <Object?>[
    weekday,
    startMinutes,
    endMinutes,
    overnight,
  ];
}

/// Haftalık çalışma takvimi üzerinde "şu an açık mı" sorusunu yanıtlar.
///
/// API saatleri Türkiye yerel saatine göre döner; cihaz saati referans alınır.
class OpeningHours {
  const OpeningHours(this.days);

  const OpeningHours.empty() : days = const <DaySchedule>[];

  final List<DaySchedule> days;

  bool get isEmpty => days.isEmpty;

  /// Takvim yoksa `null` (bilinmiyor) döner — kapalı varsaymayız.
  bool? isOpenAt(DateTime moment) {
    if (days.isEmpty) return null;

    final int minuteOfDay = moment.hour * 60 + moment.minute;
    final DaySchedule? today = _forWeekday(moment.weekday);
    if (today != null && today.containsMinute(minuteOfDay)) return true;

    // Dün gece açılıp bugüne sarkan aralık (ör. 22:00 - 06:00).
    final int yesterdayWeekday = moment.weekday == 1 ? 7 : moment.weekday - 1;
    final DaySchedule? yesterday = _forWeekday(yesterdayWeekday);
    if (yesterday != null &&
        !yesterday.isClosedAllDay &&
        (yesterday.overnight || yesterday.endMinutes! <= yesterday.startMinutes!) &&
        minuteOfDay < yesterday.endMinutes!) {
      return true;
    }

    return false;
  }

  /// Bugünün açılış saati (`"09:00"`); kapalıysa veya bilinmiyorsa null.
  String? openingLabelFor(DateTime moment) {
    final DaySchedule? today = _forWeekday(moment.weekday);
    if (today == null || today.isClosedAllDay) return null;
    return DaySchedule._hhmm(today.startMinutes!);
  }

  /// Bugünün kapanış saati (`"17:00"`).
  String? closingLabelFor(DateTime moment) {
    final DaySchedule? today = _forWeekday(moment.weekday);
    if (today == null || today.isClosedAllDay) return null;
    return DaySchedule._hhmm(today.endMinutes!);
  }

  DaySchedule? _forWeekday(int weekday) {
    for (final DaySchedule d in days) {
      if (d.weekday == weekday) return d;
    }
    return null;
  }

  factory OpeningHours.fromJson(Object? raw) {
    if (raw is! List) return const OpeningHours.empty();
    return OpeningHours(
      raw
          .whereType<Map<String, dynamic>>()
          .map(DaySchedule.fromJson)
          .toList(growable: false),
    );
  }

  List<Map<String, dynamic>> toJson() =>
      days.map((DaySchedule d) => d.toJson()).toList();
}
