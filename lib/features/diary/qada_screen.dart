import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../../application/qada.dart';
import '../../application/schedule.dart';
import '../../domain/qada.dart';
import '../../l10n/mihrab_strings.dart';
import '../../shared/format.dart';
import '../../shared/islamic_ornaments.dart';

/// Tracks missed obligatory prayers to be made up (қаза).
class QadaScreen extends ConsumerWidget {
  const QadaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final qada = ref.watch(qadaProvider);
    final started = qada.valueOrNull?.ledger != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Восполнение намазов')),
        actions: [
          if (started)
            PopupMenuButton<String>(
              onSelected: (_) => _confirmReset(context, ref),
              itemBuilder:
                  (_) => [
                    PopupMenuItem(
                      value: 'reset',
                      child: Text(context.tr('Сбросить учёт')),
                    ),
                  ],
            ),
        ],
      ),
      body: SafeArea(
        child: qada.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error:
              (_, _) => Center(
                child: Text(context.tr('Не удалось загрузить данные')),
              ),
          data:
              (state) =>
                  state.ledger == null
                      ? const _SetupView()
                      : _LedgerView(state: state),
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (dialog) => AlertDialog(
            title: Text(context.tr('Сбросить учёт?')),
            content: Text(
              context.tr(
                'Счётчики и прогресс будут удалены. Записи дневника не изменятся.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(context.tr('Отмена')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(context.tr('Сбросить')),
              ),
            ],
          ),
    );
    if (ok == true) await ref.read(qadaProvider.notifier).reset();
  }
}

void _showError(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(context.tr('Не удалось сохранить запись'))),
  );
}

class _SetupView extends ConsumerStatefulWidget {
  const _SetupView();
  @override
  ConsumerState<_SetupView> createState() => _SetupViewState();
}

class _SetupViewState extends ConsumerState<_SetupView> {
  int years = 0, months = 0, days = 0, exempt = 0;
  bool witr = true;
  bool busy = false;

  Map<QadaPrayer, int> get estimate => QadaLedger.estimate(
    years: years,
    months: months,
    days: days,
    exemptDaysPerMonth: exempt,
    witr: witr,
  );

  Future<void> start(Map<QadaPrayer, int> initial) async {
    setState(() => busy = true);
    try {
      await ref.read(qadaProvider.notifier).start(initial, witr: witr);
    } catch (_) {
      if (mounted) _showError(context);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget number(String label, int max, int value, ValueChanged<int> onChanged) {
    return Expanded(
      child: TextFormField(
        initialValue: value == 0 ? '' : '$value',
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: context.tr(label),
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged:
            (text) => setState(
              () => onChanged((int.tryParse(text) ?? 0).clamp(0, max).toInt()),
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final perPrayer = estimate[QadaPrayer.fajr] ?? 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        MihrabTokens.space,
        MihrabTokens.spaceSm,
        MihrabTokens.space,
        MihrabTokens.spaceLg,
      ),
      children: [
        Text(
          context.tr(
            'Укажите период, когда намаз не совершался, — приложение посчитает долг по каждому намазу. Счётчики можно поправить позже.',
          ),
        ),
        IslamicSectionTitle(context.tr('Период без намаза')),
        IslamicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  number('Лет', 80, years, (v) => years = v),
                  const SizedBox(width: MihrabTokens.spaceSm),
                  number('Месяцев', 11, months, (v) => months = v),
                  const SizedBox(width: MihrabTokens.spaceSm),
                  number('Дней', 30, days, (v) => days = v),
                ],
              ),
              const SizedBox(height: MihrabTokens.space),
              TextFormField(
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: context.tr(
                    'Дней без обязательного намаза в месяц',
                  ),
                  helperText: context.tr(
                    'Например, дни хайда. Эти дни не восполняются.',
                  ),
                  helperMaxLines: 2,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged:
                    (text) => setState(
                      () =>
                          exempt =
                              (int.tryParse(text) ?? 0).clamp(0, 15).toInt(),
                    ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr('Учитывать витр')),
                subtitle: Text(context.tr('Уаджиб в ханафитском мазхабе')),
                value: witr,
                onChanged: (v) => setState(() => witr = v),
              ),
              const Divider(),
              Text(
                '${context.tr('По каждому намазу')}: $perPrayer',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: MihrabTokens.spaceSm),
        FilledButton(
          onPressed: busy || perPrayer == 0 ? null : () => start(estimate),
          child: Text(context.tr('Начать учёт')),
        ),
        TextButton(
          onPressed: busy ? null : () => start(const {}),
          child: Text(context.tr('Начать с нуля и вводить вручную')),
        ),
      ],
    );
  }
}

class _LedgerView extends ConsumerWidget {
  const _LedgerView({required this.state});
  final QadaState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = state.ledger!;
    final missed = state.diaryMissed;
    final controller = ref.read(qadaProvider.notifier);
    final diary = ref.watch(diarySupportedProvider);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? MihrabTokens.gold : MihrabTokens.emerald;
    final remaining = ledger.totalRemaining(missed);
    final daysLeft = ledger.daysToFinish(missed);
    final key = ref.watch(localDayProvider);
    final finish = DateTime(key.year, key.month, key.day + daysLeft);

