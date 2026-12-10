import 'prayer_schedule.dart';

/// Prayers that are made up (қаза). Witr is wajib in the Hanafi madhab and
/// is made up too; it has no diary entry.
enum QadaPrayer {
  fajr('Фаджр', PrayerKind.fajr),
  dhuhr('Зухр', PrayerKind.dhuhr),
  asr('Аср', PrayerKind.asr),
  maghrib('Магриб', PrayerKind.maghrib),
  isha('Иша', PrayerKind.isha),
  witr('Витр', null);

  const QadaPrayer(this.label, this.kind);
  final String label;

  /// Matching diary prayer, or null for witr.
  final PrayerKind? kind;
}

/// Ledger of missed prayers to be made up.
///
/// The debt of each prayer is [balance] (entered by estimate or by hand)
/// plus the prayers marked «Пропущен» in the diary on or after [startedAt].
/// Diary entries are counted live, so marking such a prayer «Восполнен» in
/// the diary reduces the debt without touching the ledger.
class QadaLedger {
  const QadaLedger({
    required this.startedAt,
    this.balance = const {},
    this.repaid = const {},
    this.pace = 1,
    this.witr = true,
  });

  /// UTC date from which diary misses are added to the debt.
  final DateTime startedAt;
  final Map<QadaPrayer, int> balance;

  /// Prayers made up through this ledger, for progress.
  final Map<QadaPrayer, int> repaid;

  /// Planned made-up prayers of each kind per day.
  final int pace;
  final bool witr;

  static const maxPace = 10;
  static const maxCount = 200000;

  Iterable<QadaPrayer> get prayers =>
      QadaPrayer.values.where((p) => witr || p != QadaPrayer.witr);

  int balanceOf(QadaPrayer p) => balance[p] ?? 0;
  int repaidOf(QadaPrayer p) => repaid[p] ?? 0;

  int remaining(QadaPrayer p, Map<PrayerKind, int> diaryMissed) =>
      balanceOf(p) + (p.kind == null ? 0 : diaryMissed[p.kind] ?? 0);

  int totalRemaining(Map<PrayerKind, int> diaryMissed) =>
      prayers.fold(0, (sum, p) => sum + remaining(p, diaryMissed));

  int get totalRepaid => prayers.fold(0, (sum, p) => sum + repaidOf(p));

  /// Share of the debt already made up, 0..1.
  double progress(Map<PrayerKind, int> diaryMissed) {
    final left = totalRemaining(diaryMissed);
    final done = totalRepaid;
    return left + done == 0 ? 1 : done / (left + done);
  }

  /// Days needed at [pace]: the longest prayer debt sets the length.
  int daysToFinish(Map<PrayerKind, int> diaryMissed) {
    var longest = 0;
    for (final p in prayers) {
      final left = remaining(p, diaryMissed);
      if (left > longest) longest = left;
    }
    return (longest + pace - 1) ~/ pace;
  }

  QadaLedger add(QadaPrayer p, int count) {
    if (count < 1) throw ArgumentError.value(count, 'count');
    return _with(
      balance: {
        ...balance,
        p: (balanceOf(p) + count).clamp(0, maxCount).toInt(),
      },
    );
  }

  /// Records one made-up prayer taken from the manual balance.
  QadaLedger repayFromBalance(QadaPrayer p) {
    if (balanceOf(p) < 1) throw StateError('Nothing to repay for ${p.name}');
    return _with(
      balance: {...balance, p: balanceOf(p) - 1},
      repaid: {...repaid, p: repaidOf(p) + 1},
    );
  }

  /// Records one made-up prayer that was a diary miss (the diary entry is
  /// changed to «Восполнен» by the caller).
  QadaLedger repayFromDiary(QadaPrayer p) =>
      _with(repaid: {...repaid, p: repaidOf(p) + 1});

  /// Sets the debt so that [remaining] equals [value]. Diary misses cannot
  /// be removed here, so the result is never below them.
  QadaLedger setRemaining(
    QadaPrayer p,
    int value,
    Map<PrayerKind, int> diaryMissed,
  ) {
    final fromDiary = p.kind == null ? 0 : diaryMissed[p.kind] ?? 0;
    final manual = (value - fromDiary).clamp(0, maxCount).toInt();
    return _with(balance: {...balance, p: manual});
  }

  QadaLedger withPace(int value) =>
      _with(pace: value.clamp(1, maxPace).toInt());

  QadaLedger withWitr(bool value) => _with(witr: value);

  QadaLedger _with({
    Map<QadaPrayer, int>? balance,
    Map<QadaPrayer, int>? repaid,
    int? pace,
    bool? witr,
  }) => QadaLedger(
    startedAt: startedAt,
    balance: Map.unmodifiable(balance ?? this.balance),
    repaid: Map.unmodifiable(repaid ?? this.repaid),
    pace: pace ?? this.pace,
    witr: witr ?? this.witr,
  );

  /// Debt for a period without prayer: every prayer once per day.
  ///
  /// [exemptDaysPerMonth] removes days on which prayer is not obligatory
  /// (for example during menstruation), averaged per 30 days.
  static Map<QadaPrayer, int> estimate({
    int years = 0,
    int months = 0,
    int days = 0,
    int exemptDaysPerMonth = 0,
    bool witr = true,
  }) {
    if (years < 0 || months < 0 || days < 0) {
      throw ArgumentError('Negative period');
    }
    if (exemptDaysPerMonth < 0 || exemptDaysPerMonth > 15) {
      throw RangeError.range(exemptDaysPerMonth, 0, 15);
    }
    final total = years * 365 + months * 30 + days;
    final exempt = (total * exemptDaysPerMonth / 30).round();
    final count = (total - exempt).clamp(0, maxCount).toInt();
    return {
      for (final p in QadaPrayer.values)
        if (witr || p != QadaPrayer.witr) p: count,
    };
  }

  Map<String, Object?> toJson() => {
    'v': 1,
    'startedAt': _date(startedAt),
    'balance': {for (final e in balance.entries) e.key.name: e.value},
    'repaid': {for (final e in repaid.entries) e.key.name: e.value},
    'pace': pace,
    'witr': witr,
  };

  factory QadaLedger.fromJson(Map<String, dynamic> json) {
    final started = DateTime.tryParse('${json['startedAt']}');
    if (json['v'] != 1 || started == null) {
      throw const FormatException('Qada ledger');
    }
    Map<QadaPrayer, int> counts(Object? raw) {
      if (raw is! Map) return const {};
      final result = <QadaPrayer, int>{};
      for (final p in QadaPrayer.values) {
        final value = raw[p.name];
        if (value is int && value >= 0) {
          result[p] = value.clamp(0, maxCount).toInt();
        }
      }
      return Map.unmodifiable(result);
    }

    final pace = json['pace'];
    return QadaLedger(
      startedAt: DateTime.utc(started.year, started.month, started.day),
      balance: counts(json['balance']),
      repaid: counts(json['repaid']),
      pace: pace is int ? pace.clamp(1, maxPace).toInt() : 1,
      witr: json['witr'] != false,
    );
  }

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
