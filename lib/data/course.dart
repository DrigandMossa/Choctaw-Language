import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/exercise.dart';
import 'alphabet.dart';
import 'audio_manifest.dart';
import 'grammar.dart';
import 'vocab.dart';

enum LessonKind { letters, vocab, grammar }

class Lesson {
  const Lesson.letters(this.id, this.title, this.rows) : kind = LessonKind.letters, words = const [], grammar = null;
  const Lesson.vocab(this.id, this.title, this.words) : kind = LessonKind.vocab, rows = const [], grammar = null;
  const Lesson.grammar(this.id, this.title, this.grammar)
    : kind = LessonKind.grammar,
      rows = const [],
      words = const [];

  final String id;
  final String title;
  final LessonKind kind;
  final List<int> rows; // indexes into letterRows
  final List<Word> words;
  final List<Exercise> Function()? grammar;

  List<Letter> get letters => [for (final r in rows) ...letterRows[r].all];

  IconData get icon => switch (kind) {
    LessonKind.letters => Icons.abc,
    LessonKind.vocab => Icons.chat_bubble_outline,
    LessonKind.grammar => Icons.menu_book_outlined,
  };
}

class Unit {
  const Unit(this.title, this.description, this.color, this.lessons);
  final String title;
  final String description;
  final Color color;
  final List<Lesson> lessons;
}

final course = <Unit>[
  Unit('Sounds I', 'How Choctaw is written, and its vowels', const Color(0xFF2F5D8A), [
    const Lesson.grammar('g-basics', 'How Choctaw is written', grammarAlphabetBasics),
    const Lesson.letters('l-vowels', 'Vowels  a ʋ e i o u', [0]),
    const Lesson.letters('l-nasal', 'Nasal vowels  a̱ i̱ o̱', [1]),
  ]),
  Unit('First Words', 'Greetings and saying thank you', const Color(0xFFB5482B), [
    Lesson.vocab('v-greet1', 'Hello & thank you', greetings.sublist(0, 4)),
    Lesson.vocab('v-greet2', 'Yes, no, see you', greetings.sublist(4)),
  ]),
  Unit('Sounds II', 'Consonants that sound like English', const Color(0xFF7A5C2E), [
    const Lesson.letters('l-b', 'B to N  b f h k l m n', [2]),
    const Lesson.letters('l-p', 'P to Y  p s t w y', [3]),
  ]),
  Unit('Counting', 'Numbers one to ten', const Color(0xFF3D6B4F), [
    Lesson.vocab('v-num1', 'One to five', numbers.sublist(0, 5)),
    Lesson.vocab('v-num2', 'Six to ten', numbers.sublist(5)),
  ]),
  Unit('Sounds III', 'ch, sh and the breathy hl', const Color(0xFF8C3B5E), [
    const Lesson.letters('l-ch', 'Ch, Sh, Hl', [4]),
  ]),
  Unit('People & Family', 'Who\'s who, and saying "my"', const Color(0xFF2F5D8A), [
    Lesson.vocab('v-people', 'People', people.sublist(0, 4)),
    Lesson.vocab('v-family', 'Family', people.sublist(4)),
    const Lesson.grammar('g-poss', 'My, your, his or her', grammarPossession),
  ]),
  Unit('Speaking', 'How verbs and questions work', const Color(0xFFB5482B), [
    const Lesson.grammar('g-pron', 'I, you, he or she', grammarPronouns),
    Lesson.vocab('v-quest', 'Question words', questionWords),
    const Lesson.grammar('g-quest', 'Asking questions', grammarQuestions),
  ]),
  Unit('Animals', 'Creatures of the woods and home', const Color(0xFF7A5C2E), [
    Lesson.vocab('v-anim1', 'At home', animals.sublist(0, 5)),
    Lesson.vocab('v-anim2', 'In the woods', animals.sublist(5)),
  ]),
  Unit('Colors & Nature', 'The world around you', const Color(0xFF3D6B4F), [
    Lesson.vocab('v-color', 'Colors', colors),
    const Lesson.grammar('g-order', 'A red bird: word order', grammarWordOrder),
    Lesson.vocab('v-nature', 'Nature', nature.sublist(0, 7)),
    Lesson.vocab('v-food', 'Food', nature.sublist(7)),
  ]),
];

final List<Lesson> allLessons = [for (final u in course) ...u.lessons];

/// Every letter taught up to and including [lesson] (used for distractors).
List<Letter> learnedThrough(Lesson lesson) {
  final out = <Letter>[];
  for (final l in allLessons) {
    out.addAll(l.letters);
    if (l.id == lesson.id) break;
  }
  return out;
}

/// Builds the steps for a lesson. Randomized each time.
List<Exercise> buildLesson(Lesson lesson, {Random? random}) {
  final rnd = random ?? Random();
  switch (lesson.kind) {
    case LessonKind.grammar:
      return lesson.grammar!();
    case LessonKind.letters:
      return _letterLesson(lesson.letters, learnedThrough(lesson), rnd);
    case LessonKind.vocab:
      return _vocabLesson(lesson.words, rnd);
  }
}

