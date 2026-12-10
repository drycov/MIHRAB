import 'package:flutter_test/flutter_test.dart';
import 'package:mihrab/domain/bookmark.dart';
import 'package:mihrab/domain/dua.dart';
import 'package:mihrab/domain/prayer_guide.dart';

void main() {
  test('catalog contains distinct identifiers and sources', () {
    expect(duas.map((d) => d.id).toSet().length, duas.length);
    for (final d in duas) {
      expect(d.title, isNotEmpty);
      expect(d.arabic, isNotEmpty);
      expect(d.transliteration, isNotEmpty, reason: d.id);
      expect(d.meaning, isNotEmpty, reason: d.id);
      expect(d.source, isNotEmpty, reason: d.id);
      expect(d.repetitions, greaterThan(0));
      expect(Uri.parse(d.url).scheme, 'https');
    }
  });

  test('identifiers stay valid bookmark references', () {
    for (final d in duas) {
      final b = Bookmark(
        kind: BookmarkKind.dua,
        reference: d.id,
        title: d.title,
      );
      expect(
        () => Bookmark.fromJson(b.toJson()),
        returnsNormally,
        reason: d.id,
      );
    }
  });

  test('earlier identifiers are kept so saved bookmarks still open', () {
    for (final id in [
      'morning-praise',
      'evening-praise',
      'prayer-tasbih',
      'prayer-tahmid',
      'prayer-takbir',
      'prayer-tahlil',
      'sleep',
      'waking',
    ]) {
      expect(duaById(id), isNotNull, reason: id);
    }
  });

  test('every category has content', () {
    for (final c in DuaCategory.values) {
      expect(duasIn(c), isNotEmpty, reason: c.name);
    }
    expect(duas.length, greaterThanOrEqualTo(50));
  });

  test('post prayer tasbih sequence totals one hundred', () {
    const ids = [
      'prayer-tasbih',
      'prayer-tahmid',
      'prayer-takbir',
      'prayer-tahlil',
    ];
    expect(
      ids.map((id) => duaById(id)!.repetitions).fold<int>(0, (a, b) => a + b),
      100,
    );
  });

  test('bedtime tasbih follows 33-33-34', () {
    expect(
      [
        'sleep-tasbih',
        'sleep-tahmid',
        'sleep-takbir',
      ].map((id) => duaById(id)!.repetitions),
      [33, 33, 34],
    );
  });

  test('prayer lessons are complete', () {
    expect(prayerLessons.map((l) => l.id).toSet().length, prayerLessons.length);
    for (final l in prayerLessons) {
      expect(l.steps, isNotEmpty, reason: l.id);
      for (final s in l.steps) {
        expect(s.title, isNotEmpty);
        expect(s.text, isNotEmpty);
        if (s.hasRecitation) {
          expect(s.transliteration, isNotEmpty, reason: s.title);
          expect(s.meaning, isNotEmpty, reason: s.title);
        }
      }
    }
  });
}
