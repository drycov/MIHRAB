# Qada (making up missed prayers)

Diary → «Восполнение намазов» (app bar icon; on platforms without the SQLite diary — web, Windows — a button on the diary placeholder).

## Model

- `QadaLedger` (`lib/domain/qada.dart`): per prayer — Fajr, Dhuhr, Asr, Maghrib, Isha and Witr (wajib in the Hanafi madhab, optional) — a manual `balance` and a `repaid` counter, plus `pace` (made-up prayers of each kind per day, 1–10) and `startedAt`.
- Debt of a prayer = `balance` + diary entries «Пропущен» dated on or after `startedAt`. Diary misses are counted live, so marking one «Восполнен» in the diary reduces the debt; misses before `startedAt` are assumed to be in the initial estimate.
- Estimate: years × 365 + months × 30 + days, minus «дней без обязательного намаза в месяц» (e.g. menstruation) averaged per 30 days; every prayer once per day. Counters can be edited afterwards (tap a row); a count can't be set below the diary misses.
- Forecast: `ceil(longest debt / pace)` days from today.

## Behaviour

- «Восполнил» takes one prayer from the manual balance; when it is zero, the oldest diary miss of that prayer is marked «Восполнен» in the diary. A prayer is never counted twice.
- «+» adds one missed prayer to the manual balance.
- Storage: SharedPreferences `qada_v1` (JSON, versioned). Diary changes invalidate `qadaProvider`. Reset deletes the ledger only, never diary entries.
- Tests: `test/qada_test.dart` (model, controller with an in-memory diary, setup → repay widget flow).
