import 'package:material_ui/material_ui.dart';
import '../../l10n/mihrab_strings.dart';
import 'package:flutter/services.dart';
import '../../domain/dua.dart';
import '../../domain/bookmark.dart';
import '../bookmarks/bookmark_button.dart';
import '../bookmarks/bookmarks_screen.dart';
import '../tasbih/tasbih_screen.dart';
import '../../app/theme.dart';
import '../../shared/islamic_ornaments.dart';
import 'adhkar_session_screen.dart';
import 'prayer_guide_screen.dart';

/// Вкладки раздела практики.
enum PracticeTab { adhkar, duas, guide }

class DuaScreen extends StatelessWidget {
  const DuaScreen({super.key, this.initialTab = PracticeTab.adhkar});
  final PracticeTab initialTab;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? MihrabTokens.gold : MihrabTokens.emerald;

    return DefaultTabController(
      length: PracticeTab.values.length,
      initialIndex: initialTab.index,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('Дуа и азкары')),
          actions: [
            IconButton(
              tooltip: context.tr('Избранное'),
              icon: Icon(Icons.bookmarks_outlined, color: accent),
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BookmarksScreen(),
                    ),
                  ),
            ),
            IconButton(
              tooltip: context.tr('Тасбих'),
              icon: Icon(Icons.touch_app, color: accent),
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TasbihScreen(),
                    ),
                  ),
            ),
          ],
          bottom: TabBar(
            labelColor: accent,
            indicatorColor: accent,
            tabs: [
              Tab(text: context.tr('Азкары')),
              Tab(text: context.tr('Дуа')),
              Tab(text: context.tr('Намаз')),
            ],
          ),
        ),
        body: const SafeArea(
          child: TabBarView(
            children: [_AdhkarTab(), _DuaTab(), PrayerGuideList()],
          ),
        ),
      ),
    );
  }
}

String repetitionsLabel(int n) {
  final mod10 = n % 10, mod100 = n % 100;
  final word =
      mod10 == 1 && mod100 != 11
          ? 'раз'
          : (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20))
          ? 'раза'
          : 'раз';
  return '$n $word';
}

class _AdhkarTab extends StatelessWidget {
  const _AdhkarTab();

  static const _icons = {
    DuaCategory.morning: Icons.wb_twilight,
    DuaCategory.evening: Icons.nights_stay_outlined,
    DuaCategory.afterPrayer: Icons.mosque_outlined,
    DuaCategory.sleep: Icons.bedtime_outlined,
    DuaCategory.waking: Icons.wb_sunny_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? MihrabTokens.gold : MihrabTokens.emerald;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Text(
          'Азкары читаются по порядку. Нажимайте на текст, чтобы отсчитывать повторения — '
          'после последнего откроется следующий зикр.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: dark ? MihrabTokens.goldSoft : MihrabTokens.muted,
          ),
        ),
        const SizedBox(height: 12),
        for (final c in DuaCategory.adhkarSets)
          Builder(
            builder: (context) {
              final items = duasIn(c);
              return IslamicCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                      leading: Icon(_icons[c], color: accent),
                      title: Text(
                        c.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${items.length} ${_zikrWord(items.length)} · '
                        '${repetitionsLabel(items.fold<int>(0, (n, d) => n + d.repetitions))}',
                      ),
                      onTap: () => _start(context, c),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed:
                                () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => _CategoryListScreen(c),
                                  ),
                                ),
                            child: const Text('Список'),
                          ),
                          const SizedBox(width: 4),
                          FilledButton.tonalIcon(
                            onPressed: () => _start(context, c),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Читать'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  static String _zikrWord(int n) {
    final mod10 = n % 10, mod100 = n % 100;
    if (mod10 == 1 && mod100 != 11) return 'зикр';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) {
      return 'зикра';
    }
    return 'зикров';
  }

  static void _start(BuildContext context, DuaCategory c) => Navigator.of(
    context,
  ).push(
    MaterialPageRoute<void>(builder: (_) => AdhkarSessionScreen(category: c)),
  );
}

class _CategoryListScreen extends StatelessWidget {
  const _CategoryListScreen(this.category);
  final DuaCategory category;

  @override
  Widget build(BuildContext context) {
    final items = duasIn(category);
    return Scaffold(
      appBar: AppBar(title: Text(category.label)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            for (final d in items) DuaTile(dua: d, showCategory: false),
          ],
        ),
      ),
    );
  }
}

class _DuaTab extends StatefulWidget {
  const _DuaTab();
  @override
  State<_DuaTab> createState() => _DuaTabState();
}

class _DuaTabState extends State<_DuaTab> {
  DuaCategory? category;
  String query = '';

  bool _matches(Dua d) => [
    d.title,
    d.meaning,
    d.transliteration,
    d.arabic,
    d.category.label,
  ].any((s) => s.toLowerCase().contains(query));

