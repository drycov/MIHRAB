import 'package:timezone/timezone.dart' as tz;
import 'prayer_schedule.dart';

enum ScheduleSource { dumkCache, astronomical }

class DailySchedule {
  const DailySchedule(this.slots, this.source);
  final List<PrayerSlot> slots;
  final ScheduleSource source;
}

abstract interface class ScheduleRepository {
  DailySchedule getDay(City city, DateTime day, {required bool hanafi});
}

abstract final class OfficialDayCodec {
  static List<PrayerSlot> decode(
    City city,
    DateTime day,
    Map<String, dynamic> row,
  ) {
    final zone = tz.getLocation(city.zone);
    final slots = <PrayerSlot>[];
    for (final kind in PrayerKind.values) {
      final value = row[kind.name];
      if (value is! String ||
          !RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$').hasMatch(value)) {
        throw FormatException('Invalid time for ${kind.name}');
      }
      final parts = value.split(':').map(int.parse).toList();
      final time = tz.TZDateTime(
        zone,
        day.year,
        day.month,
        day.day,
        parts[0],
        parts[1],
      );
      if (slots.isNotEmpty && !time.isAfter(slots.last.time)) {
        throw const FormatException('Non-monotonic prayer schedule');
      }
      slots.add(PrayerSlot(kind, time));
    }
    return List.unmodifiable(slots);
  }
}

/// Normalizes the DUMK `/prayer-times/{year}/{lat}/{lng}` response.
///
/// Verified schema (2026-12): `{"result": [{"Date": "2026-01-01",
/// "fajr": "05:59", "sunrise": "07:21", "dhuhr": "11:59", "asr": "14:48",
/// "maghrib": "16:30", "isha": "17:53", ...}, ...], "year": 2026, ...}`.
/// Extra fields (`imsak`, `sunset`, `midnight`) are ignored. The result is
/// keyed by `YYYY-MM-DD` and contains exactly the days of [year]; anything
/// else is rejected with [FormatException] so partial data is never cached.
abstract final class DumkYearCodec {
  static Map<String, Map<String, String>> normalize(Object? json, int year) {
    if (json is! Map) throw const FormatException('DUMK: expected object');
    final reportedYear = json['year'];
    if (reportedYear != null && '$reportedYear' != '$year') {
      throw const FormatException('DUMK: year mismatch');
    }
    final rows = json['result'];
    if (rows is! List) throw const FormatException('DUMK: missing result');
    final days = <String, Map<String, String>>{};
    for (final row in rows) {
      if (row is! Map) throw const FormatException('DUMK: invalid row');
      final date = row['Date'] ?? row['date'];
      if (date is! String ||
          !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
          !date.startsWith('$year-')) {
        throw const FormatException('DUMK: invalid date');
      }
      final normalized = <String, String>{};
      for (final kind in PrayerKind.values) {
        final value = row[kind.name];
        if (value is! String) {
          throw FormatException('DUMK: missing ${kind.name} on $date');
        }
        normalized[kind.name] = value.trim();
      }
      if (days.containsKey(date)) {
        throw const FormatException('DUMK: duplicate date');
      }
      days[date] = normalized;
    }
    final expected =
        DateTime.utc(year + 1).difference(DateTime.utc(year)).inDays;
    if (days.length != expected) {
      throw const FormatException('DUMK: incomplete year');
    }
    return days;
  }
}