List<T> _pick<T>(List<T> pool, int n, Random rnd, {required T include}) {
  final others = pool.where((e) => e != include).toList()..shuffle(rnd);
  return ([include, ...others.take(n - 1)])..shuffle(rnd);
}

/// Distractor letters: vowels with vowels and consonants with consonants where possible.
List<Letter> _similar(Letter l, List<Letter> pool) {
  final same = pool.where((x) => x.isVowel == l.isVowel).toList();
  return same.length >= 4 ? same : pool;
}

Choice letterToSound(Letter l, List<Letter> pool, Random rnd) {
  final opts = _pick(_similar(l, pool), 4, rnd, include: l);
  return Choice(
    prompt: 'What sound does this letter make?',
    big: l.glyph,
    options: [for (final o in opts) o.key],
    correct: opts.indexOf(l),
    note: l.hint,
  );
}

Choice soundToLetter(Letter l, List<Letter> pool, Random rnd) {
  final opts = _pick(_similar(l, pool), 4, rnd, include: l);
  return Choice(
    prompt: 'Which letter is ${l.key}?',
    options: [for (final o in opts) o.glyph],
    correct: opts.indexOf(l),
    targetOptions: true,
  );
}

/// "Which letter do you hear?"
Choice listenToLetter(Letter l, List<Letter> pool, Random rnd) {
  final opts = _pick(_similar(l, pool), 4, rnd, include: l);
  return Choice(
    prompt: 'Which letter do you hear?',
    listen: l.glyph,
    options: [for (final o in opts) o.glyph],
    correct: opts.indexOf(l),
    targetOptions: true,
    note: '${l.glyph} is ${l.key}.',
  );
}

/// "Which letter is missing?" in the letter's example word, or null when it has none.
Choice? missingLetter(Letter l, List<Letter> pool, Random rnd) {
  final ex = l.example;
  if (ex == null) return null;
  final letters = splitLetters(ex);
  final at = letters.indexOf(l.glyph);
  if (at < 0) return null;
  final gapped = [for (var i = 0; i < letters.length; i++) i == at ? '_' : letters[i]].join();
  final opts = _pick(_similar(l, pool), 4, rnd, include: l);
  return Choice(
    prompt: 'Which letter is missing from "${l.meaning}"?',
    big: gapped,
    bigIsTarget: false,
    options: [for (final o in opts) o.glyph],
    correct: opts.indexOf(l),
    targetOptions: true,
    note: '$ex means "${l.meaning}".',
  );
}

List<Exercise> _letterLesson(List<Letter> fresh, List<Letter> learned, Random rnd) {
  // Distractors favour this lesson's letters, plus a few older ones.
  final pool = {...fresh, ...(learned.toList()..shuffle(rnd)).take(6)}.toList();
  final out = <Exercise>[];
  for (var i = 0; i < fresh.length; i++) {
    final l = fresh[i];
    out.add(
      InfoCard(
        title: l.isNasal ? 'New sound' : 'New letter',
        big: l.glyph,
        subtitle: l.key,
        body: l.example == null ? l.hint : '${l.hint}\n\nExample: ${l.example} means "${l.meaning}".',
        isNew: true,
      ),
    );
    if (i >= 1) {
      final prev = fresh[i - 1];
      out.add(rnd.nextBool() ? letterToSound(prev, pool, rnd) : soundToLetter(prev, pool, rnd));
    }
  }
  final shuffled = fresh.toList()..shuffle(rnd);
  out.add(MatchPairs(pairs: [for (final l in shuffled.take(4)) (l.glyph, l.key)]));
  for (final l in shuffled.take(4)) {
    out.add(rnd.nextBool() ? letterToSound(l, pool, rnd) : soundToLetter(l, pool, rnd));
  }
  for (final l in shuffled.take(3)) {
    final m = missingLetter(l, pool, rnd);
    if (m != null) out.add(m);
  }
  final listenSay = fresh.toList()..shuffle(rnd);
  for (final l in listenSay.take(2)) {
    out.add(listenToLetter(l, pool, rnd));
  }
  final say = listenSay.firstWhere((l) => l.example != null, orElse: () => listenSay.last);
  out.add(
    say.example != null
        ? SpeakTask(text: say.example!, english: say.meaning, hint: 'listen for ${say.glyph}: ${say.key}')
        : SpeakTask(text: say.glyph, hint: say.key),
  );
  return out;
}

/// "What does the word you hear mean?"
Choice listenToMeaning(Word w, List<Word> pool, Random rnd) {
  final opts = _pick(pool, min(4, pool.length), rnd, include: w);
  return Choice(
    prompt: 'What do you hear?',
    listen: w.choctaw,
    options: [for (final o in opts) o.english],
    correct: opts.indexOf(w),
    note: '${w.choctaw} means "${w.english}".',
  );
}

Choice wordToMeaning(Word w, List<Word> pool, Random rnd) {
  final opts = _pick(pool, min(4, pool.length), rnd, include: w);
  return Choice(
    prompt: 'What does this mean?',
    big: w.choctaw,
    options: [for (final o in opts) o.english],
    correct: opts.indexOf(w),
    note: '${w.choctaw} means "${w.english}".',
  );
}

