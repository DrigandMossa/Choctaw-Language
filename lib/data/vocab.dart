/// Vocabulary used in the course.
///
/// Spellings follow the Choctaw Nation's School of Choctaw Language (Chahta Anumpa
/// Aiikhvna): its online dictionary, "Choctaw 1" lessons and phrasebook. They use the
/// traditional alphabet, with ʋ for the short "uh" vowel (also typed as v) and an
/// underline for nasal vowels (a̱, i̱, o̱). Other communities, such as the Mississippi
/// Band of Choctaw Indians, write some words differently. Every entry should be
/// reviewed by a first-language speaker before release.
library;

import 'alphabet.dart';

class Word {
  const Word(this.choctaw, this.english, {this.note, this.say});

  /// Choctaw spelling.
  final String choctaw;

  /// English meaning.
  final String english;

  /// Optional usage note.
  final String? note;

  /// Optional English-speaker pronunciation guide, e.g. "hah-lih-toh".
  final String? say;

  /// One tile per letter (ch, sh, hl, lh and nasal vowels count as one letter).
  List<String> get letters => splitLetters(choctaw);

  bool get isPhrase => choctaw.contains(' ');
}

const greetings = <Word>[
  Word('halito', 'hello', say: 'hah-lih-toh', note: 'The everyday greeting.'),
  Word(
    'chim achukma',
    'how are you?',
    note: 'Literally "are you well?". chim means "you" or "your" and achukma means "good, well".',
  ),
  Word('am achukma', "I'm fine", note: 'Literally "it is good to me". am means "to me" or "my".'),
  Word('yakoke', 'thank you', say: 'yah-koh-keh'),
  Word('a̱', 'yes', note: 'A long nasal "a", said through the nose.'),
  Word('keyu', 'no'),
  Word(
    'chi pisa la chike',
    'see you later',
    note: 'The Choctaw Nation translates it "until we meet again". It is the usual way to say goodbye.',
  ),
];

const numbers = <Word>[
  Word('achʋffa', 'one'),
  Word('tuklo', 'two'),
  Word('tuchina', 'three'),
  Word('ushta', 'four'),
  Word('tahlapi', 'five'),
  Word('hannali', 'six', note: 'The doubled nn is held longer. hanali, with one n, means "leg".'),
  Word('untuklo', 'seven', note: 'untuklo is built on tuklo, "two".'),
  Word('untuchina', 'eight', note: 'untuchina is built on tuchina, "three".'),
  Word('chakkali', 'nine'),
  Word('pokkoli', 'ten'),
];

const people = <Word>[
  Word('hattak', 'man'),
  Word('ohoyo', 'woman'),
  Word('ushi', 'child, son'),
  Word('ʋllo̱si', 'baby'),
  Word('ishki', 'mother', note: 'This is "his or her mother". Family words are usually said with an owner.'),
  Word('iki', 'father', note: 'This is "his or her father".'),
  Word('pokni', 'grandmother'),
  Word('Chahta', 'Choctaw'),
  Word('chokkachaffa', 'family', note: 'The family or household that lives together.'),
];

const animals = <Word>[
  Word('ofi', 'dog'),
  Word('katos', 'cat'),
  Word('hushi', 'bird'),
  Word('nʋni', 'fish'),
  Word('wak', 'cow'),
  Word('issi', 'deer'),
  Word('chukfi', 'rabbit'),
  Word('luksi', 'turtle'),
  Word('sinti', 'snake'),
  Word('yʋnʋsh', 'buffalo'),
];

const colors = <Word>[
  Word('homma', 'red'),
  Word('okchakko', 'blue'),
  Word('lakna', 'yellow'),
  Word('tohbi', 'white'),
  Word('lusa', 'black'),
  Word('okchamali', 'green'),
  Word('lusakbi', 'brown'),
];

const nature = <Word>[
  Word('oka', 'water'),
  Word('luak', 'fire'),
  Word('iti', 'tree'),
  Word('hʋshi', 'sun', note: 'hʋshi also means "month".'),
  Word('fichik', 'star'),
  Word('bok', 'river'),
  Word('chukka', 'house, home'),
  Word('tanchi', 'corn'),
  Word('banaha', 'shuck bread', note: 'Corn bread wrapped and boiled in corn shucks, a traditional Choctaw food.'),
  Word('shukha nipi', 'pork', note: 'Literally "hog meat": shukha is "hog" and nipi is "meat".'),
];

const questionWords = <Word>[
  Word('nanta', 'what?'),
  Word('katimma', 'where?'),
  Word('kʋta', 'who?'),
  Word('katohmi', 'how many?'),
];

const allWords = [...greetings, ...numbers, ...people, ...animals, ...colors, ...nature, ...questionWords];
