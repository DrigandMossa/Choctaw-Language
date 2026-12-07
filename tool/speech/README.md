# Pronunciation checker

"Say it out loud" exercises are checked on the device, with no internet connection.

## How it works

1. The recording (16 kHz WAV) is downsampled to 8 kHz and turned into MFCC features
   (`lib/speech/features.dart`, a port of the Allosaurus front end).
2. A multilingual phone recogniser turns the features into phone probabilities every 30 ms
   (`lib/speech/phone_net.dart`). The network is Allosaurus `uni2005`
   (Li et al. 2020, *Universal Phone Recognition with a Multilingual Allophone System*),
   trained on recorded human speech in about 2,000 languages. Its output is cut down to
   64 phones and grouped into 21 Choctaw sound classes: long a, e, o; short ʋ, i, u;
   b, p, t, k, ch, sh, s, f, h, hl, m, n, l, w, y. Nasal vowels count as their plain vowel,
   and a doubled consonant counts once.
3. The checker scores how well the expected word explains the recording (CTC likelihood)
   and compares that with the other Choctaw words in the course. A word passes when it is
   among the best 8. A single letter is compared with the other letters of its own group
   (the 9 vowels, or the 15 consonants) and passes when it is among the best 4
   (`lib/speech/recognizer.dart`).

`assets/speech/phones.bin` is built by `export_model.py` (see the docstring there).
The weights are stored as int8 (11 MB). `make_fixture.py` writes the reference that
`test/speech_test.dart` checks the Dart port against.

## Test results (computer voice)

There are no openly licensed recordings of fluent Choctaw speakers to test with, so the
checker has been measured with a second computer voice standing in for the learner
(Piper Brazilian Portuguese "edresson", 16 kHz, saying the course texts), with
`CLIPS=<folder> flutter test tool/speech/eval_test.dart`. "Wrong one passes" replays each
clip as if the learner had been asked for every other text.

| Task | Right one passes | Wrong one passes |
| --- | --- | --- |
| Words (66 clips, 66 candidates, top 8) | 68% | 11% |
| Letters, old rule (all 24 letters, top 8) | 63% | 33% |
| Letters, current rule (own group, top 4) | 71% | 15% |

### Comparing with recordings

After the learner downloads the Choctaw Nation dictionary's recordings, each course word
that has one gets a reference: the recogniser's output for that recording, computed once
on the device (`lib/speech/references.dart`, MP3 decoded by `glint_audio_pure`). When the
target word and at least 15 other course words have one, the word is checked against those
words only, and the score adds how close the learner's recording is to each one's
reference (dynamic time warping over the sound-class probabilities; the two scores are
put on one scale and added). The pass rank shrinks in step with the candidate list.
It can be turned off in Lesson settings.

Stand-in test, with the bundled computer voice turned into MP3 references
(`REFS=<folder of .mp3>`) and the Portuguese voice as the learner:

| Words (66 clips, top 8) | Right one passes | Wrong one passes |
| --- | --- | --- |
| Without references | 68% | 11% |
| With references | 71% | 11% |

It has not been measured with real speakers on either side.

## Limits

- It has not been tested on fluent speakers or on learners. Treat its verdict as a guide.
- Single letters are hard to tell apart: about one wrong letter in seven still passes,
  usually one that sounds close.
- Nasal vowels, vowel length and pitch accent are not checked.
- To improve it properly, record fluent speakers saying the course words (even 20 to 30
  minutes helps), test with `eval_test.dart`, and fine-tune the recogniser on them.

## License

Allosaurus and its pretrained models are released under GPL-3.0. Shipping this model
inside the app means the app should also be distributed under GPL-3.0-compatible terms.
If that is a problem, remove `assets/speech/` and the checker falls back to self-checking.
