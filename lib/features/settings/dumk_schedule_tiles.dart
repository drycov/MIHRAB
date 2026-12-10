import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/schedule.dart';
import '../../application/schedule_sync.dart';
import '../../application/settings.dart';
import '../../domain/schedule_repository.dart';
import '../../l10n/mihrab_strings.dart';

/// Settings rows for the official DUMK timetable: on/off, status, refresh,
/// and which source today's schedule actually comes from.
class DumkScheduleTiles extends ConsumerWidget {
  const DumkScheduleTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final sync = ref.watch(dumkSyncProvider);
    final repository = ref.watch(localScheduleRepositoryProvider);
    final today = ref.watch(localDayProvider);
    final source = ref.watch(dailyScheduleProvider(today)).source;
    final city = settings.city;
    final available = settings.hanafi && city.hasDumk;
    final enabled = repository.enabled;

    String status() {
      if (!city.hasDumk) {
        return context.tr('Для этого города нет официального расписания');
      }
      if (!settings.hanafi) {
        return context.tr('Доступно для ханафитского мазхаба');
      }
      if (!enabled) return context.tr('Используется расчёт MWL');
      if (sync.busy) return context.tr('Загрузка расписания…');
      final synced = repository.syncedAt(city, today.year);
      if (repository.hasYear(city, today.year)) {
        final loaded = '${context.tr('Загружено на')} ${today.year}';
        if (synced == null) return loaded;
        final date =
            '${synced.day.toString().padLeft(2, '0')}.'
            '${synced.month.toString().padLeft(2, '0')}.${synced.year}';
        return '$loaded · ${context.tr('обновлено')} $date';
      }
      if (sync.error != null) {
        return '${context.tr(sync.error!)}. '
            '${context.tr('Используется расчёт MWL')}';
      }
      return context.tr('Не загружено — используется расчёт MWL');
    }

    final controller = ref.read(dumkSyncProvider.notifier);
    return Column(
      children: [
        SwitchListTile(
          title: Text(context.tr('Официальное расписание ДУМК')),
          subtitle: Text(status()),
          value: available && enabled,
          onChanged:
              available
                  ? (value) async {
                    try {
                      await controller.setEnabled(value);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              context.tr('Не удалось сохранить настройку'),
                            ),
                          ),
                        );
                      }
                    }
                  }
                  : null,
        ),
        if (available && enabled) ...[
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading:
                sync.busy
                    ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.sync),
            title: Text(context.tr('Обновить расписание ДУМК')),
            enabled: !sync.busy,
            onTap: () async {
              final ok = await controller.syncNow();
              if (!context.mounted) return;
              final error = ref.read(dumkSyncProvider).error;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? context.tr('Расписание ДУМК обновлено')
                        : context.tr(error ?? DumkSyncController.networkError),
                  ),
                ),
              );
            },
          ),
        ],
        const Divider(height: 1, indent: 16, endIndent: 16),
        ListTile(
          title: Text(context.tr('Источник расписания')),
          subtitle: Text(
            source == ScheduleSource.dumkCache
                ? context.tr('ДУМК (официальное расписание)')
                : 'Muslim World League (MWL)',
          ),
        ),
      ],
    );
  }
}
