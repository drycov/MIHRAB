import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:timezone/timezone.dart' as tz;
import '../domain/prayer_schedule.dart';
import '../domain/schedule_repository.dart' show DumkYearCodec;
import '../infrastructure/dumk_client.dart';
import '../infrastructure/schedule_repository.dart';
import 'reminder_coordinator.dart';
import 'schedule.dart';
import 'settings.dart';
import 'widget_sync.dart';

final dumkClientProvider = Provider<DumkClient>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return DumkClient(client);
});

final dumkSyncProvider = NotifierProvider<DumkSyncController, DumkSyncState>(
  DumkSyncController.new,
);

class DumkSyncState {
  const DumkSyncState({this.busy = false, this.error});
  final bool busy;

  /// Untranslated user-facing message of the last failed sync.
  final String? error;
}

/// Downloads the official DUMK timetable into [LocalScheduleRepository].
///
/// The cache holds whole validated years. The current year is fetched when
/// missing or older than [staleAfter]; in December the next year is fetched
/// too so reminders planned across New Year stay official. A failure never
/// removes existing data: the app keeps using the cache or MWL calculation.
class DumkSyncController extends Notifier<DumkSyncState> {
  static const staleAfter = Duration(days: 30);
  static const retryAfter = Duration(hours: 1);
  static const networkError = 'Нет связи с сервером ДУМК';
  static const formatError = 'ДУМК вернул некорректное расписание';

  final _autoAttempts = <String, DateTime>{};

  @override
  DumkSyncState build() => const DumkSyncState();

  LocalScheduleRepository get _repository =>
      ref.read(localScheduleRepositoryProvider);

  /// Turns the official timetable on or off and replans reminders.
  Future<void> setEnabled(bool value) async {
    final prefs = ref.read(preferencesProvider);
    if (!await prefs.setBool(LocalScheduleRepository.enabledKey, value)) {
      throw StateError('DUMK preference save failed');
    }
    state = const DumkSyncState();
    await _scheduleChanged();
    if (value) await ensureFresh();
  }

  /// Automatic sync on start, resume and city change. Quiet and throttled.
  Future<void> ensureFresh({DateTime? now}) async {
    final city = _eligibleCity();
    if (city == null || state.busy) return;
    final instant = now ?? DateTime.now();
    final year = _localYear(city, instant);
    final needed = <int>[
      if (_isStale(city, year)) year,
      if (_localMonth(city, instant) == 12 &&
          !_repository.hasYear(city, year + 1))
        year + 1,
    ];
    needed.removeWhere((y) {
      final last = _autoAttempts[_attemptKey(city, y)];
      return last != null && instant.difference(last) < retryAfter;
    });
    if (needed.isEmpty) return;
    for (final y in needed) {
      _autoAttempts[_attemptKey(city, y)] = instant;
    }
    await _sync(city, needed, requiredYear: year);
  }

  /// Manual refresh from settings. Returns true on success.
  Future<bool> syncNow() async {
    final city = _eligibleCity();
    if (city == null || state.busy) return false;
    final now = DateTime.now();
    final year = _localYear(city, now);
    return _sync(city, [
      year,
      if (_localMonth(city, now) == 12) year + 1,
    ], requiredYear: year);
  }

  City? _eligibleCity() {
    final settings = ref.read(settingsProvider);
    if (!settings.hanafi || !_repository.enabled || !settings.city.hasDumk) {
      return null;
    }
    return settings.city;
  }

  bool _isStale(City city, int year) {
    if (!_repository.hasYear(city, year)) return true;
    final synced = _repository.syncedAt(city, year);
    return synced == null || DateTime.now().difference(synced) > staleAfter;
  }

  Future<bool> _sync(
    City city,
    List<int> years, {
    required int requiredYear,
  }) async {
    state = const DumkSyncState(busy: true);
    String? error;
    var changed = false;
    for (final year in years) {
      try {
        final json = await ref
            .read(dumkClientProvider)
            .fetchCityYear(city, year);
        final days = DumkYearCodec.normalize(json, year);
        await _repository.storeValidatedYear(city, year, days);
        changed = true;
      } catch (e) {
        debugPrint('DUMK sync $year failed: $e');
        // The next year may not be published yet; only the current year
        // is reported to the user.
        if (year == requiredYear) {
          error = e is FormatException ? formatError : networkError;
        }
      }
    }
    state = DumkSyncState(error: error);
    if (changed) await _scheduleChanged();
    return error == null;
  }

  Future<void> _scheduleChanged() async {
    ref.read(scheduleRevisionProvider.notifier).state++;
    try {
      await ref.read(widgetSyncProvider).refresh();
      await ref.read(reminderCoordinatorProvider).refresh();
    } catch (e) {
      debugPrint('Replan after DUMK change failed: $e');
    }
  }

  static String _attemptKey(City city, int year) =>
      LocalScheduleRepository.key(city, year);
  static tz.TZDateTime _local(City city, DateTime instant) =>
      tz.TZDateTime.from(instant, tz.getLocation(city.zone));
  static int _localYear(City city, DateTime instant) =>
      _local(city, instant).year;
  static int _localMonth(City city, DateTime instant) =>
      _local(city, instant).month;
}
