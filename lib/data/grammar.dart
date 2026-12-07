/// Grammar lessons: short explanations followed by checks.
///
/// Examples come from the Choctaw Nation's "Choctaw 1" lessons, phrasebook and
/// dictionary, written in the traditional alphabet (ʋ for the short "uh", underline
/// for nasal vowels).
library;

import '../models/exercise.dart';

List<Exercise> grammarAlphabetBasics() => const [
  InfoCard(
    title: 'Letters you already know',
    big: 'Chahta',
    subtitle: 'Choctaw',
    body:
        'Choctaw is written with the same Latin letters as English, so you can read it from day one. '
        'Most consonants sound the way you expect. The vowels are the part to learn.',
  ),
  InfoCard(
    title: 'Long and short vowels',
    big: 'a  e  o\nʋ  i  u',
    subtitle: 'long  ·  short',
    body:
        'Choctaw has three long vowels, a (father), e (fee) and o (go), and three short ones, '
        'ʋ (sofa), i (itch) and u (put). The special letter ʋ is often typed as v, so achʋffa '
        'and achvffa are the same word, "one".',
  ),
  Choice(
    prompt: 'Which letter is the short "uh" sound, as in "sofa"?',
    options: ['a', 'ʋ', 'u', 'o'],
    correct: 1,
    targetOptions: true,
    note: 'ʋ is the short "uh". You will also see it typed as v.',
  ),
  InfoCard(
    title: 'A line under means "nasal"',
    big: 'a̱  i̱  o̱',
    body:
        'A line under a vowel means you say it partly through your nose. a̱ on its own means "yes". '
        'Before a consonant the nasal is usually written with n or m instead, as in tanchi (corn) '
        'and untuklo (seven).',
  ),
  Choice(
    prompt: 'What does the line under a̱ tell you?',
    big: 'a̱',
    options: ['Say it through the nose', 'Say it quickly', 'Say it louder'],
    correct: 0,
  ),
  InfoCard(
    title: 'Doubled letters are held longer',
    big: 'hannali\nhanali',
    subtitle: 'six  ·  leg',
    body:
        'A doubled consonant is held longer, and it can change the meaning. hannali means "six" '
        'but hanali means "leg". ch, sh and hl each count as one letter and are never doubled.',
  ),
  Choice(
    prompt: 'Which word means "six"?',
    options: ['hannali', 'hanali'],
    correct: 0,
    targetOptions: true,
    note: 'hannali, with a long nn, is "six". hanali is "leg".',
  ),
];

List<Exercise> grammarWordOrder() => const [
  InfoCard(
    title: 'The noun comes first',
    big: 'hushi homma',
    subtitle: 'bird red: a red bird',
    body:
        'In Choctaw, colors and numbers come after the thing they describe. '
        'English says "a red bird"; Choctaw says hushi homma, "bird red".',
  ),
  InfoCard(
    title: 'Numbers come after too',
    big: 'chukfi achʋffa\nissi tuchina',
    subtitle: 'one rabbit  ·  three deer',
    body: 'chukfi achʋffa: one rabbit (rabbit one)\nissi tuchina: three deer (deer three)',
  ),
  Choice(
    prompt: 'How do you say "a white house"?',
    options: ['chukka tohbi', 'tohbi chukka'],
    correct: 0,
    targetOptions: true,
    note: 'chukka (house) comes first, then tohbi (white).',
  ),
  Choice(
    prompt: 'What does this mean?',
    big: 'issi tuchina',
    options: ['three deer', 'one rabbit', 'a red bird'],
    correct: 0,
  ),
  Choice(
    prompt: 'How do you say "a blue ball"?',
    options: ['okchakko towa', 'towa okchakko'],
    correct: 1,
    targetOptions: true,
    note: 'towa (ball) comes first, then okchakko (blue).',
  ),
];