    Future<void> guard(Future<void> Function() action) async {
      try {
        await action();
      } catch (_) {
        if (context.mounted) _showError(context);
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        MihrabTokens.space,
        MihrabTokens.spaceSm,
        MihrabTokens.space,
        MihrabTokens.spaceLg,
      ),
      children: [
        IslamicCard(
          highlighted: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Осталось восполнить'),
                style: theme.textTheme.labelLarge,
              ),
              Text(
                '$remaining',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: MihrabTokens.spaceSm),
              LinearProgressIndicator(
                value: ledger.progress(missed),
                color: accent,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
              const SizedBox(height: MihrabTokens.spaceSm),
              Text('${context.tr('Восполнено')}: ${ledger.totalRepaid}'),
              Text(
                remaining == 0
                    ? context.tr('Все пропущенные намазы восполнены')
                    : '${context.tr('Прогноз')}: ${formatDate(finish)} '
                        '(${context.tr('дней')}: $daysLeft)',
              ),
            ],
          ),
        ),
        IslamicCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            title: Text(context.tr('Темп')),
            subtitle: Text(
              '${ledger.pace} ${context.tr('каждого намаза в день')}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.tr('Медленнее'),
                  icon: const Icon(Icons.remove),
                  onPressed:
                      ledger.pace <= 1
                          ? null
                          : () =>
                              guard(() => controller.setPace(ledger.pace - 1)),
                ),
                IconButton(
                  tooltip: context.tr('Быстрее'),
                  icon: const Icon(Icons.add),
                  onPressed:
                      ledger.pace >= QadaLedger.maxPace
                          ? null
                          : () =>
                              guard(() => controller.setPace(ledger.pace + 1)),
                ),
              ],
            ),
          ),
        ),
        IslamicSectionTitle(context.tr('Намазы')),
        IslamicCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, p) in ledger.prayers.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                _PrayerRow(
                  prayer: p,
                  remaining: ledger.remaining(p, missed),
                  fromDiary: p.kind == null ? 0 : missed[p.kind] ?? 0,
                  onRepay:
                      () => guard(() async {
                        final ok = await controller.repay(p);
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(context.tr('Нечего восполнять')),
                            ),
                          );
                        }
                      }),
                  onAdd: () => guard(() => controller.add(p)),
                  onEdit:
                      () => _edit(
                        context,
                        p,
                        ledger.remaining(p, missed),
                        (v) => guard(() => controller.setRemaining(p, v)),
                      ),
                ),
              ],
            ],
          ),
        ),
        IslamicCard(
          padding: EdgeInsets.zero,
          child: SwitchListTile(
            title: Text(context.tr('Учитывать витр')),
            subtitle: Text(context.tr('Уаджиб в ханафитском мазхабе')),
            value: ledger.witr,
            onChanged: (v) => guard(() => controller.setWitr(v)),
          ),
        ),
        const SizedBox(height: MihrabTokens.spaceSm),
        Text(
          diary
              ? '${context.tr('Пропуски, отмеченные в дневнике начиная с')} '
                  '${formatDate(ledger.startedAt)}, '
                  '${context.tr('добавляются автоматически. Отметка «Восполнен» в дневнике уменьшает долг.')}'
              : context.tr(
                'Дневник недоступен на этой платформе: долг ведётся только здесь.',
              ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Future<void> _edit(
    BuildContext context,
    QadaPrayer prayer,
    int current,
    ValueChanged<int> onSave,
  ) async {
    final text = TextEditingController(text: '$current');
    final value = await showDialog<int>(
      context: context,
      builder:
          (dialog) => AlertDialog(
            title: Text(context.tr(prayer.label)),
            content: TextField(
              controller: text,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: context.tr('Осталось восполнить'),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(context.tr('Отмена')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, int.tryParse(text.text)),
                child: Text(context.tr('Сохранить')),
              ),
            ],
          ),
    );
    text.dispose();
    if (value != null) onSave(value.clamp(0, QadaLedger.maxCount).toInt());
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({
    required this.prayer,
    required this.remaining,
    required this.fromDiary,
    required this.onRepay,
    required this.onAdd,
    required this.onEdit,
  });
  final QadaPrayer prayer;
  final int remaining, fromDiary;
  final VoidCallback onRepay, onAdd, onEdit;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(context.tr(prayer.label)),
      subtitle: Text(
        [
          '${context.tr('Осталось')}: $remaining',
          if (fromDiary > 0) '${context.tr('из дневника')}: $fromDiary',
        ].join(' · '),
      ),
      onTap: onEdit,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: context.tr('Добавить пропуск'),
            icon: const Icon(Icons.add),
            onPressed: onAdd,
          ),
          FilledButton.tonal(
            onPressed: remaining == 0 ? null : onRepay,
            child: Text(context.tr('Восполнил')),
          ),
        ],
      ),
    );
  }
}
