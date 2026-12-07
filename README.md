# Chahta Steps · Chahta anumpa

A gamified Choctaw language learning app for **Android** and **Windows**, built with Flutter.
It is the Choctaw version of [Tsalagi Steps](https://github.com/DrigandMossa/CL), the Cherokee app, and keeps its lessons, games and progress system.

## What's inside

- **Alphabet and sounds:** all 24 letters of the Choctaw Nation alphabet, taught in groups: the long and short vowels (a, e, o and ʋ, i, u), the nasal vowels (a̱, i̱, o̱), consonants that sound like English, and ch, sh and the breathy hl. Each letter has a sound guide, an example word and a full tappable chart.
- **Vocabulary:** greetings, numbers 1–10, people and family, animals, colors, nature and food, and question words (about 60 words).
- **Grammar:** how Choctaw is written (long, short and nasal vowels, doubled consonants), "who is doing it" with li and ish (impa li, ish impa, impa), owners with sʋ-/chi- and ʋm/chim/im, word order (hushi homma, "a red bird"), and questions (nanta, katimma, kʋta, ho).
- **Sound:** a speaker button on every letter, word and phrase, plus "What do you hear?" listening questions. Out of the box the sounds are a computer voice. In the **Progress** tab, you can add recordings of Choctaw speakers: **Import recordings** copies MP3 or WAV files you have saved yourself (named after the word, such as `halito.mp3`), and **Download native audio** tries to save the Choctaw Nation dictionary's recordings (in December 2026 the site refuses downloads from apps, HTTP 403). Added recordings play offline: in lessons, and in a searchable **Dictionary** under Practice (see below). For any word without a saved recording, a globe button ("Hear a Choctaw speaker online") opens that word in the Choctaw Nation's online dictionary in your browser.
- **Speaking:** optional "Say it out loud" exercises: hear the word, record yourself, and the built-in pronunciation checker tells you whether it sounded like the right word and what sounds it heard. It runs offline on the device. See `tool/speech/README.md`.
- **Lesson settings:** turn listening exercises, speaking exercises and automatic sound on or off (the sliders icon on the Learn screen, or the Progress tab). Speaking is off by default because it uses the microphone.
- **Lessons:** multiple choice, match the pairs, "which letter is missing?", spell-the-word with letter tiles, and listening. Wrong answers come back at the end of the lesson.
- **Practice:** quick review, speaking practice, grammar patterns, letter sounds and spelling.
- **Motivation:** XP, a daily goal, day streaks, hearts per lesson, perfect-lesson count, and a 7-day XP chart. Progress is saved on the device.

### What changed from the Cherokee app

Choctaw is written with Latin letters, not a syllabary, so the syllabary chart became an alphabet chart and the tracing and "look-alike letters" features were dropped (English speakers already write these letters). In their place are letter-sound drills, "which letter is missing?" questions and spelling practice.

## Downloads

Every push to `main` runs [`.github/workflows/build.yml`](.github/workflows/build.yml), which tests the app and builds:

- `ChahtaSteps.apk` (Android)
- `ChahtaSteps-windows.zip` (unzip and run `ChahtaSteps.exe`)

Both are attached to a GitHub Release named "Chahta Steps build N" (see the Releases page).

The APK is signed with a debug key, which is fine for installing directly. Publishing to Google Play needs a release keystore; see https://docs.flutter.dev/deployment/android.

## Building yourself

Install Flutter 3.50 or newer, then:

```sh
flutter pub get
flutter test
flutter run                     # on a connected phone or desktop
flutter build apk --release     # Android, on any OS with the Android SDK
flutter build windows --release # Windows, must be run on Windows
```

## Code map

| Path | What it holds |
| --- | --- |
| `lib/data/alphabet.dart` | The letters, sound guides, example words, and splitting words into letters |
| `lib/data/vocab.dart` | Vocabulary lists |
| `lib/data/grammar.dart` | Grammar lesson cards and questions |
| `lib/data/grammar_patterns.dart` | Word patterns for grammar practice |
| `lib/data/course.dart` | Units, lessons and the exercise generator |
| `lib/state/progress.dart` | XP, streaks, unlocked lessons, saved on device |
| `lib/speech/` | Offline pronunciation checker (features, phone network, scoring) |
| `lib/screens/` | Learn path, lessons, alphabet chart, practice, progress |
| `tool/audio/` | Computer-voice generator and the list of texts that need sound |

To add a lesson, add words to `vocab.dart` (or a grammar function to `grammar.dart`) and add a `Lesson` to a `Unit` in `course.dart`, then rerun `tool/audio/generate_audio.py` so the new words get sound.

## Sources

Words and spellings follow the Choctaw Nation of Oklahoma's School of Choctaw Language (Chahta Anumpa Aiikhvna):

- [Choctaw Dictionary alphabet](https://dictionary.choctawnation.com/alphabet): letters, sounds and example words
- ["Choctaw 1" lessons](https://www.choctawnation.com/lessons/choctaw-1/chapter-1/lesson-1/) and lesson sheets: numbers, colors, animals, word order, verbs with li and ish, owner words ʋm/chim/im, question words
- [Choctaw Phrasebook](https://phrases.choctawnation.com/) and [language page](https://www.choctawnation.com/about/language/): halito, yakoke, chi pisa la chike, phrases with hohchifo yʋt
- Kinship terms were checked against the [Mississippi Band of Choctaw Indians dictionary](https://dictionary.choctaw.org/en/kinship) and the Choctaw Cultural Center's family packet.

The app writes ʋ for the short "uh" (the Choctaw Nation lessons also type it as v) and an underline for nasal vowels, as the Choctaw Nation dictionary does. The Mississippi Band uses a different spelling system (for example hashki for "my mother", where the Choctaw Nation writes sʋshki).

## Content review needed

The course content was compiled from Choctaw Nation teaching materials and **has not been reviewed by a first-language speaker**. Before sharing widely:

1. Have a fluent speaker or the Choctaw Nation School of Choctaw Language check every word, spelling and grammar note. Words most worth a second look: am achukma ("I'm fine"), a̱ ("yes"), luak ("fire") and the owner forms ʋm ofi / chim ofi / im ofi.
2. **Audio.** The app ships with no recordings of people. The **Download native audio** button (Progress tab) reads the Choctaw Nation dictionary's word list at dictionary.choctawnation.com and saves every MP3 recording in the app's own storage on that device (`lib/audio/`). It identifies itself as an app, asks the server for one thing at a time with a pause in between, follows the site's robots.txt, resumes where it stopped, and stops for good if the site refuses it: it never poses as a browser. As of December 2026 the site's bot protection refuses it (HTTP 403), so the practical routes are **Import recordings** or asking the Choctaw Nation for permission or an export. It needs the internet once; after that the recordings play offline, in lessons wherever a course word has one, and all of them in the Dictionary screen. Anything without a recording (letter sounds, most phrases) keeps the computer voice. The speaking checker also compares learners with the recordings of course words. The recordings are the Choctaw Nation's: they are never committed to this repository or included in releases, and are for the device owner's personal study. The bundled clips are a computer voice (Piper "lessac") reading Choctaw sounds from their spelling. It cannot say the breathy hl or real nasal vowels and has no Choctaw pitch accent, so treat it as a rough guide. The Choctaw Nation dictionary has recordings of real speakers; with their permission, or with a fluent speaker's own recordings, drop WAV files into `assets/audio/real/` (named as in `lib/data/audio_manifest.dart`) and rerun `generate_audio.py`. Real files always win.
3. **Pronunciation checker.** It uses a multilingual phone recognizer limited to Choctaw sounds, and has only been tested on computer voices. A single letter is compared only with the other letters of its group (vowels or consonants) and must be in the best 4. See `tool/speech/README.md`.

## Credits

- Choctaw language content: Choctaw Nation of Oklahoma, School of Choctaw Language (see Sources).
- Native speaker recordings: the [Choctaw Nation of Oklahoma](https://www.choctawnation.com/) dictionary, [dictionary.choctawnation.com](https://dictionary.choctawnation.com/). Downloaded on request to the learner's device, not distributed with the app. Yakoke!
- Computer voice: [Piper](https://github.com/rhasspy/piper) "lessac" voice.
- Pronunciation checking uses a trimmed copy of the [Allosaurus](https://github.com/xinjli/allosaurus) `uni2005` phone recognizer (GPL-3.0). See `assets/speech/NOTICE.txt`.
- Choctaw text is shown with [Noto Sans](https://fonts.google.com/noto/specimen/Noto+Sans), SIL Open Font License 1.1.
