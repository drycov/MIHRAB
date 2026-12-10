import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../application/locale.dart';
import '../l10n/mihrab_strings.dart';
import '../application/reminder_coordinator.dart';
import '../application/schedule.dart';
import '../application/schedule_sync.dart';
import '../application/widget_sync.dart';
import '../application/hijri_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/settings.dart';
import '../application/onboarding.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/prayers/prayers_screen.dart';
import '../features/settings/settings_screen.dart';
import 'theme.dart';
import '../shared/islamic_ornaments.dart';
import 'web_navigation_insets.dart';
import '../features/qibla/qibla_screen.dart';
import '../features/calendar/calendar_screen.dart';
import '../features/ramadan/ramadan_screen.dart';
import '../features/quran/quran_screen.dart';

class MihrabApp extends ConsumerWidget {
  const MihrabApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'MIHRAB',
    locale: ref.watch(localeProvider),
    supportedLocales: supportedMihrabLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    theme: MihrabTheme.build(Brightness.light),
    darkTheme: MihrabTheme.build(Brightness.dark),
    themeMode:
        ref.watch(settingsProvider.select((s) => s.light))
            ? ThemeMode.light
            : ThemeMode.dark,
    home:
        ref.watch(onboardingProvider)
            ? const AppShell()
            : const OnboardingScreen(),
  );
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});
  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  String? reminderError;
  int index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refreshReminders();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshReminders();
  }

  Future<void> refreshReminders() async {
    // Fetches the official DUMK timetable when missing or stale; on success
    // it replans reminders and widgets itself.
    unawaited(ref.read(dumkSyncProvider.notifier).ensureFresh());
    await ref.read(widgetSyncProvider).refresh();
    if (!mounted) return;
    try {
      await ref.read(reminderCoordinatorProvider).refresh();
      if (mounted && reminderError != null) {
        setState(() => reminderError = null);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              reminderError =
                  'Не удалось обновить уведомления. Проверьте настройки.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(localDayProvider, (previous, next) {
      if (previous != next) refreshReminders();
    });
    ref.listen(localeProvider, (previous, next) {
      if (previous != next) refreshReminders();
    });
    ref.listen(hijriAdjustmentProvider, (previous, next) {
      if (previous != next) ref.read(widgetSyncProvider).refresh();
    });
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IslamicStar(size: 12, strokeWidth: 1),
            const SizedBox(width: 10),
            Text(
              'MIHRAB',
              style: TextStyle(
                letterSpacing: MihrabTokens.letterTitle,
                fontWeight: FontWeight.w600,
                color: dark ? MihrabTokens.goldSoft : MihrabTokens.ink,
              ),
            ),
            const SizedBox(width: 10),
            const IslamicStar(size: 12, strokeWidth: 1),
          ],
        ),
        actions: [
          IconButton(
            tooltip: context.tr('Рамадан'),
            icon: Icon(
              Icons.nightlight_round,
              color: dark ? MihrabTokens.gold : MihrabTokens.emerald,
            ),
            onPressed:
                () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const RamadanScreen(),
                  ),
                ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (reminderError != null)
              Material(
                color:
                    dark ? MihrabTokens.emeraldSoft : MihrabTokens.creamMuted,
                child: ListTile(
                  dense: true,
                  title: Text(
                    context.tr(reminderError!),
                    style: const TextStyle(fontSize: 13),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: refreshReminders,
                  ),
                ),
              ),
            Expanded(
              child: switch (index) {
                0 => const PrayersScreen(),
                1 => const QiblaScreen(),
                2 => const CalendarScreen(),
                3 => const QuranScreen(),
                _ => const SettingsScreen(),
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: WebNavigationInsets(
        child: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.access_time),
            selectedIcon: Icon(Icons.access_time_filled),
            label: context.tr('Намаз'),
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: context.tr('Кибла'),
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: context.tr('Календарь'),
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: context.tr('Коран'),
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: context.tr('Настройки'),
          ),
        ],
        ),
      ),
    );
  }
}
