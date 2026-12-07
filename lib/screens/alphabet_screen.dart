import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/alphabet.dart';
import '../theme.dart';
import '../data/course.dart';
import '../models/exercise.dart';
import '../widgets/speaker.dart';
import 'lesson_screen.dart';

/// The Choctaw alphabet chart: every letter with its sound, grouped as in the lessons.
class AlphabetScreen extends StatelessWidget {
  const AlphabetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget cell(Letter l) => Padding(
      padding: const EdgeInsets.all(3),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: scheme.outlineVariant, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => showLetterSheet(context, l),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(l.glyph, style: choctawStyle(30, weight: FontWeight.w600)),
                Text(
                  l.example ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          child: Text(
            'The Alphabet',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Text(
            'Choctaw uses Latin letters, plus ʋ and the nasal underline. '
            'Tap any letter to hear it and see an example word.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ),
        for (final row in letterRows) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
            child: Text(row.name, style: TextStyle(fontWeight: FontWeight.w800, color: scheme.primary, fontSize: 16)),
          ),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 110, mainAxisExtent: 78),
            children: [for (final l in row.all) cell(l)],
          ),
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => LessonScreen(title: 'Letter sounds', exercises: buildSoundDrill(alphabet)),
            ),
          ),
          icon: const Icon(Icons.hearing),
          label: const Text('PRACTICE LETTER SOUNDS'),
        ),
        const SizedBox(height: 16),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(_tips, style: TextStyle(height: 1.5)),
                const ListenChips(_tips),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

const _tips =
    'Pronunciation tips\n\n'
    '• Long vowels: a (father), e (fee), o (go). Short vowels: ʋ (sofa), i (itch), u (put).\n'
    '• ʋ is often typed as v: achʋffa and achvffa are the same word.\n'
    '• A line under a vowel (a̱, i̱, o̱) means it is said through the nose. Before a consonant '
    'the nasal is often written n or m, as in tanchi.\n'
    '• hl is a breathy "l" made by blowing air past the sides of the tongue. It is spelled lh '
    'before a consonant.\n'
    '• Doubled consonants are held longer: hannali (six) and hanali (leg) are different words.\n'
    '• Spellings vary between communities. Listening to fluent speakers is the best guide.';

/// A short drill: hear a letter, pick it; see a letter, pick its sound.
List<Exercise> buildSoundDrill(List<Letter> letters, {Random? random}) {
  final rnd = random ?? Random();
  final pool = letters.toList()..shuffle(rnd);
  return [
    for (final (i, l) in pool.take(8).indexed)
      if (i.isEven) listenToLetter(l, letters, rnd) else letterToSound(l, letters, rnd),
  ];
}

void showLetterSheet(BuildContext context, Letter l) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(l.glyph, style: choctawStyle(110, color: scheme.primary, weight: FontWeight.w600)),
                    const SizedBox(width: 12),
                    SpeakButton(l.glyph, size: 36, filled: true),
                  ],
                ),
                Text(
                  l.key,
                  textAlign: TextAlign.center,
                  style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Text(l.hint, textAlign: TextAlign.center, style: Theme.of(ctx).textTheme.bodyLarge),
                if (l.example != null) ...[
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(l.example!, style: choctawStyle(30, weight: FontWeight.w600)),
                        SpeakButton(l.example!, size: 26),
                        const SizedBox(width: 8),
                        Flexible(child: Text('"${l.meaning}"', style: Theme.of(ctx).textTheme.titleMedium)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}
