import 'dart:convert';
import 'package:http/http.dart' as http;
import '../domain/prayer_schedule.dart';

class DumkClient {
  DumkClient(this.client);
  final http.Client client;
  static const host = 'api.muftyat.kz';

  Future<Object?> fetchCities() => _get(Uri.https(host, '/cities/'));

  /// Settlements whose title (Kazakh or Russian name) matches [query].
  ///
  /// Titles are Kazakh and only some have a Russian alias, so a Russian
  /// spelling such as «Талдыкорган» (title «Талдықорған») finds nothing.
  /// In that case the first five letters are tried, where both spellings
  /// usually still agree.
  Future<List<City>> searchCities(String query) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final cities = await _search(q);
    if (cities.isNotEmpty || q.length < 6) return cities;
    return _search(q.substring(0, 5));
  }

  Future<List<City>> _search(String q) async => _cities(
    await _get(Uri.https(host, '/cities/', {'search': q, 'page_size': '30'})),
  );

  /// Settlements nearest to the given point, closest first. Coordinates are
  /// rounded to 0.01° (about 1 km) before they leave the device.
  Future<List<City>> nearestCities(double latitude, double longitude) async {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      throw ArgumentError('Invalid coordinates');
    }
    return _cities(
      await _get(
        Uri.https(host, '/cities/', {
          'lat': latitude.toStringAsFixed(2),
          'lng': longitude.toStringAsFixed(2),
          'page_size': '10',
        }),
      ),
    );
  }

  static List<City> _cities(Object? json) {
    if (json is! Map || json['results'] is! List) {
      throw const FormatException('DUMK: invalid city list');
    }
    final cities = <City>[];
    for (final item in json['results'] as List) {
      if (item is! Map<String, dynamic>) continue;
      try {
        cities.add(City.fromDumk(item));
      } on FormatException {
        // Skip malformed directory entries.
      }
    }
    return cities;
  }

  /// Official timetable for [city], requested with its exact DUMK coordinates.
  Future<Object?> fetchCityYear(City city, int year) {
    if (!city.hasDumk) {
      throw ArgumentError('${city.name} has no DUMK coordinates');
    }
    return fetchYear(year, city.dumkLatitude!, city.dumkLongitude!);
  }

  Future<Object?> fetchYear(int year, String latitude, String longitude) {
    final lat = double.tryParse(latitude), lon = double.tryParse(longitude);
    if (year < 1900 ||
        year > 2200 ||
        lat == null ||
        lon == null ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 90 ||
        lon.abs() > 180) {
      throw ArgumentError('Invalid year or coordinates');
    }
    return _get(Uri.https(host, '/prayer-times/$year/$latitude/$longitude'));
  }

  Future<Object?> _get(Uri uri) async {
    final request = http.Request('GET', uri)..followRedirects = false;
    request.headers['Accept'] = 'application/json';
    final response = await client
        .send(request)
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw StateError('DUMK HTTP ${response.statusCode}');
    }
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 12),
    )) {
      bytes.addAll(chunk);
      if (bytes.length > 4 * 1024 * 1024) {
        throw const FormatException('Response too large');
      }
    }
    return jsonDecode(utf8.decode(bytes));
  }
}