  @override
  Widget build(BuildContext context) {
    // Поиск идёт по всему каталогу, включая азкары; без поиска — только ситуационные дуа.
    final searching = query.isNotEmpty;
    final pool =
        category != null
            ? duasIn(category!)
            : searching
            ? duas
            : duas.where((d) => !d.category.adhkar).toList();
    final filtered = pool.where(_matches).toList();
    final grouped = !searching && category == null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Поиск дуа и азкаров',
            ),
            onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.all(4),
                child: ChoiceChip(
                  label: const Text('Все'),
                  selected: category == null,
                  onSelected: (_) => setState(() => category = null),
                ),
              ),
              for (final c in DuaCategory.situational)
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: ChoiceChip(
                    label: Text(c.label),
                    selected: category == c,
                    onSelected: (_) => setState(() => category = c),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              if (filtered.isEmpty)
                const IslamicCard(child: Text('Ничего не найдено')),
              if (grouped)
                for (final c in DuaCategory.situational) ...[
                  IslamicSectionTitle(c.label),
                  for (final d in filtered.where((d) => d.category == c))
                    DuaTile(dua: d, showCategory: false),
                ]
              else
                for (final d in filtered) DuaTile(dua: d),
            ],
          ),
        ),
      ],
    );
  }
}

class DuaTile extends StatelessWidget {
  const DuaTile({super.key, required this.dua, this.showCategory = true});
  final Dua dua;
  final bool showCategory;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? MihrabTokens.gold : MihrabTokens.emerald;
    final reps = dua.repetitions > 1 ? repetitionsLabel(dua.repetitions) : '';
    final subtitle = [
      if (showCategory) dua.category.label,
      reps,
    ].where((s) => s.isNotEmpty).join(' · ');
    return IslamicCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        title: Text(
          dua.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: subtitle.isEmpty ? null : Text(subtitle),
        trailing: Icon(Icons.chevron_right, color: accent),
        onTap:
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DuaDetailScreen(dua: dua),
              ),
            ),
      ),
    );
  }
}

/// Арабский текст, транслитерация и смысловой перевод.
class DuaText extends StatelessWidget {
  const DuaText({
    super.key,
    required this.arabic,
    required this.transliteration,
    required this.meaning,
    this.arabicSize = 30,
  });
  final String arabic, transliteration, meaning;
  final double arabicSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectableText(
          arabic,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.right,
          style: TextStyle(
            fontSize: arabicSize,
            height: 2,
            color: dark ? MihrabTokens.goldSoft : MihrabTokens.ink,
          ),
        ),
        const IslamicDivider(padding: 20),
        if (transliteration.isNotEmpty)
          Text(
            transliteration,
            style: theme.textTheme.titleMedium?.copyWith(height: 1.4),
          ),
        if (meaning.isNotEmpty) ...[
          const SizedBox(height: 12),
          const IslamicSectionTitle('Смысловой перевод'),
          SelectableText(
            meaning,
            style: const TextStyle(fontSize: 18, height: 1.6),
          ),
        ],
      ],
    );
  }
}

class DuaSourceFooter extends StatelessWidget {
  const DuaSourceFooter({super.key, required this.dua});
  final Dua dua;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Источник: ${dua.source}'),
        SelectableText(dua.url),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: dua.url));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Ссылка скопирована')),
                );
              }
            },
            icon: const Icon(Icons.copy),
            label: const Text('Копировать ссылку'),
          ),
        ),
        Text(
          'Транслитерация приблизительная. Для правильного произношения сверяйтесь с арабским текстом.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: dark ? MihrabTokens.goldSoft : MihrabTokens.muted,
          ),
        ),
      ],
    );
  }
}

class DuaDetailScreen extends StatefulWidget {
  const DuaDetailScreen({super.key, required this.dua});
  final Dua dua;
  @override
  State<DuaDetailScreen> createState() => _DuaDetailScreenState();
}

class _DuaDetailScreenState extends State<DuaDetailScreen> {
  int count = 0;

  @override
  Widget build(BuildContext context) {
    final d = widget.dua;
    final done = count >= d.repetitions;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? MihrabTokens.gold : MihrabTokens.emerald;

    return Scaffold(
      appBar: AppBar(
        title: Text(d.title),
        actions: [
          BookmarkButton(
            bookmark: Bookmark(
              kind: BookmarkKind.dua,
              reference: d.id,
              title: d.title,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Text(
              d.category.label.toUpperCase(),
              style: theme.textTheme.labelMedium?.copyWith(
                letterSpacing: 1.6,
                color: dark ? MihrabTokens.goldSoft : MihrabTokens.muted,
              ),
            ),
            const SizedBox(height: 20),
            DuaText(
              arabic: d.arabic,
              transliteration: d.transliteration,
              meaning: d.meaning,
            ),
            const SizedBox(height: 24),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: count / d.repetitions,
                minHeight: 4,
                backgroundColor:
                    dark ? MihrabTokens.emeraldSoft : MihrabTokens.creamMuted,
                color: accent,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '$count / ${d.repetitions}',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: done ? null : () => setState(() => count++),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor:
                    dark ? MihrabTokens.background : MihrabTokens.cream,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(MihrabTokens.radius),
                ),
              ),
              child: Text(done ? 'Завершено' : 'Отметить повторение'),
            ),
            TextButton(
              onPressed: count == 0 ? null : () => setState(() => count = 0),
              child: const Text('Сбросить счётчик'),
            ),
            const IslamicDivider(),
            DuaSourceFooter(dua: d),
          ],
        ),
      ),
    );
  }
}