Choice meaningToWord(Word w, List<Word> pool, Random rnd) {
  final opts = _pick(pool, min(4, pool.length), rnd, include: w);
  return Choice(
    prompt: 'How do you say "${w.english}"?',
    options: [for (final o in opts) o.choctaw],
    correct: opts.indexOf(w),
    targetOptions: true,
    note: '"${w.english}" is ${w.choctaw}.',
  );
}

BuildWord buildWord(Word w, Random rnd) {
  final extra = (alphabet.toList()..shuffle(rnd)).where((l) => !w.letters.contains(l.glyph)).take(2);
  return BuildWord(
    english: w.english,
    hint: w.say,
    answer: w.letters,
    tiles: [...w.letters, ...extra.map((l) => l.glyph)]..shuffle(rnd),
  );
}

List<Exercise> _vocabLesson(List<Word> words, Random rnd) {
  // Wider pool for distractors.
  final theme = allWords.where((w) => !words.contains(w)).toList()..shuffle(rnd);
  final pool = [...words, ...theme.take(3)];
  final out = <Exercise>[];
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    out.add(
      InfoCard(
        title: 'New word',
        big: w.choctaw,
        subtitle: w.say != null ? '${spellOut(w.choctaw)}  ·  ${w.say}' : spellOut(w.choctaw),
        body: '"${w.english}"${w.note != null ? '\n\n${w.note}' : ''}',
        isNew: true,
      ),
    );
    out.add(wordToMeaning(w, pool, rnd));
    if (i >= 1) out.add(meaningToWord(words[i - 1], pool, rnd));
  }
  final shuffled = words.toList()..shuffle(rnd);
  out.add(MatchPairs(pairs: [for (final w in shuffled.take(4)) (w.choctaw, w.english)]));
  for (final w in shuffled.where((w) => !w.isPhrase && w.letters.length > 1).take(2)) {
    out.add(buildWord(w, rnd));
  }
  for (final w in shuffled.take(2)) {
    out.add(listenToMeaning(w, pool, rnd));
  }
  for (final w in shuffled.reversed.take(2)) {
    out.add(SpeakTask(text: w.choctaw, english: w.english, hint: w.say));
  }
  out.add(meaningToWord(shuffled.last, pool, rnd));
  return out;
}

/// A quick mixed review of everything learned so far.
List<Exercise> buildReview(Set<String> completedIds, {Random? random}) {
  final rnd = random ?? Random();
  final let = <Letter>[];
  final words = <Word>[];
  for (final l in allLessons) {
    if (!completedIds.contains(l.id)) continue;
    let.addAll(l.letters);
    words.addAll(l.words);
  }
  if (let.length < 4) let.addAll(letterRows[0].all.where((x) => !let.contains(x)));
  final out = <Exercise>[];
  final s = let.toList()..shuffle(rnd);
  for (final x in s.take(5)) {
    out.add(switch (rnd.nextInt(3)) {
      0 => letterToSound(x, let, rnd),
      1 => soundToLetter(x, let, rnd),
      _ => listenToLetter(x, let, rnd),
    });
  }
  final gap = s.map((x) => missingLetter(x, let, rnd)).whereType<Choice>().firstOrNull;
  if (gap != null) out.add(gap);
  if (words.length >= 4) {
    final w = words.toList()..shuffle(rnd);
    for (final x in w.take(4)) {
      out.add(rnd.nextBool() ? wordToMeaning(x, words, rnd) : meaningToWord(x, words, rnd));
    }
    final single = w.where((x) => !x.isPhrase && x.letters.length > 1).toList();
    if (single.isNotEmpty) out.add(buildWord(single.first, rnd));
    out.add(SpeakTask(text: w.first.choctaw, english: w.first.english, hint: w.first.say));
  } else {
    out.add(SpeakTask(text: s.last.glyph, hint: s.last.key));
  }
  out.shuffle(rnd);
  return out;
}

/// A speaking-only session: say learned letter sounds and words aloud and get them checked.
List<Exercise> buildSpeakingPractice(Set<String> completedIds, {Random? random}) {
  final rnd = random ?? Random();
  final let = <Letter>[];
  final words = <Word>[];
  for (final l in allLessons) {
    if (!completedIds.contains(l.id)) continue;
    let.addAll(l.letters);
    words.addAll(l.words);
  }
  if (let.isEmpty) let.addAll(letterRows[0].all);
  if (words.isEmpty) words.addAll(allLessons.expand((l) => l.words).take(6));
  List<T> pick<T>(List<T> items, String Function(T) text, int n) =>
      (items.where((x) => audioClips.containsKey(text(x))).toSet().toList()..shuffle(rnd)).take(n).toList();

  return <Exercise>[
    for (final l in pick(let, (l) => l.glyph, 3)) SpeakTask(text: l.glyph, hint: l.key),
    for (final w in pick(words.where((w) => !w.isPhrase).toList(), (w) => w.choctaw, 6))
      SpeakTask(text: w.choctaw, english: w.english, hint: w.say),
  ];
}
