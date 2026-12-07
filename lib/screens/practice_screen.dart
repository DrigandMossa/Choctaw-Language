import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../audio/native_audio.dart';
import '../data/alphabet.dart';
import '../data/course.dart';
import '../data/grammar_patterns.dart';
import '../data/vocab.dart';
import '../models/exercise.dart';
import '../state/progress.dart';
import '../theme.dart';
import 'alphabet_screen.dart';
import 'dictionary_screen.dart';
import 'lesson_screen.dart';

class PracticeScreen extends StatelessWidget {
  const PracticeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = ProgressScope.of(context);
    final learned = <Letter>[
      for (final l in allLessons)
        if (progress.completed.contains(l.id)) ...l.letters,
    ];
    final words = <Word>[
      for (final l in allLessons)
        if (progress.completed.contains(l.id)) ...l.words,
    ];
    Widget card(String title, String body, IconData icon, Color color, VoidCallback onTap) => Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: color,
                child: Icon(icon, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(body),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
          child: Text(
            'Practice',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        card(
          'Quick review',
          'A mixed quiz of the letters and words you have learned. +8 XP',
          Icons.replay,
          AppColors.river,
          () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    LessonScreen(title: 'Review', exercises: progress.applySettings(buildReview(progress.completed))),
              ),
            );
          },
        ),
        card(
          'Speaking practice',
          'Hear the computer voice, then say letters and words yourself. The app checks your pronunciation. +8 XP',
          Icons.mic,
          AppColors.good,
          () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    LessonScreen(title: 'Speaking practice', exercises: buildSpeakingPractice(progress.completed)),
              ),
            );
          },
        ),
        card(
          'Grammar patterns',
          'See how small words change meaning: who is doing it, whose it is, word order and questions. Then use them on new words. +8 XP',
          Icons.account_tree_outlined,
          const Color(0xFF5B4B8A),
          () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LessonScreen(title: 'Grammar patterns', exercises: buildGrammarPractice()),
              ),
            );
          },
        ),
        card(
          'Letter sounds',
          'Hear a letter and pick it, or see a letter and pick its sound. +8 XP',
          Icons.hearing,
          AppColors.clay,
          () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LessonScreen(
                  title: 'Letter sounds',
                  exercises: progress.applySettings(buildSoundDrill(learned.length >= 4 ? learned : alphabet)),
                ),
              ),
            );
          },
        ),
        card(
          'Spelling',
          'See the meaning, then spell the Choctaw word letter by letter. +8 XP',
          Icons.spellcheck,
          const Color(0xFF8C3B5E),
          () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LessonScreen(title: 'Spelling', exercises: buildSpelling(words.length >= 4 ? words : allWords)),
              ),
            );
          },
        ),
        if (learned.isEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              'Finish lessons in Learn to focus practice on the letters and words you know. Until then, practice covers the whole course.',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
        card(
          'Dictionary',
          NativeAudio.instance.count == 0
              ? 'Look up the course words, and hear Choctaw speakers in the Choctaw Nation dictionary (online).'
              : 'Look up and hear ${NativeAudio.instance.count} words, spoken by Choctaw speakers.',
          Icons.menu_book,
          const Color(0xFF8C3B5E),
          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DictionaryScreen())),
        ),
      ],
    );
  }
}

/// Spell six words from [words] with letter tiles.
List<Exercise> buildSpelling(List<Word> words, {Random? random}) {
  final rnd = random ?? Random();
  final single = words.where((w) => !w.isPhrase && w.letters.length > 1).toList()..shuffle(rnd);
  return [for (final w in single.take(6)) buildWord(w, rnd)];
}
