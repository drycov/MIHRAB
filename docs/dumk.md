# DUMK official timetable

Official docs: https://namaz.muftyat.kz/ru/namaz/api/ · API host: `api.muftyat.kz` (CORS `*`, works from the web build).

## Verified API (2026-12)

- `GET /cities/` — paginated (`count`, `next`, `results`), 5 694 settlements. Each item: `id`, `title` (Kazakh), `lat`, `lng` (strings), `timezone` (`"5"`), `region`, `district`. `?search=` matches titles; `?lat=&lng=` sorts by `distance` (km).
- `GET /prayer-times/{year}/{lat}/{lng}` — `{"result": [...], "latitude", "longitude", "year", "city"}`. `result` has one row per day of the year (365/366) with `Date` (`YYYY-MM-DD`) and local `HH:MM` strings: `imsak`, `fajr`, `sunrise`, `dhuhr`, `asr`, `sunset`, `maghrib`, `isha`, `midnight`. Times are monotonic even in Petropavl in June. The next year is already published in December.
- Request with the exact `lat`/`lng` strings from `/cities/` (stored per city in `City.dumkLatitude/dumkLongitude`), not rounded app coordinates.

## Implementation

- `DumkClient.fetchCityYear` → `DumkYearCodec.normalize` (keeps `fajr…isha`, rejects incomplete/foreign-year/malformed data) → `LocalScheduleRepository.storeValidatedYear` (validates every day again, stores the year in SharedPreferences under `dumk.v1.<lat>.<lng>.<year>` plus `.at` sync timestamp).
- `LocalScheduleRepository.getDay` returns the cached official day when the madhab is Hanafi and `dumk_enabled` (default `true`); otherwise MWL calculation. Countdown, prayer list, calendar, Ramadan, widgets, foreground and WorkManager reminders all read through it.
- `DumkSyncController` (`lib/application/schedule_sync.dart`): automatic sync on app start/resume and city/madhab change when the current year is missing or older than 30 days; in December it also fetches the next year (its failure is silent). Failed automatic attempts are retried after one hour. Success bumps `scheduleRevisionProvider` and replans reminders and widgets. Failures never delete cached data.
- Settings → «Место и расчёт»: toggle «Официальное расписание ДУМК», status (loaded year and date / error / MWL fallback), manual refresh, actual source of today's schedule.

## Settlement selection

- Settings → «Город» and onboarding open `CityPickerScreen`: built-in cities (offline), name search via `/cities/?search=` and «Определить по GPS» via `/cities/?lat=&lng=`. GPS coordinates are rounded to 0.01° (~1 km) before the request; the device position itself comes from `currentDeviceLocation()` (shared with Qibla).
- Search: titles are Kazakh; many have Russian aliases («Караганда» → «Қарағанды қаласы»), some do not («Талдыкорган»). When a query of 6+ letters finds nothing, the first five letters are retried.
- The chosen settlement is stored whole as JSON in `city_v2` (`CityPreferences`); the legacy `city` index is still read for upgrades and the background isolate, and is kept in sync for built-in cities. All DUMK settlements use `Asia/Almaty` (Kazakhstan is UTC+5 since 2024-03-01; the API reports `timezone: "5"` everywhere).
- Only the selected settlement's timetable stays cached; storing a year removes other cities' `dumk.v1.*` keys.

## Next

- Move the cache to SQLite if several cities/years should be kept offline.
- Distribution rights for the timetable still need confirmation before store submission (see `store-metadata.md`).
