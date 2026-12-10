import 'package:material_ui/material_ui.dart';
import '../../domain/prayer_guide.dart';
import '../../app/theme.dart';
import '../../shared/islamic_ornaments.dart';
import 'dua_screen.dart';

/// Список уроков по намазу (вкладка «Намаз» раздела практики).
class PrayerGuideList extends StatelessWidget {
  const PrayerGuideList({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? MihrabTokens.gold : MihrabTokens.emerald;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Text(
          prayerGuideNotice,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: dark ? MihrabTokens.goldSoft : MihrabTokens.muted,
          ),
        ),
        const SizedBox(height: 12),
        for (final (i, lesson) in prayerLessons.indexed)
          IslamicCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: accent.withValues(alpha: 0.14),
                foregroundColor: accent,
                child: Text('${i + 1}'),
              ),
              title: Text(
                lesson.title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(lesson.summary),
              trailing: Icon(Icons.chevron_right, color: accent),
              onTap:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PrayerLessonScreen(lesson: lesson),
                    ),
                  ),
            ),
          ),
      ],
    );
  }
}

class PrayerLessonScreen extends StatelessWidget {
  const PrayerLessonScreen({super.key, required this.lesson});
  final PrayerLesson lesson;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? MihrabTokens.gold : MihrabTokens.emerald;
    final index = prayerLessons.indexWhere((l) => l.id == lesson.id);
    final next =
        index >= 0 && index + 1 < prayerLessons.length
            ? prayerLessons[index + 1]
            : null;

    return Scaffold(
      appBar: AppBar(title: Text(lesson.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                lesson.summary,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: dark ? MihrabTokens.goldSoft : MihrabTokens.muted,
                ),
              ),
            ),
            for (final (i, step) in lesson.steps.indexed)
              IslamicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: accent.withValues(alpha: 0.14),
                          foregroundColor: accent,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            step.title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (step.repetitions > 1)
                          Text(
                            repetitionsLabel(step.repetitions),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: accent,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      step.text,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                    if (step.hasRecitation) ...[
                      const SizedBox(height: 12),
                      DuaText(
                        arabic: step.arabic,
                        transliteration: step.transliteration,
                        meaning: step.meaning,
                        arabicSize: step.arabic.length > 300 ? 22 : 26,
                      ),
                    ],
                  ],
                ),
              ),
            if (next != null) ...[
              const IslamicDivider(),
              FilledButton.tonalIcon(
                onPressed:
                    () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => PrayerLessonScreen(lesson: next),
                      ),
                    ),
                icon: const Icon(Icons.arrow_forward),
                label: Text('Далее: ${next.title}'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
