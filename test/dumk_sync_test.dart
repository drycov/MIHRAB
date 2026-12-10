import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:mihrab/application/reminder_coordinator.dart';
import 'package:mihrab/application/schedule.dart';
import 'package:mihrab/application/schedule_sync.dart';
import 'package:mihrab/application/settings.dart';
import 'package:mihrab/application/widget_sync.dart';
import 'package:mihrab/domain/prayer_schedule.dart';
import 'package:mihrab/domain/schedule_repository.dart';
import 'package:mihrab/infrastructure/dumk_client.dart';
import 'package:mihrab/infrastructure/schedule_repository.dart';

/// Response in the shape returned by api.muftyat.kz (verified 2026-12).
Map<String, Object?> dumkYear(int year) {
  final rows = <Map<String, String>>[];
  for (
    var d = DateTime.utc(year);
    d.year == year;
    d = d.add(const Duration(days: 1))
  ) {
    final date =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    rows.add({
      'imsak': '06:09',
      'fajr': '05:59',
      'sunrise': '07:21',
      'dhuhr': '11:59',
      'asr': '14:48',
      'sunset': '16:27',
      'maghrib': '16:30',
      'isha': '17:53',
      'midnight': '23:56',
      'Date': date,
    });
  }
  return {
    'result': rows,
    'latitude': '43.238293',
    'longitude': '76.945465',
    'year': year,
    'city': 'Алматы қаласы',
  };
}

http.Response jsonResponse(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class _QuietCoordinator extends ReminderCoordinator {
  _QuietCoordinator(super.ref);
  int refreshes = 0;
  @override
  Future<String> refresh() async {
    refreshes++;
    return 'ok';
  }
}

class _QuietWidgets extends WidgetSync {
  _QuietWidgets(super.ref);
  @override
  Future<void> refresh() async {}
}

Future<ProviderContainer> container(
  http.Client client, {
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues({'city': 1, ...prefs});
  final preferences = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      preferencesProvider.overrideWithValue(preferences),
      dumkClientProvider.overrideWithValue(DumkClient(client)),
      reminderCoordinatorProvider.overrideWith(_QuietCoordinator.new),
      widgetSyncProvider.overrideWith(_QuietWidgets.new),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  setUpAll(tzdata.initializeTimeZones);
  final almaty = City.all[1];
  final noon = DateTime.utc(2026, 6, 1, 6);

  group('DumkYearCodec', () {
    test('normalizes real response shape', () {
      final days = DumkYearCodec.normalize(dumkYear(2026), 2026);
      expect(days, hasLength(365));
      expect(days['2026-01-01'], {
        'fajr': '05:59',
        'sunrise': '07:21',
        'dhuhr': '11:59',
        'asr': '14:48',
        'maghrib': '16:30',
        'isha': '17:53',
      });
    });

    test('rejects incomplete, foreign-year and malformed data', () {
      final short = dumkYear(2026);
      (short['result'] as List).removeLast();
      expect(() => DumkYearCodec.normalize(short, 2026), throwsFormatException);
      expect(
        () => DumkYearCodec.normalize(dumkYear(2027), 2026),
        throwsFormatException,
      );
      expect(
        () => DumkYearCodec.normalize({'detail': 'x'}, 2026),
        throwsFormatException,
      );
      final broken = dumkYear(2026);
      ((broken['result'] as List).first as Map).remove('isha');
      expect(
        () => DumkYearCodec.normalize(broken, 2026),
        throwsFormatException,
      );
    });

    test('leap year needs 366 days', () {
      expect(DumkYearCodec.normalize(dumkYear(2028), 2028), hasLength(366));
    });
  });

  test('client requests exact DUMK coordinates', () async {
    Uri? requested;
    final client = DumkClient(
      MockClient((request) async {
        requested = request.url;
        return jsonResponse(dumkYear(2026));
      }),
    );
    await client.fetchCityYear(almaty, 2026);
    expect(
      requested.toString(),
      'https://api.muftyat.kz/prayer-times/2026/43.238293/76.945465',
    );
  });

  test('sync stores the year and switches the source to DUMK', () async {
    var calls = 0;
    final c = await container(
      MockClient((request) async {
        calls++;
        return jsonResponse(dumkYear(2026));
      }),
    );
    final day = (city: City.all[1], hanafi: true, year: 2026, month: 6, day: 1);
    expect(
      c.read(dailyScheduleProvider(day)).source,
      ScheduleSource.astronomical,
    );

    await c.read(dumkSyncProvider.notifier).ensureFresh(now: noon);

    expect(calls, 1);
    expect(c.read(dumkSyncProvider).error, isNull);
    final schedule = c.read(dailyScheduleProvider(day));
    expect(schedule.source, ScheduleSource.dumkCache);
    expect(schedule.slots.first.time.hour, 5);
    expect(schedule.slots.first.time.minute, 59);
    final coordinator =
        c.read(reminderCoordinatorProvider) as _QuietCoordinator;
    expect(coordinator.refreshes, 1);

    // Fresh cache: no new request.
    await c.read(dumkSyncProvider.notifier).ensureFresh(now: noon);
    expect(calls, 1);
  });

  test('network failure keeps calculation and reports an error', () async {
    final c = await container(MockClient((_) async => http.Response('', 503)));
    await c.read(dumkSyncProvider.notifier).ensureFresh(now: noon);
    expect(c.read(dumkSyncProvider).error, DumkSyncController.networkError);
    final day = (city: City.all[1], hanafi: true, year: 2026, month: 6, day: 1);
    expect(
      c.read(dailyScheduleProvider(day)).source,
      ScheduleSource.astronomical,
    );
  });

  test('disabled preference or Shafi madhab never calls the API', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return jsonResponse(dumkYear(2026));
    });
    final off = await container(
      client,
      prefs: {LocalScheduleRepository.enabledKey: false},
    );
    await off.read(dumkSyncProvider.notifier).ensureFresh(now: noon);
    final shafi = await container(client, prefs: {'hanafi': false});
    await shafi.read(dumkSyncProvider.notifier).ensureFresh(now: noon);
    expect(calls, 0);
  });

  test('turning DUMK off falls back to calculation immediately', () async {
    final c = await container(
      MockClient((_) async => jsonResponse(dumkYear(2026))),
    );
    await c.read(dumkSyncProvider.notifier).ensureFresh(now: noon);
    final day = (city: City.all[1], hanafi: true, year: 2026, month: 6, day: 1);
    expect(c.read(dailyScheduleProvider(day)).source, ScheduleSource.dumkCache);
    await c.read(dumkSyncProvider.notifier).setEnabled(false);
    expect(
      c.read(dailyScheduleProvider(day)).source,
      ScheduleSource.astronomical,
    );
  });

  test(
    'December also fetches next year; its failure is not an error',
    () async {
      final years = <String>[];
      final c = await container(
        MockClient((request) async {
          final year = request.url.pathSegments[1];
          years.add(year);
          return year == '2026'
              ? jsonResponse(dumkYear(2026))
              : http.Response('', 404);
        }),
      );
      await c
          .read(dumkSyncProvider.notifier)
          .ensureFresh(now: DateTime.utc(2026, 12, 20, 6));
      expect(years, ['2026', '2027']);
      expect(c.read(dumkSyncProvider).error, isNull);
    },
  );
}
