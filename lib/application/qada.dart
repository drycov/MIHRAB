import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/prayer_diary.dart';
import '../domain/prayer_schedule.dart';
import '../domain/qada.dart';
import '../infrastructure/prayer_diary_repository.dart';
import 'prayer_diary.dart';
import 'schedule.dart';
import 'settings.dart';

/// The SQLite diary exists on Android, iOS and macOS only.
final diarySupportedProvider = Provider<bool>(
  (ref) =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS),
);

/// What the qada ledger needs from the prayer diary.
abstract interface class QadaDiary {
  Future<Map<PrayerKind, int>> missedSince(DateTime since);

  /// Marks the oldest «Пропущен» entry of [kind] since [since] as
  /// «Восполнен». Returns false when there is none.
  Future<bool> repayOldest(PrayerKind kind, DateTime since);
}

class _RepositoryDiary implements QadaDiary {
  const _RepositoryDiary(this.repository);
  final PrayerDiaryRepository repository;

  @override
  Future<Map<PrayerKind, int>> missedSince(DateTime since) =>
      repository.missedSince(since);

  @override
  Future<bool> repayOldest(PrayerKind kind, DateTime since) async {
    final date = await repository.oldestMissed(kind, since);
    if (date == null) return false;
    await repository.mark(date, kind, PrayerStatus.qada);
    return true;
  }
}

class _NoDiary implements QadaDiary {
  const _NoDiary();
  @override
  Future<Map<PrayerKind, int>> missedSince(DateTime since) async => const {};
  @override
  Future<bool> repayOldest(PrayerKind kind, DateTime since) async => false;
}

final qadaDiaryProvider = Provider<QadaDiary>(
  (ref) =>
      ref.watch(diarySupportedProvider)
          ? _RepositoryDiary(ref.watch(diaryRepositoryProvider))
          : const _NoDiary(),
);

class QadaState {
  const QadaState(this.ledger, this.diaryMissed);
  final QadaLedger? ledger;
  final Map<PrayerKind, int> diaryMissed;
}

final qadaProvider = AsyncNotifierProvider<QadaController, QadaState>(
  QadaController.new,
);

class QadaController extends AsyncNotifier<QadaState> {
  static const key = 'qada_v1';

  @override
  Future<QadaState> build() async {
    final ledger = _read();
    if (ledger == null) return const QadaState(null, {});
    Map<PrayerKind, int> missed;
    try {
      missed = await ref.read(qadaDiaryProvider).missedSince(ledger.startedAt);
    } catch (e) {
      debugPrint('Qada: diary unavailable: $e');
      missed = const {};
    }
    return QadaState(ledger, missed);
  }

  QadaLedger? _read() {
    final raw = ref.read(preferencesProvider).getString(key);
    if (raw == null) return null;
    try {
      return QadaLedger.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(QadaLedger ledger) async {
    final prefs = ref.read(preferencesProvider);
    if (!await prefs.setString(key, jsonEncode(ledger.toJson()))) {
      throw StateError('Qada save failed');
    }
  }

  /// Starts tracking today with an initial debt (estimate or zeros).
  Future<void> start(Map<QadaPrayer, int> initial, {bool witr = true}) async {
    final day = ref.read(localDayProvider);
    final ledger = QadaLedger(
      startedAt: DateTime.utc(day.year, day.month, day.day),
      balance: Map.unmodifiable({
        for (final e in initial.entries)
          if (e.value > 0) e.key: e.value.clamp(0, QadaLedger.maxCount),
      }),
      witr: witr,
    );
    await _save(ledger);
    ref.invalidateSelf();
    await future;
  }

  Future<void> _update(
    QadaLedger Function(QadaLedger, QadaState) change,
  ) async {
    final current = await future;
    final ledger = current.ledger;
    if (ledger == null) throw StateError('Qada tracking not started');
    final next = change(ledger, current);
    await _save(next);
    state = AsyncData(QadaState(next, current.diaryMissed));
  }

  Future<void> add(QadaPrayer p, [int count = 1]) =>
      _update((l, _) => l.add(p, count));

  Future<void> setRemaining(QadaPrayer p, int value) =>
      _update((l, s) => l.setRemaining(p, value, s.diaryMissed));

  Future<void> setPace(int value) => _update((l, _) => l.withPace(value));

  Future<void> setWitr(bool value) => _update((l, _) => l.withWitr(value));

  /// One made-up prayer: the manual debt first, then the oldest diary miss
  /// (which the diary then shows as «Восполнен»). Returns false when there
  /// is nothing left to make up.
  Future<bool> repay(QadaPrayer p) async {
    final current = await future;
    final ledger = current.ledger;
    if (ledger == null) return false;
    if (ledger.balanceOf(p) > 0) {
      await _update((l, _) => l.repayFromBalance(p));
      return true;
    }
    final kind = p.kind;
    if (kind == null ||
        !await ref
            .read(qadaDiaryProvider)
            .repayOldest(kind, ledger.startedAt)) {
      return false;
    }
    final next = ledger.repayFromDiary(p);
    await _save(next);
    ref.invalidate(diaryDayProvider);
    ref.invalidate(prayerStatisticsProvider);
    ref.invalidateSelf();
    await future;
    return true;
  }

  /// Diary entries changed elsewhere: recount misses.
  void diaryChanged() => ref.invalidateSelf();

  Future<void> reset() async {
    await ref.read(preferencesProvider).remove(key);
    ref.invalidateSelf();
    await future;
  }
}
