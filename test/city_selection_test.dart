import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:mihrab/domain/prayer_schedule.dart';
import 'package:mihrab/infrastructure/city_preferences.dart';
import 'package:mihrab/infrastructure/dumk_client.dart';
import 'package:mihrab/infrastructure/schedule_repository.dart';

/// `/cities/` item in the shape returned by api.muftyat.kz (verified 2026-12).
const petropavl = {
  'id': 33,
  'title': 'Петропавл қаласы',
  'lng': '69.140833',
  'lat': '54.862222',
  'timezone': '5',
  'region': 'Солтүстік Қазақстан облысы',
  'district': null,
  'distance': 1.2,
};

http.Response jsonResponse(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('City.fromDumk keeps exact DUMK coordinates', () {
    final city = City.fromDumk(petropavl);
    expect(city.name, 'Петропавл қаласы');
    expect(city.latitude, 54.862222);
    expect(city.dumkLatitude, '54.862222');
    expect(city.dumkLongitude, '69.140833');
    expect(city.zone, City.kazakhstanZone);
    expect(city.region, 'Солтүстік Қазақстан облысы');
    expect(city.hasDumk, isTrue);
  });

  test('City.fromDumk rejects malformed entries', () {
    expect(
      () => City.fromDumk({...petropavl, 'lat': '95.0'}),
      throwsFormatException,
    );
    expect(
      () => City.fromDumk({...petropavl, 'lng': '1e5'}),
      throwsFormatException,
    );
    expect(
      () => City.fromDumk({...petropavl, 'title': ''}),
      throwsFormatException,
    );
  });

  test('City JSON roundtrip and equality', () {
    final city = City.fromDumk(petropavl);
    final restored = City.fromJson(
      jsonDecode(jsonEncode(city.toJson())) as Map<String, dynamic>,
    );
    expect(restored, city);
    expect(restored.hashCode, city.hashCode);
    expect(restored.dumkId, 33);
    expect(City.all.indexOf(City.all[3]), 3);
  });

  group('CityPreferences', () {
    test('legacy index from older versions is still read', () async {
      SharedPreferences.setMockInitialValues({'city': 2});
      final prefs = await SharedPreferences.getInstance();
      expect(CityPreferences.read(prefs), City.all[2]);
      expect(CityPreferences.hasSelection(prefs), isTrue);
    });

    test('any DUMK settlement is stored and restored', () async {
      SharedPreferences.setMockInitialValues({'city': 2});
      final prefs = await SharedPreferences.getInstance();
      final city = City.fromDumk(petropavl);
      await CityPreferences.write(prefs, city);
      expect(CityPreferences.read(prefs), city);
      // Not a built-in city: the legacy index must not point elsewhere.
      expect(prefs.containsKey(CityPreferences.legacyKey), isFalse);
    });

    test('corrupt value falls back to the default city', () async {
      SharedPreferences.setMockInitialValues({
        CityPreferences.key: '{"name":"x","zone":"Mars/Base"}',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(CityPreferences.read(prefs), City.all.first);
    });
  });

  group('DumkClient city lookup', () {
    test('search parses results and skips broken rows', () async {
      Uri? requested;
      final client = DumkClient(
        MockClient((request) async {
          requested = request.url;
          return jsonResponse({
            'count': 2,
            'next': null,
            'results': [
              petropavl,
              {'id': 1, 'title': 'broken'},
            ],
          });
        }),
      );
      final cities = await client.searchCities(' Петропавловск ');
      expect(cities, [City.fromDumk(petropavl)]);
      expect(requested!.queryParameters['search'], 'Петропавловск');
    });

    test('Russian spelling without alias retries by prefix', () async {
      final queries = <String>[];
      final client = DumkClient(
        MockClient((request) async {
          final q = request.url.queryParameters['search']!;
          queries.add(q);
          return jsonResponse({
            'count': 0,
            'results': [if (q == 'Талды') petropavl],
          });
        }),
      );
      expect(await client.searchCities('Талдыкорган'), hasLength(1));
      expect(queries, ['Талдыкорган', 'Талды']);
    });

    test('short query does not hit the network', () async {
      final client = DumkClient(
        MockClient((_) async => throw StateError('no request expected')),
      );
      expect(await client.searchCities('П'), isEmpty);
    });

    test('nearest sends coordinates rounded to about 1 km', () async {
      Uri? requested;
      final client = DumkClient(
        MockClient((request) async {
          requested = request.url;
          return jsonResponse({'count': 1, 'results': [petropavl]});
        }),
      );
      await client.nearestCities(54.8712345, 69.1498765);
      expect(requested!.queryParameters['lat'], '54.87');
      expect(requested!.queryParameters['lng'], '69.15');
    });
  });

  test('storing a year keeps only the selected city in the cache', () async {
    SharedPreferences.setMockInitialValues({
      LocalScheduleRepository.key(City.all[0], 2026): '{}',
      LocalScheduleRepository.syncedAtKey(City.all[0], 2026): 'x',
      'unrelated': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalScheduleRepository(prefs);
    final city = City.fromDumk(petropavl);
    final days = <String, dynamic>{
      for (
        var d = DateTime(2026);
        d.year == 2026;
        d = DateTime(d.year, d.month, d.day + 1)
      )
        LocalScheduleRepository.dateKey(d): {
          'fajr': '05:00',
          'sunrise': '06:30',
          'dhuhr': '12:30',
          'asr': '16:00',
          'maghrib': '19:00',
          'isha': '20:30',
        },
    };
    await repo.storeValidatedYear(city, 2026, days);
    expect(repo.hasYear(city, 2026), isTrue);
    expect(repo.hasYear(City.all[0], 2026), isFalse);
    expect(
      prefs.containsKey(LocalScheduleRepository.syncedAtKey(City.all[0], 2026)),
      isFalse,
    );
    expect(prefs.getBool('unrelated'), isTrue);
  });
}
