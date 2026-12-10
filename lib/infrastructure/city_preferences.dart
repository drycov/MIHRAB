import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import '../domain/prayer_schedule.dart';

/// Persists the selected settlement.
///
/// `city_v2` holds the whole [City] as JSON (any DUMK settlement). Older
/// installs stored only an index into [City.all] under `city`; it is still
/// read as a fallback so the background isolate and upgrades keep working.
abstract final class CityPreferences {
  static const key = 'city_v2';
  static const legacyKey = 'city';

  static City read(SharedPreferences prefs) {
    final raw = prefs.getString(key);
    if (raw != null) {
      try {
        final city = City.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        tz.getLocation(city.zone); // Unknown zone → fallback.
        return city;
      } catch (_) {
        // Corrupt value: fall back to the legacy index or default.
      }
    }
    final index = (prefs.getInt(legacyKey) ?? 0).clamp(0, City.all.length - 1);
    return City.all[index.toInt()];
  }

  static bool hasSelection(SharedPreferences prefs) =>
      prefs.containsKey(key) || prefs.containsKey(legacyKey);

  static Future<void> write(SharedPreferences prefs, City city) async {
    tz.getLocation(city.zone);
    if (!await prefs.setString(key, jsonEncode(city.toJson()))) {
      throw StateError('City save failed');
    }
    final preset = City.all.indexOf(city);
    if (preset >= 0) {
      await prefs.setInt(legacyKey, preset);
    } else {
      await prefs.remove(legacyKey);
    }
  }
}
