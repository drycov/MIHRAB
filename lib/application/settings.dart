import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/prayer_schedule.dart';
import '../infrastructure/city_preferences.dart';

final preferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('Preferences not initialized'),
);
final settingsProvider = NotifierProvider<SettingsController, Settings>(
  SettingsController.new,
);

class Settings {
  const Settings({
    required this.city,
    required this.hanafi,
    required this.light,
  });
  final City city;
  final bool hanafi, light;
  Settings copyWith({City? city, bool? hanafi, bool? light}) => Settings(
    city: city ?? this.city,
    hanafi: hanafi ?? this.hanafi,
    light: light ?? this.light,
  );
}

class SettingsController extends Notifier<Settings> {
  @override
  Settings build() {
    final prefs = ref.watch(preferencesProvider);
    return Settings(
      city: CityPreferences.read(prefs),
      hanafi: prefs.getBool('hanafi') ?? true,
      light: prefs.getBool('light') ?? false,
    );
  }

  Future<void> city(City value) async {
    await CityPreferences.write(ref.read(preferencesProvider), value);
    state = state.copyWith(city: value);
  }

  Future<void> hanafi(bool value) async {
    if (!await ref.read(preferencesProvider).setBool('hanafi', value)) {
      throw StateError('Madhab save failed');
    }
    state = state.copyWith(hanafi: value);
  }

  Future<void> light(bool value) async {
    state = state.copyWith(light: value);
    await ref.read(preferencesProvider).setBool('light', value);
  }
}
