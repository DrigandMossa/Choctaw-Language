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
   and compares that with the other Choctaw words in the course (or the other letters, for
   a single letter). The recording passes when the expected text is among the best 8
   (`lib/speech/recognizer.dart`).

`assets/speech/phones.bin` is built by `export_model.py` (see the docstring there).
The weights are stored as int8 (11 MB). `make_fixture.py` writes the reference that
`test/speech_test.dart` checks the Dart port against.

## Test results (computer voice)

There are no openly licensed recordings of fluent Choctaw speakers to test with, so the
checker has only been measured on the app's own computer voice (Piper "lessac", 16 kHz),
with `CLIPS=<folder> flutter test tool/speech/eval_test.dart`:

| Task | Correct item ranked first | Correct accepted (pass = top 8) |
| --- | --- | --- |
| Words (66 clips, 66 candidates) | 44% | 92% |
| Single letters (24 clips, 24 candidates) | 21% | 58% |

A Brazilian Portuguese voice (Piper "edresson") scored lower on words (27% first, 68%
accepted), so the app uses "lessac".

## Limits

- It has not been tested on fluent speakers or on learners. Treat its verdict as a guide.
- Single letters are hard to tell apart and the pass rule for them is loose: about a third
  of wrong letters would also pass.
- Nasal vowels, vowel length and pitch accent are not checked.
- To improve it properly, record fluent speakers saying the course words (even 20 to 30
  minutes helps), test with `eval_test.dart`, and fine-tune the recogniser on them.

## License

Allosaurus and its pretrained models are released under GPL-3.0. Shipping this model
inside the app means the app should also be distributed under GPL-3.0-compatible terms.
If that is a problem, remove `assets/speech/` and the checker falls back to self-checking.
