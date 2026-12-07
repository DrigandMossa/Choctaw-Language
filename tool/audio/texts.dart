// Prints every piece of Choctaw text the app can say aloud, as a JSON list.
// Used by generate_audio.py:  dart run tool/audio/texts.dart
//
// Keep in step with what the screens show with a speaker button: letters, example
// words, vocabulary (and each word of a phrase), grammar forms, and the Choctaw lines
// on grammar cards and in grammar questions.
import 'dart:convert';

import 'package:chahta_learn/data/alphabet.dart';
import 'package:chahta_learn/data/grammar.dart';
import 'package:chahta_learn/data/grammar_patterns.dart';
import 'package:chahta_learn/data/vocab.dart';
import 'package:chahta_learn/models/exercise.dart';

void main() {
  // ignore: avoid_print
  print(const JsonEncoder.withIndent(' ').convert(spokenTexts().toList()..sort()));
}

/// Choctaw texts in grammar lessons (card headlines, Choctaw options and prompts).
Iterable<String> grammarTexts() sync* {
  for (final lesson in [
    grammarAlphabetBasics,
    grammarWordOrder,
    grammarPronouns,
    grammarPossession,
    grammarQuestions,
  ]) {
    for (final e in lesson()) {
      switch (e) {
        case InfoCard(:final big?):
          for (final line in big.split('\n')) {
            // "a  e  o" is a row of letters: each one is said on its own.
            final parts = line.split(RegExp(r'\s{2,}'));
            yield* parts.length > 1 ? parts : [line];
          }
        case Choice():
          if (e.big != null && e.bigIsTarget) yield e.big!;
          if (e.targetOptions) yield* e.options;
        default:
          break;
      }
    }
  }
}

Set<String> spokenTexts() {
  final out = <String>{};
  void add(String t) {
    t = t.trim();
    if (t.isEmpty) return;
    out.add(t);
    // Each word of a phrase gets its own clip too, for the listen chips under explanations.
    final words = t.replaceAll(RegExp(r'[?.!,]'), '').split(' ').where((w) => w.isNotEmpty).toList();
    if (words.length > 1) out.addAll(words.map((w) => w.toLowerCase()));
  }

  for (final l in alphabet) {
    add(l.glyph);
    if (l.example != null) add(l.example!);
  }
  for (final w in allWords) {
    add(w.choctaw);
  }
  for (final p in grammarPatterns) {
    for (final f in p.forms) {
      add(f.choctaw);
    }
  }
  grammarTexts().forEach(add);
  return out;
}
