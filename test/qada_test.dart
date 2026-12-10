import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:mihrab/application/qada.dart';
import 'package:mihrab/application/settings.dart';
import 'package:mihrab/domain/prayer_schedule.dart';
import 'package:mihrab/domain/qada.dart';
import 'package:mihrab/features/diary/qada_screen.dart';

/// In-memory diary: list of missed prayers by kind and date.
class FakeDiary implements QadaDiary {
  final missed = <({PrayerKind kind, DateTime date})>[];
  final repaidInDiary = <({PrayerKind kind, DateTime date})>[];

  @override
  Future<Map<PrayerKind, int>> missedSince(DateTime since) async {
    final result = <PrayerKind, int>{};
    for (final m in missed) {
      if (!m.date.isBefore(since)) result[m.kind] = (result[m.kind] ?? 0) + 1;
    }
    return result;
  }

  @override
  Future<bool> repayOldest(PrayerKind kind, DateTime since) async {
    final candidates =
        missed.where((m) => m.kind == kind && !m.date.isBefore(since)).toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    if (candidates.isEmpty) return false;
    missed.remove(candidates.first);
    repaidInDiary.add(candidates.first);
    return true;
  }
}

Future<ProviderContainer> container(FakeDiary diary) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      preferencesProvider.overrideWithValue(prefs),
      qadaDiaryProvider.overrideWithValue(diary),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  setUpAll(tzdata.initializeTimeZones);
  final start = DateTime.utc(2026, 12, 1);

  group('QadaLedger', () {
    test('estimate counts every prayer once per day', () {
      final e = QadaLedger.estimate(years: 1, months: 2, days: 3);
      expect(e.length, 6);
      expect(e[QadaPrayer.fajr], 365 + 60 + 3);
      expect(e[QadaPrayer.witr], 428);
    });

    test('estimate removes exempt days and optional witr', () {
      final e = QadaLedger.estimate(
        months: 3,
        exemptDaysPerMonth: 6,
        witr: false,
      );
      expect(e.containsKey(QadaPrayer.witr), isFalse);
      expect(e[QadaPrayer.isha], 90 - 18);
      expect(
        () => QadaLedger.estimate(days: 1, exemptDaysPerMonth: 16),
        throwsRangeError,
      );
    });

    test('debt includes diary misses; forecast follows the longest debt', () {
      final ledger = QadaLedger(
        startedAt: start,
        balance: {QadaPrayer.fajr: 10, QadaPrayer.witr: 3},
        pace: 3,
      );
      final diary = {PrayerKind.fajr: 2, PrayerKind.asr: 1};
      expect(ledger.remaining(QadaPrayer.fajr, diary), 12);
      expect(ledger.remaining(QadaPrayer.asr, diary), 1);
      expect(ledger.totalRemaining(diary), 16);
      expect(ledger.daysToFinish(diary), 4); // ceil(12 / 3)
    });

    test('repay moves one prayer from debt to progress', () {
      var ledger = QadaLedger(startedAt: start, balance: {QadaPrayer.asr: 2});
      ledger = ledger.repayFromBalance(QadaPrayer.asr);
      expect(ledger.balanceOf(QadaPrayer.asr), 1);
      expect(ledger.totalRepaid, 1);
      expect(ledger.progress(const {}), 0.5);
      ledger = ledger.repayFromBalance(QadaPrayer.asr);
      expect(() => ledger.repayFromBalance(QadaPrayer.asr), throwsStateError);
    });

    test('setRemaining never goes below diary misses', () {
      final ledger = QadaLedger(
        startedAt: start,
      ).setRemaining(QadaPrayer.dhuhr, 1, {PrayerKind.dhuhr: 4});
      expect(ledger.remaining(QadaPrayer.dhuhr, {PrayerKind.dhuhr: 4}), 4);
      expect(ledger.balanceOf(QadaPrayer.dhuhr), 0);
    });

    test('JSON roundtrip and corrupt input', () {
      final ledger = QadaLedger(
        startedAt: start,
        balance: {QadaPrayer.maghrib: 7},
        repaid: {QadaPrayer.maghrib: 2},
        pace: 2,
        witr: false,
      );
      final restored = QadaLedger.fromJson(
        jsonDecode(jsonEncode(ledger.toJson())) as Map<String, dynamic>,
      );
      expect(restored.startedAt, start);
      expect(restored.balanceOf(QadaPrayer.maghrib), 7);
      expect(restored.repaidOf(QadaPrayer.maghrib), 2);
      expect(restored.pace, 2);
      expect(restored.witr, isFalse);
      expect(() => QadaLedger.fromJson({'v': 2}), throwsFormatException);
      final clamped = QadaLedger.fromJson({
        'v': 1,
        'startedAt': '2026-12-01',
        'balance': {'fajr': -5, 'asr': 'x'},
        'pace': 99,
      });
      expect(clamped.balanceOf(QadaPrayer.fajr), 0);
      expect(clamped.pace, QadaLedger.maxPace);
    });
  });

  group('QadaController', () {
    test('repay uses manual debt first, then the oldest diary miss', () async {
      final diary = FakeDiary();
      final c = await container(diary);
      await c.read(qadaProvider.future);
      await c.read(qadaProvider.notifier).start({QadaPrayer.fajr: 1});
      final startedAt = c.read(qadaProvider).value!.ledger!.startedAt;
      diary.missed.addAll([
        (kind: PrayerKind.fajr, date: startedAt.add(const Duration(days: 2))),
        (kind: PrayerKind.fajr, date: startedAt),
        // Before tracking started: already part of the estimate.
        (
          kind: PrayerKind.fajr,
          date: startedAt.subtract(const Duration(days: 1)),
        ),
      ]);
      c.read(qadaProvider.notifier).diaryChanged();
      var state = await c.read(qadaProvider.future);
      expect(state.ledger!.remaining(QadaPrayer.fajr, state.diaryMissed), 3);

      expect(
        await c.read(qadaProvider.notifier).repay(QadaPrayer.fajr),
        isTrue,
      );
      state = await c.read(qadaProvider.future);
      expect(state.ledger!.balanceOf(QadaPrayer.fajr), 0);
      expect(diary.repaidInDiary, isEmpty);

      expect(
        await c.read(qadaProvider.notifier).repay(QadaPrayer.fajr),
        isTrue,
      );
      state = await c.read(qadaProvider.future);
      expect(diary.repaidInDiary.single.date, startedAt);
      expect(state.ledger!.remaining(QadaPrayer.fajr, state.diaryMissed), 1);
      expect(state.ledger!.totalRepaid, 2);
    });

    test(
      'nothing to repay returns false; witr never touches the diary',
      () async {
        final diary = FakeDiary();
        final c = await container(diary);
        await c.read(qadaProvider.future);
        await c.read(qadaProvider.notifier).start(const {});
        expect(
          await c.read(qadaProvider.notifier).repay(QadaPrayer.witr),
          isFalse,
        );
        expect(
          await c.read(qadaProvider.notifier).repay(QadaPrayer.isha),
          isFalse,
        );
      },
    );

    test('ledger survives restart and reset removes it', () async {
      final diary = FakeDiary();
      final c = await container(diary);
      await c.read(qadaProvider.future);
      await c.read(qadaProvider.notifier).start({QadaPrayer.asr: 5});
      await c.read(qadaProvider.notifier).setPace(2);
      final prefs = c.read(preferencesProvider);
      final again = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          qadaDiaryProvider.overrideWithValue(diary),
        ],
      );
      addTearDown(again.dispose);
      final restored = (await again.read(qadaProvider.future)).ledger!;
      expect(restored.balanceOf(QadaPrayer.asr), 5);
      expect(restored.pace, 2);
      await again.read(qadaProvider.notifier).reset();
      expect((await again.read(qadaProvider.future)).ledger, isNull);
    });
  });

  testWidgets('setup by period, then make up a prayer', (tester) async {
    SharedPreferences.setMockInitialValues({'app_locale_v1': 'ru'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          qadaDiaryProvider.overrideWithValue(FakeDiary()),
          diarySupportedProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const QadaScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Дней'), '10');
    await tester.pump();
    expect(find.text('По каждому намазу: 10'), findsOneWidget);
    await tester.tap(find.text('Начать учёт'));
    await tester.pumpAndSettle();

    expect(find.text('60'), findsOneWidget); // 6 prayers × 10
    final firstRepay = find.text('Восполнил').first;
    await tester.ensureVisible(firstRepay);
    await tester.tap(firstRepay);
    await tester.pumpAndSettle();
    expect(find.text('Осталось: 9'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(find.text('59'), findsOneWidget);
    expect(find.text('Восполнено: 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