List<Exercise> grammarPronouns() => const [
  InfoCard(
    title: 'Who is doing it?',
    big: 'impa li',
    subtitle: 'I am eating',
    body:
        'Choctaw verbs show who does the action with small words around the verb. '
        'li after the verb means "I". impa means "eat", so impa li is "I am eating".',
  ),
  InfoCard(
    title: 'I, you, he or she',
    big: 'impa li\nish impa\nimpa',
    subtitle: 'li  I   ·   ish  you   ·   nothing  he/she',
    body:
        'impa li: I am eating\nish impa: you are eating\nimpa: he or she is eating\n\n'
        'For "he", "she" or "it" there is no extra word at all.',
  ),
  Choice(
    prompt: 'Which means "you are eating"?',
    options: ['impa li', 'ish impa', 'impa'],
    correct: 1,
    targetOptions: true,
    note: 'ish before the verb means "you" (one person).',
  ),
  Choice(
    prompt: 'What does this mean?',
    big: 'impa',
    options: ['I am eating', 'you are eating', 'he or she is eating'],
    correct: 2,
  ),
  InfoCard(
    title: 'The same pattern on "go"',
    big: 'Chukka ia li.',
    subtitle: 'I am going home.',
    body:
        'ia means "go". chukka (home) ia (go) li (I): "I am going home". '
        'Notice the verb comes last in the sentence.\n\n'
        'Katimma ish ia? Where are you going?',
  ),
  Choice(
    prompt: 'Which word in "Katimma ish ia?" means "you"?',
    big: 'Katimma ish ia?',
    options: ['katimma', 'ish', 'ia'],
    correct: 1,
    note: 'katimma is "where", ish is "you" and ia is "go".',
  ),
];

List<Exercise> grammarPossession() => const [
  InfoCard(
    title: 'My, your, his or her',
    big: 'sʋshki',
    subtitle: 'my mother',
    body:
        'Family words and body parts are said with an owner, shown at the front of the word. '
        'ishki is "his or her mother"; sʋshki is "my mother".',
  ),
  InfoCard(
    title: 'Mother',
    big: 'sʋshki\nchishki\nishki',
    subtitle: 'my  ·  your  ·  his/her',
    body: 'sʋshki: my mother\nchishki: your mother\nishki: his or her mother',
  ),
  Choice(prompt: 'How do you say "your mother"?', options: ['sʋshki', 'chishki', 'ishki'], correct: 1, targetOptions: true),
  InfoCard(
    title: 'Things you own',
    big: 'ʋm ofi\nchim ofi\nim ofi',
    subtitle: 'ʋm my  ·  chim your  ·  im his/her',
    body:
        'Other things, like pets, use a second set of owner words: ʋm (my), chim (your) and im (his or her). '
        'Before a consonant they are often said a̱, chi̱ and i̱, as in a̱ chukka, "my house".',
  ),
  Choice(
    prompt: 'What does this mean?',
    big: 'chim ofi',
    options: ['my dog', 'your dog', 'his or her dog'],
    correct: 1,
  ),
  Choice(prompt: 'How do you say "my dog"?', options: ['ʋm ofi', 'chim ofi', 'im ofi'], correct: 0, targetOptions: true),
];

List<Exercise> grammarQuestions() => const [
  InfoCard(
    title: 'Asking a question',
    big: 'Chi hohchifo yʋt nanta?',
    subtitle: 'What is your name?',
    body:
        'chi (your) hohchifo (name) yʋt (marks the subject) nanta (what). '
        'The question word often comes last.',
  ),
  Choice(
    prompt: 'Which word in the question means "what"?',
    big: 'Chi hohchifo yʋt nanta?',
    options: ['chi', 'hohchifo', 'nanta'],
    correct: 2,
  ),
  InfoCard(
    title: 'Yes-or-no questions',
    big: 'Chi laksha ho?',
    subtitle: 'Are you sweating?',
    body:
        'A yes-or-no question can end in ho (or ho̱), which works like a spoken question mark. '
        'chi laksha is "you are sweating"; adding ho turns it into a question.',
  ),
  Choice(
    prompt: 'What turns "chi laksha" into a question?',
    big: 'Chi laksha ho?',
    options: ['the ending ho', 'the word chi', 'the word laksha'],
    correct: 0,
  ),
];
