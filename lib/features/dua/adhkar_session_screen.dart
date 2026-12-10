import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../domain/dua.dart';
import '../../app/theme.dart';
import '../../shared/islamic_ornaments.dart';
import 'dua_screen.dart';

/// Чтение набора азкаров по порядку: касание текста отсчитывает повторение,
/// после последнего повторения открывается следующий зикр.
class AdhkarSessionScreen extends StatefulWidget {
  const AdhkarSessionScreen({super.key, required this.category});
  final DuaCategory category;
  @override
  State<AdhkarSessionScreen> createState() => _AdhkarSessionScreenState();
}

class _AdhkarSessionScreenState extends State<AdhkarSessionScreen> {
  late final List<Dua> items = duasIn(widget.category);
  late final List<int> counts = List.filled(items.length, 0);
  final controller = PageController();
  int page = 0;

  bool get finished => page >= items.length;
  int get completed =>
      [for (var i = 0; i < items.length; i++) counts[i] >= items[i].repetitions]
          .where((c) => c)
          .length;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _goTo(int index) => controller.animateToPage(
    index,
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
  );

  Future<void> _tap(int i) async {
    final d = items[i];
    if (counts[i] >= d.repetitions) {
      _goTo(i + 1);
      return;
    }
    setState(() => counts[i]++);
    if (counts[i] >= d.repetitions) {
      await HapticFeedback.mediumImpact();
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (mounted && page == i) _goTo(i + 1);
    } else {
      await HapticFeedback.selectionClick();
    }
  }

  void _restart() {
    setState(() => counts.fillRange(0, counts.length, 0));
    controller.jumpToPage(0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? MihrabTokens.gold : MihrabTokens.emerald;

    return Scaffold(
      appBar: AppBar(
        title: Text('Азкары: ${widget.category.label.toLowerCase()}'),
        actions: [
          IconButton(
            tooltip: 'Начать заново',
            icon: const Icon(Icons.restart_alt),
            onPressed: _restart,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: completed / items.length,
                      minHeight: 4,
                      backgroundColor:
                          dark
                              ? MihrabTokens.emeraldSoft
                              : MihrabTokens.creamMuted,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  finished
                      ? '${items.length} / ${items.length}'
                      : '${page + 1} / ${items.length}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: PageView.builder(
          controller: controller,
          itemCount: items.length + 1,
          onPageChanged: (i) => setState(() => page = i),
          itemBuilder:
              (context, i) =>
                  i == items.length
                      ? _Finished(
                        category: widget.category,
                        completed: completed,
                        total: items.length,
                        onRestart: _restart,
                      )
                      : _ZikrPage(
                        dua: items[i],
                        count: counts[i],
                        onTap: () => _tap(i),
                        onReset: () => setState(() => counts[i] = 0),
                      ),
        ),
      ),
    );
  }
}

class _ZikrPage extends StatelessWidget {
  const _ZikrPage({
    required this.dua,
    required this.count,
    required this.onTap,
    required this.onReset,
  });
  final Dua dua;
  final int count;
  final VoidCallback onTap, onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? MihrabTokens.gold : MihrabTokens.emerald;
    final done = count >= dua.repetitions;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            children: [
              Text(
                dua.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              InkWell(
                borderRadius: BorderRadius.circular(MihrabTokens.radius),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: DuaText(
                    arabic: dua.arabic,
                    transliteration: dua.transliteration,
                    meaning: dua.meaning,
                    arabicSize: dua.arabic.length > 300 ? 24 : 30,
                  ),
                ),
              ),
              const IslamicDivider(),
              DuaSourceFooter(dua: dua),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Сбросить счётчик',
                onPressed: count == 0 ? null : onReset,
                icon: const Icon(Icons.replay),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor:
                        dark ? MihrabTokens.background : MihrabTokens.cream,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(MihrabTokens.radius),
                    ),
                  ),
                  child: Text(
                    done ? 'Далее' : '$count / ${dua.repetitions}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Finished extends StatelessWidget {
  const _Finished({
    required this.category,
    required this.completed,
    required this.total,
    required this.onRestart,
  });
  final DuaCategory category;
  final int completed, total;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final all = completed == total;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IslamicStar(size: 56),
            const SizedBox(height: 20),
            Text(
              all ? 'Набор завершён' : 'Прочитано $completed из $total',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              all
                  ? 'Да примет Аллах ваш зикр.'
                  : 'Пролистайте назад, чтобы дочитать пропущенное.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: dark ? MihrabTokens.goldSoft : MihrabTokens.muted,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: onRestart,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Начать заново'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      ),
    );
  }
}
