import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chahta_learn/data/course.dart';
import 'package:chahta_learn/data/grammar_patterns.dart';
import 'package:chahta_learn/data/alphabet.dart';
import 'package:chahta_learn/data/vocab.dart';
import 'package:chahta_learn/main.dart';
import 'package:chahta_learn/models/exercise.dart';
import 'package:chahta_learn/screens/alphabet_screen.dart';
import 'package:chahta_learn/screens/lesson_screen.dart';
import 'package:chahta_learn/state/progress.dart';
import 'package:chahta_learn/widgets/speaker.dart';
import 'package:chahta_learn/data/audio_manifest.dart';

void main() {
  Sound.enabled = false;

  group('alphabet', () {
    test('has the Choctaw Nation letters, each once', () {
      final glyphs = alphabet.map((l) => l.glyph).toList();
      expect(glyphs.toSet().length, glyphs.length);
      for (final g in ['a', 'ʋ', 'e', 'i', 'o', 'u', 'b', 'ch', 'f', 'h', 'hl', 'k', 'l', 'm', 'n', 'p', 's', 'sh', 't', 'w', 'y']) {
        expect(byGlyph.containsKey(g), isTrue, reason: g);
      }
      expect(byGlyph['a̱']!.isNasal, isTrue);
      expect(byGlyph['ʋ']!.isVowel, isTrue);
      expect(byGlyph['ch']!.isVowel, isFalse);
    });

    test('chart rows cover every letter exactly once', () {
      final all = [for (final r in letterRows) ...r.all];
      expect(all.length, alphabet.length);
      expect(all.toSet().length, alphabet.length);
    });

    test('sound descriptions are unique, so matching pairs is fair', () {
      expect(alphabet.map((l) => l.key).toSet().length, alphabet.length);
    });

    test('every example word contains its letter', () {
      for (final l in alphabet.where((l) => l.example != null)) {
        expect(splitLetters(l.example!), contains(l.glyph), reason: '${l.glyph} in ${l.example}');
      }
    });

    test('words split into letters', () {
      expect(splitLetters('chukfi'), ['ch', 'u', 'k', 'f', 'i']);
      expect(splitLetters('tahlapi'), ['t', 'a', 'hl', 'a', 'p', 'i']);
      expect(splitLetters('ʋllo̱si'), ['ʋ', 'l', 'l', 'o̱', 's', 'i']);
      expect(splitLetters('achvffa'), ['a', 'ch', 'ʋ', 'f', 'f', 'a'], reason: 'v is typed for ʋ');
      expect(splitLetters('shukha nipi'), ['sh', 'u', 'k', 'h', 'a', 'n', 'i', 'p', 'i']);
      expect(spellOut('hla̱fa'), 'hl·a̱·f·a');
    });
  });

  group('audio', () {
    test('every letter, example and word has a clip', () {
      for (final l in alphabet) {
        expect(audioClips.containsKey(l.glyph), isTrue, reason: l.glyph);
        if (l.example != null) expect(audioClips.containsKey(l.example), isTrue, reason: l.example);
      }
      for (final w in allWords) {
        expect(audioClips.containsKey(w.choctaw), isTrue, reason: w.english);
      }
      for (final p in grammarPatterns) {
        for (final f in p.forms) {
          expect(audioClips.containsKey(f.choctaw), isTrue, reason: f.choctaw);
        }
      }
    });

    test('every Choctaw option and headline in lessons has a clip', () {
      for (var seed = 0; seed < 5; seed++) {
        for (final l in allLessons) {
          for (final e in buildLesson(l, random: Random(seed))) {
            if (e is Choice && e.targetOptions) {
              for (final o in e.options) {
                expect(audioClips.containsKey(o), isTrue, reason: '$o in ${l.id}');
              }
            }
            if (e is Choice && e.listen != null) expect(audioClips.containsKey(e.listen), isTrue, reason: e.listen);
            if (e is SpeakTask) expect(audioClips.containsKey(e.text), isTrue, reason: e.text);
          }
        }
      }
    });

    test('listen chips find Choctaw words inside English sentences', () {
      expect(choctawRuns('Say halito to a friend, then chim achukma.'), ['halito', 'chim achukma']);
      expect(choctawRuns('a is a letter and so is i'), isEmpty, reason: 'single letters are skipped');
      expect(choctawRuns('the hushi homma flew'), ['hushi homma']);
    });

    test('every clip folder is bundled in pubspec.yaml', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final c in audioClips.values) {
        final dir = 'assets/${c.$1.substring(0, c.$1.lastIndexOf('/') + 1)}';
        expect(pubspec.contains('- $dir\n'), isTrue, reason: '$dir is not listed under flutter: assets:');
      }
    });

    test('every clip file exists', () {
      for (final c in audioClips.values) {
        expect(File('assets/${c.$1}').existsSync(), isTrue, reason: c.$1);
      }
    });
  });

  group('vocabulary', () {
    test('every word uses only Choctaw letters', () {
      for (final w in allWords) {
        final letters = w.letters;
        expect(letters, isNotEmpty, reason: w.english);
        for (final l in letters) {
          expect(byGlyph.containsKey(l) || l == 'lh', isTrue, reason: '${w.choctaw}: $l');
        }
      }
    });

    test('meanings are unique, so multiple choice is fair', () {
      expect(allWords.map((w) => w.english).toSet().length, allWords.length);
      expect(allWords.map((w) => w.choctaw).toSet().length, allWords.length);
    });
  });

  group('lessons', () {
    test('every lesson builds valid exercises', () {
      for (var seed = 0; seed < 20; seed++) {
        for (final l in allLessons) {
          final ex = buildLesson(l, random: Random(seed));
          expect(ex, isNotEmpty, reason: l.id);
          for (final e in ex) {
            if (e is Choice) {
              expect(e.correct, inInclusiveRange(0, e.options.length - 1), reason: l.id);
              expect(e.options.toSet().length, e.options.length, reason: '${l.id}: duplicate options');
              expect(e.options.length, greaterThanOrEqualTo(2));
            }
            if (e is MatchPairs) expect(e.pairs.length, greaterThanOrEqualTo(2));
            if (e is BuildWord) {
              for (final a in e.answer) {
                expect(e.tiles, contains(a));
              }
            }
          }
        }
      }
    });

    test('review works with no progress and with full progress', () {
      expect(buildReview({}), isNotEmpty);
      expect(buildReview(allLessons.map((l) => l.id).toSet()), isNotEmpty);
    });

    test('speaking practice is all speaking, with a voice to copy for each item', () {
      for (final done in [<String>{}, allLessons.map((l) => l.id).toSet()]) {
        final steps = buildSpeakingPractice(done, random: Random(1));
        expect(steps.length, greaterThanOrEqualTo(6));
        for (final e in steps) {
          expect(e, isA<SpeakTask>());
          expect(audioClips.containsKey((e as SpeakTask).text), isTrue, reason: e.text);
        }
      }
    });

    test('grammar patterns show the words they teach', () {
      for (final p in grammarPatterns) {
        for (final f in p.forms) {
          final words = f.choctaw.split(' ');
          if (f.part.startsWith('li ')) expect(words.last, 'li', reason: f.choctaw);
          if (f.part.startsWith('ish ')) expect(words.first, 'ish', reason: f.choctaw);
          if (f.part.contains(' (my)') && !f.part.endsWith('- (my)')) {
            expect(words.first, f.part.split(' ').first, reason: f.choctaw);
          }
          if (f.part.endsWith('- (my)') || f.part.endsWith('- (your)')) {
            expect(f.choctaw.startsWith(f.part.split('-').first), isTrue, reason: f.choctaw);
          }
        }
      }
      for (var seed = 0; seed < 30; seed++) {
        final steps = buildGrammarPractice(random: Random(seed));
        expect(steps.whereType<InfoCard>().length, 3);
        for (final c in steps.whereType<Choice>()) {
          expect(c.correct, inInclusiveRange(0, c.options.length - 1));
          expect(c.options.toSet().length, c.options.length);
        }
      }
    });

    test('lesson ids are unique', () {
      expect(allLessons.map((l) => l.id).toSet().length, allLessons.length);
    });
  });

  group('progress', () {
    test('streak grows on consecutive days and resets after a gap', () async {
      final p = Progress.memory();
      var day = DateTime(2026, 3, 1, 10);
      p.now = () => day;
      await p.finishLesson('a', earnedXp: 10, perfect: true);
      expect(p.currentStreak, 1);
      await p.finishLesson('b', earnedXp: 10, perfect: false);
      expect(p.currentStreak, 1, reason: 'same day');
      expect(p.todayXp, 20);
      day = DateTime(2026, 3, 2, 9);
      expect(p.currentStreak, 1, reason: 'still alive the next day');
      await p.finishLesson(null, earnedXp: 2, perfect: false);
      expect(p.currentStreak, 2);
      day = DateTime(2026, 3, 5);
      expect(p.currentStreak, 0);
      await p.finishLesson(null, earnedXp: 8, perfect: true);
      expect(p.currentStreak, 1);
      expect(p.bestStreak, 2);
      expect(p.xp, 10 + 10 + 2 + 8);
      expect(p.perfectLessons, 2);
    });

    test('lesson settings remove listening and speaking exercises', () async {
      final p = Progress.memory();
      final lesson = allLessons.firstWhere((l) => l.id == 'v-greet1');
      final all = buildLesson(lesson, random: Random(1));
      expect(all.whereType<SpeakTask>(), isNotEmpty);
      expect(all.whereType<Choice>().where((c) => c.listen != null), isNotEmpty);

      // Defaults: listening on, speaking off.
      var steps = p.applySettings(all);
      expect(steps.whereType<SpeakTask>(), isEmpty);
      expect(steps.whereType<Choice>().where((c) => c.listen != null), isNotEmpty);

      await p.setLessonSettings(listening: false, speaking: true);
      steps = p.applySettings(all);
      expect(steps.whereType<SpeakTask>(), isNotEmpty);
      expect(steps.whereType<Choice>().where((c) => c.listen != null), isEmpty);
      expect(p.toJson()['speaking'], isTrue);
    });

    test('lessons unlock in order', () async {
      final p = Progress.memory();
      expect(p.isUnlocked(allLessons[0]), isTrue);
      expect(p.isUnlocked(allLessons[1]), isFalse);
      await p.finishLesson(allLessons[0].id, earnedXp: 10, perfect: true);
      expect(p.isUnlocked(allLessons[1]), isTrue);
      expect(p.nextLesson, allLessons[1]);
    });
  });

  testWidgets('app opens, a lesson can be played through', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final progress = Progress.memory();
    await tester.pumpWidget(ChahtaApp(progress: progress));
    expect(find.text('Sounds I'), findsOneWidget);

    await tester.tap(find.text('How Choctaw is written'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('START  +10 XP'));
    await tester.pumpAndSettle();

    // Play through the grammar lesson, always picking the right answer.
    final steps = buildLesson(allLessons.first);
    for (final step in steps) {
      if (step is Choice) {
        await tester.tap(find.text(step.options[step.correct]).last);
        await tester.pump();
        await tester.tap(find.text('CHECK'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('CONTINUE'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Perfect lesson!'), findsOneWidget);
    expect(progress.completed, contains(allLessons.first.id));
    expect(progress.xp, 15);
    await tester.tap(find.text('CONTINUE'));
    await tester.pumpAndSettle();
    expect(find.text('Vowels  a ʋ e i o u'), findsOneWidget);
  });

  testWidgets('every lesson renders each step without layout errors', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final progress = Progress.memory();
    await progress.setLessonSettings(speaking: true);
    for (final l in allLessons) {
      await tester.pumpWidget(
        ProgressScope(
          progress: progress,
          child: MaterialApp(home: LessonScreen(title: l.title, exercises: buildLesson(l, random: Random(3)))),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: l.id);
    }
  });

  testWidgets('lesson settings can be toggled from the Learn screen', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final progress = Progress.memory();
    await tester.pumpWidget(ChahtaApp(progress: progress));
    await tester.tap(find.byTooltip('Lesson settings'));
    await tester.pumpAndSettle();
    expect(find.text('Speaking exercises'), findsOneWidget);
    await tester.tap(find.text('Speaking exercises'));
    await tester.pumpAndSettle();
    expect(progress.speakingExercises, isTrue);
    await tester.tap(find.text('Listening exercises'));
    await tester.pumpAndSettle();
    expect(progress.listeningExercises, isFalse);
  });

  testWidgets('alphabet tab shows every letter', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChahtaApp(progress: Progress.memory()));
    await tester.tap(find.text('Alphabet'));
    await tester.pumpAndSettle();
    expect(find.text('The Alphabet'), findsOneWidget);
    expect(find.text('ʋ'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('hl'), 200, scrollable: _alphabetScroll);
    expect(find.text('hl'), findsOneWidget);
  });

  testWidgets('sound plays only when a speaker button is tapped', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Sound.played.clear();
    await tester.pumpWidget(ChahtaApp(progress: Progress.memory()));
    await tester.tap(find.text('Alphabet'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('ch'), 200, scrollable: _alphabetScroll);
    await tester.tap(find.text('ch').first);
    await tester.pumpAndSettle();
    expect(Sound.played, isEmpty, reason: 'opening a letter must not play it');
    expect(find.text('chukfi'), findsWidgets);
    await tester.tap(find.byTooltip('Listen (computer voice, approximate)').first);
    await tester.pump();
    expect(Sound.played, ['ch']);
  });
}

final _alphabetScroll = find.descendant(of: find.byType(AlphabetScreen), matching: find.byType(Scrollable)).first;
