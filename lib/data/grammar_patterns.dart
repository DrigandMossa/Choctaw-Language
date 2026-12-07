/// Word patterns for grammar practice: the same small word or prefix across several words.
///
/// Forms follow the Choctaw Nation's "Choctaw 1" lessons (verbs with li and ish, owner
/// words ʋm / chim / im, noun-then-describer word order) and dictionary.
library;

import 'dart:math';

import '../models/exercise.dart';

class Form {
  const Form(this.choctaw, this.english, this.part);
  final String choctaw;
  final String english;

  /// The piece this form shows, e.g. "li (I)". Forms of different patterns that share
  /// a part are used for "use the same pattern on a new word" questions.
  final String part;
}

enum PatternKind { person, owner, order, question }

class GrammarPattern {
  const GrammarPattern(this.kind, this.title, this.explain, this.forms);
  final PatternKind kind;
  final String title;
  final String explain;
  final List<Form> forms;
}

const grammarPatterns = <GrammarPattern>[
  GrammarPattern(
    PatternKind.person,
    'Who is eating?',
    'li after the verb means "I", ish before it means "you", and nothing extra means "he or she". impa is "eat".',
    [
      Form('impa li', 'I am eating', 'li (I)'),
      Form('ish impa', 'you are eating', 'ish (you)'),
      Form('impa', 'he or she is eating', 'nothing (he/she)'),
    ],
  ),
  GrammarPattern(
    PatternKind.person,
    'Who is going?',
    'The same words work on ia, "go".',
    [
      Form('ia li', 'I am going', 'li (I)'),
      Form('ish ia', 'you are going', 'ish (you)'),
      Form('ia', 'he or she is going', 'nothing (he/she)'),
    ],
  ),
  GrammarPattern(
    PatternKind.person,
    'Who is sleeping?',
    'And on nusi, "sleep".',
    [
      Form('nusi li', 'I am sleeping', 'li (I)'),
      Form('ish nusi', 'you are sleeping', 'ish (you)'),
      Form('nusi', 'he or she is sleeping', 'nothing (he/she)'),
    ],
  ),
  GrammarPattern(
    PatternKind.owner,
    'Whose dog?',
    'Owner words come before the thing owned: ʋm (my), chim (your), im (his or her). ofi is "dog".',
    [
      Form('ʋm ofi', 'my dog', 'ʋm (my)'),
      Form('chim ofi', 'your dog', 'chim (your)'),
      Form('im ofi', 'his or her dog', 'im (his/her)'),
    ],
  ),
  GrammarPattern(
    PatternKind.owner,
    'Whose horse?',
    'The same owner words on issuba, "horse".',
    [
      Form('ʋm issuba', 'my horse', 'ʋm (my)'),
      Form('chim issuba', 'your horse', 'chim (your)'),
      Form('im issuba', 'his or her horse', 'im (his/her)'),
    ],
  ),
  GrammarPattern(
    PatternKind.owner,
    'Whose mother?',
    'Family words take the owner at the front of the word itself: sʋ- (my), chi- (your).',
    [
      Form('sʋshki', 'my mother', 'sʋ- (my)'),
      Form('chishki', 'your mother', 'chi- (your)'),
      Form('ishki', 'his or her mother', 'ishki (his/her)'),
    ],
  ),
  GrammarPattern(
    PatternKind.order,
    'Noun first',
    'Colors and numbers come after the noun: "bird red", "rabbit one".',
    [
      Form('hushi homma', 'a red bird', 'noun + color'),
      Form('chukka tohbi', 'a white house', 'noun + color'),
      Form('chukfi achʋffa', 'one rabbit', 'noun + number'),
      Form('issi tuchina', 'three deer', 'noun + number'),
    ],
  ),
  GrammarPattern(
    PatternKind.question,
    'Question words',
    'Question words ask what, where, who and how many.',
    [
      Form('nanta', 'what?', 'question word'),
      Form('katimma', 'where?', 'question word'),
      Form('kʋta', 'who?', 'question word'),
      Form('katohmi', 'how many?', 'question word'),
    ],
  ),
];

/// A grammar study session: three patterns, each shown as a table and then practiced,
/// with "use the same pattern on a new word" questions between related patterns.
List<Exercise> buildGrammarPractice({Random? random}) {
  final rnd = random ?? Random();
  final picked = (grammarPatterns.toList()..shuffle(rnd)).take(3).toList();
  final out = <Exercise>[];
  for (final p in picked) {
    final parts = p.forms.map((f) => f.part).toSet();
    out.add(
      InfoCard(
        title: p.title,
        big: p.forms.map((f) => f.choctaw).join('\n'),
        subtitle: parts.length > 1 ? parts.join('  ·  ') : null,
        body: '${p.explain}\n\n${p.forms.map((f) => '${f.choctaw}: ${f.english}').join('\n')}',
      ),
    );
    final f = p.forms.toList()..shuffle(rnd);
    final choctawOpts = (p.forms.map((x) => x.choctaw).toList()..shuffle(rnd));
    out.add(
      Choice(
        prompt: 'Which means "${f[0].english}"?',
        options: choctawOpts,
        correct: choctawOpts.indexOf(f[0].choctaw),
        targetOptions: true,
        note: parts.length > 1 ? '${f[0].choctaw} uses ${f[0].part}.' : null,
      ),
    );
    final englishOpts = (p.forms.map((x) => x.english).toList()..shuffle(rnd));
    out.add(
      Choice(
        prompt: 'What does this mean?',
        big: f[1].choctaw,
        options: englishOpts,
        correct: englishOpts.indexOf(f[1].english),
      ),
    );
    // Transfer: a pattern learned on one word, used on another word of the same kind.
    final other = grammarPatterns
        .where((q) => q != p && q.kind == p.kind && (q.kind == PatternKind.person || q.kind == PatternKind.owner))
        .toList()
      ..shuffle(rnd);
    if (other.isNotEmpty) {
      final shared = [
        for (final a in p.forms)
          for (final b in other.first.forms)
            if (a.part == b.part) (a, b),
      ]..shuffle(rnd);
      if (shared.isNotEmpty) {
        final (a, b) = shared.first;
        final opts = (other.first.forms.map((x) => x.choctaw).toList()..shuffle(rnd));
        out.add(
          Choice(
            prompt: '${a.choctaw} is "${a.english}". Using the same pattern, which means "${b.english}"?',
            options: opts,
            correct: opts.indexOf(b.choctaw),
            targetOptions: true,
            note: 'Both use ${a.part}.',
          ),
        );
      }
    }
  }
  final last = picked.last;
  out.add(MatchPairs(pairs: [for (final f in last.forms) (f.choctaw, f.english)]));
  return out;
}
