/// The Choctaw alphabet (Chahta anumpa), as taught by the Choctaw Nation's
/// School of Choctaw Language (https://dictionary.choctawnation.com/alphabet).
///
/// Choctaw is written with Latin letters. Three things are new for English readers:
/// - ʋ (also typed v) is a short "uh" vowel.
/// - An underline marks a nasal vowel: a̱, i̱, o̱ are said partly through the nose.
///   Before a consonant the nasal is often spelled with n or m instead: tanchi, untuklo.
/// - hl (lh before a consonant) is a breathy "l", like the "hl" in Welsh "Llanelli".
/// Doubled consonants (nn, kk, ll) are held longer.
library;

/// Combining macron below (U+0331), the underline on nasal vowels.
const nasalMark = '̱';

class Letter {
  const Letter(this.glyph, this.key, this.hint, {this.example, this.meaning});

  /// The letter as written, e.g. "ch" or "a̱".
  final String glyph;

  /// Short, unique description of the sound, e.g. 'ch as in "church"'.
  final String key;

  /// A fuller pronunciation hint for English speakers.
  final String hint;

  /// A Choctaw word with this sound, and its meaning.
  final String? example;
  final String? meaning;

  bool get isVowel => vowelLetters.contains(glyph);
  bool get isNasal => glyph.endsWith(nasalMark);
}

const vowelLetters = {'a', 'ʋ', 'e', 'i', 'o', 'u', 'a̱', 'i̱', 'o̱', 'u̱'};

const alphabet = <Letter>[
  // Vowels: three long (a, e, o) and three short (ʋ, i, u).
  Letter('a', 'a as in "father"', 'A long "a", as in "father". Say it with your mouth open.', example: 'apisa', meaning: 'mirror'),
  Letter(
    'ʋ',
    'uh as in "sofa"',
    'A short "uh", like the "a" in "sofa". It is often typed as v, so you may see achvffa for achʋffa.',
    example: 'ʋllo̱si',
    meaning: 'baby',
  ),
  Letter('e', 'ee as in "fee"', 'A long "ee", as in "fee".', example: 'achefa', meaning: 'to wash'),
  Letter('i', 'i as in "itch"', 'A short "i", as in "itch".', example: 'iti', meaning: 'tree'),
  Letter('o', 'o as in "go"', 'A long "o", as in "go", without sliding into "w" at the end.', example: 'ohoyo', meaning: 'woman'),
  Letter('u', 'u as in "put"', 'A short "u", as in "put", with the lips nearly closed.', example: 'ushi', meaning: 'child'),
  // Nasal vowels.
  Letter(
    'a̱',
    'nasal "ah"',
    'A long "ah" said partly through the nose, like the French "an". The line under the letter means "nasal".',
    example: 'hla̱fa',
    meaning: 'mark',
  ),
  Letter(
    'i̱',
    'nasal "ee"',
    'A long "ee" said partly through the nose.',
    example: 'mi̱ko',
    meaning: 'chief',
  ),
  Letter('o̱', 'nasal "oh"', 'A long "oh" said partly through the nose, like the French "on".'),
  // Consonants that sound as in English.
  Letter('b', 'b as in "ball"', '"b" as in "ball".', example: 'bʋshpo', meaning: 'knife'),
  Letter('f', 'f as in "fire"', '"f" as in "fire".', example: 'fichik', meaning: 'star'),
  Letter('h', 'h as in "hot"', '"h" as in "hot". It is also said before other consonants, as in tohbi.', example: 'haknip', meaning: 'body'),
  Letter('k', 'k as in "kitchen"', '"k" as in "kitchen".', example: 'koni', meaning: 'skunk'),
  Letter('l', 'l as in "lemon"', '"l" as in "lemon".', example: 'luksi', meaning: 'turtle'),
  Letter('m', 'm as in "match"', '"m" as in "match".', example: 'mi̱ko', meaning: 'chief'),
  Letter('n', 'n as in "new"', '"n" as in "new".', example: 'nʋni', meaning: 'fish'),
  Letter('p', 'p as in "pot"', '"p" as in "pot".', example: 'pinti', meaning: 'mouse'),
  Letter('s', 's as in "sun"', '"s" as in "sun".', example: 'sinti', meaning: 'snake'),
  Letter('t', 't as in "toy"', '"t" as in "toy".', example: 'tanchi', meaning: 'corn'),
  Letter('w', 'w as in "work"', '"w" as in "work".', example: 'wak', meaning: 'cow'),
  Letter('y', 'y as in "yellow"', '"y" as in "yellow".', example: 'yʋnʋsh', meaning: 'buffalo'),
  // Letters made of two characters.
  Letter('ch', 'ch as in "church"', '"ch" as in "church". It counts as one letter.', example: 'chukfi', meaning: 'rabbit'),
  Letter('sh', 'sh as in "shoe"', '"sh" as in "shoe". It counts as one letter.', example: 'shukha', meaning: 'hog'),
  Letter(
    'hl',
    'breathy "l" (hl)',
    'A breathy "l": put your tongue where it goes for "l" and blow air past its sides, '
        'as in the "hl" of Welsh "Llanelli". Before a consonant it is spelled lh. It counts as one letter.',
    example: 'hla̱fa',
    meaning: 'mark',
  ),
];

final Map<String, Letter> byGlyph = {for (final l in alphabet) l.glyph: l};

/// One group of letters, taught together in a lesson and shown together on the chart.
class LetterRow {
  const LetterRow(this.name, this.glyphs);
  final String name;
  final List<String> glyphs;
  List<Letter> get all => [for (final g in glyphs) byGlyph[g]!];
}

const letterRows = <LetterRow>[
  LetterRow('Vowels', ['a', 'ʋ', 'e', 'i', 'o', 'u']),
  LetterRow('Nasal vowels', ['a̱', 'i̱', 'o̱']),
  LetterRow('B to N', ['b', 'f', 'h', 'k', 'l', 'm', 'n']),
  LetterRow('P to Y', ['p', 's', 't', 'w', 'y']),
  LetterRow('Ch, Sh, Hl', ['ch', 'sh', 'hl']),
];

/// Splits Choctaw text into letters: ch, sh, hl and lh are one letter each, and a
/// vowel with the nasal underline is one letter. Spaces and punctuation are dropped.
List<String> splitLetters(String text) {
  final t = text.toLowerCase().replaceAll('v', 'ʋ');
  final chars = t.runes.map(String.fromCharCode).toList();
  final out = <String>[];
  for (var i = 0; i < chars.length; i++) {
    final c = chars[i];
    final next = i + 1 < chars.length ? chars[i + 1] : '';
    if (c == nasalMark) continue;
    if (next == nasalMark) {
      out.add('$c$nasalMark');
      i++;
      continue;
    }
    final pair = '$c$next';
    if (pair == 'ch' || pair == 'sh' || pair == 'hl' || pair == 'lh') {
      out.add(pair);
      i++;
      continue;
    }
    if (RegExp(r'[a-zʋ]').hasMatch(c)) out.add(c);
  }
  return out;
}

/// Writes a word with dots between its letters, e.g. chukfi -> ch·u·k·f·i.
String spellOut(String text) => text.split(' ').map((w) => splitLetters(w).join('·')).join('  ');
