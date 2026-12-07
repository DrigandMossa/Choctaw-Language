import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import '../data/alphabet.dart';
import 'features.dart';
import 'phone_net.dart';
import 'references.dart';

/// How a recording compares with the expected Choctaw text.
class SpeechCheck {
  const SpeechCheck({
    required this.heard,
    required this.rank,
    required this.candidates,
    required this.tooQuiet,
    required this.passed,
  });

  /// What the recognizer thinks was said, as Choctaw sounds (e.g. "h-a-l-i-t-o").
  final String heard;

  /// 1 when the expected text was the best match among [candidates] other texts.
  final int rank;
  final int candidates;
  final bool tooQuiet;
  final bool passed;
}

/// Offline Choctaw pronunciation checker.
///
/// It runs a multilingual phone recognizer limited to Choctaw sounds, then
/// asks: of the target text and a list of other Choctaw texts, which one fits
/// the recording best? A recording passes when the target is among the best few.
class ChoctawSpeech {
  static ByteData? _model;

  /// The letters a single letter is compared with: the other vowels for a vowel, the
  /// other consonants for a consonant. Telling "a" from "b" is easy; the checker should
  /// be judged on the near misses.
  static List<String> letterRivals(String letter) {
    final vowel = vowelLetters.contains(letter);
    return [for (final l in alphabet) if (vowelLetters.contains(l.glyph) == vowel) l.glyph];
  }

  /// Sound classes for one Choctaw letter. Keep in step with tool/speech/export_model.py.
  static List<String> letterTokens(String letter) => switch (letter) {
    'ʋ' => ['v'],
    'a̱' => ['a'],
    'i̱' => ['e'],
    'o̱' || 'u̱' => ['o'],
    'lh' => ['hl'],
    _ => [letter],
  };

  /// Sound classes for Choctaw text. A doubled consonant (nn, kk) is one long sound.
  static List<String> textTokens(String text) {
    final out = <String>[];
    String? prev;
    for (final l in splitLetters(text)) {
      if (l == prev && !vowelLetters.contains(l)) continue;
      out.addAll(letterTokens(l));
      prev = l;
    }
    return out;
  }

  /// Checks the WAV file at [path] against [target]; [others] are plausible mix-ups.
  /// [refs] are reference recordings by text (native speakers). When the target and
  /// every candidate have one, the recording is also compared with them (see [rankOf]).
  static Future<SpeechCheck> check(
    String path,
    String target,
    List<String> others, {
    int passRank = 3,
    Map<String, RefEmissions>? refs,
  }) async {
    final model = _model ??= await rootBundle.load('assets/speech/phones.bin');
    final bytes = await File(path).readAsBytes();
    return Isolate.run(() => checkBytes(model, bytes, target, others, passRank: passRank, refs: refs));
  }

  static SpeechCheck checkBytes(
    ByteData model,
    Uint8List wav,
    String target,
    List<String> others, {
    int passRank = 3,
    Map<String, RefEmissions>? refs,
  }) {
    final (samples, rate) = readWav(wav);
    var peak = 0.0;
    for (final s in samples) {
      if (s.abs() > peak) peak = s.abs();
    }
    final cands = [target, ...others.where((o) => o != target).toSet()];
    if (peak < 300 || samples.length < rate * 0.2) {
      return SpeechCheck(heard: '', rank: cands.length, candidates: cands.length, tooQuiet: true, passed: false);
    }
    final net = PhoneNet.load(model);
    final em = net.emissions(SpeechFeatures.compute(SpeechFeatures.resample(samples, rate)));
    final rank = rankOf(em, net.tokens, cands, refs: refs);
    return SpeechCheck(
      heard: greedy(em, net.tokens).join('-'),
      rank: rank,
      candidates: cands.length,
      tooQuiet: false,
      passed: rank <= passRank,
    );
  }

  /// The recogniser's output for a WAV recording (for tools and tests).
  static List<Float64List> emissionsOf(ByteData model, Uint8List wav) {
    final (samples, rate) = readWav(wav);
    return PhoneNet.load(model).emissions(SpeechFeatures.compute(SpeechFeatures.resample(samples, rate)));
  }

  /// Where the first of [cands] ranks (1 = best) as the explanation of [em].
  ///
  /// The score is how well each candidate's sounds explain the recording (CTC). With
  /// [refs] for every candidate, it adds how close the recording is to each one's
  /// reference recording (dynamic time warping), both put on one scale (z-scores).
  static int rankOf(List<Float64List> em, List<String> tokens, List<String> cands, {Map<String, RefEmissions>? refs}) {
    var scores = [
      for (final c in cands) ctcLogProb(em, [for (final t in textTokens(c)) 1 + tokens.indexOf(t)]) / em.length,
    ];
    if (refs != null && cands.every(refs.containsKey)) {
      final a = _z(scores), b = _z([for (final c in cands) refs[c]!.distance(em)]);
      scores = [for (var i = 0; i < cands.length; i++) a[i] - b[i]];
    }
    return 1 + scores.skip(1).where((s) => s > scores[0]).length;
  }

  static List<double> _z(List<double> v) {
    final mean = v.reduce((a, b) => a + b) / v.length;
    var sd = 0.0;
    for (final x in v) {
      sd += (x - mean) * (x - mean);
    }
    sd = math.sqrt(sd / v.length) + 1e-9;
    return [for (final x in v) (x - mean) / sd];
  }

  /// Best-guess sound sequence (CTC greedy decoding).
  static List<String> greedy(List<Float64List> em, List<String> tokens) {
    final out = <String>[];
    var prev = -1;
    for (final e in em) {
      var best = 0;
      for (var i = 1; i < e.length; i++) {
        if (e[i] > e[best]) best = i;
      }
      if (best != prev && best != 0) out.add(tokens[best - 1] == 'v' ? 'ʋ' : tokens[best - 1]);
      prev = best;
    }
    return out;
  }

  /// log P(labels | audio) under CTC, with blank = 0.
  static double ctcLogProb(List<Float64List> em, List<int> labels) {
    if (em.isEmpty) return double.negativeInfinity;
    final ext = <int>[0];
    for (final l in labels) {
      ext
        ..add(l)
        ..add(0);
    }
    final s = ext.length;
    var a = Float64List(s)..fillRange(0, s, double.negativeInfinity);
    a[0] = em[0][0];
    if (s > 1) a[1] = em[0][ext[1]];
    for (var t = 1; t < em.length; t++) {
      final b = Float64List(s);
      for (var i = 0; i < s; i++) {
        var v = a[i];
        if (i >= 1) v = _lae(v, a[i - 1]);
        if (i >= 2 && ext[i] != 0 && ext[i] != ext[i - 2]) v = _lae(v, a[i - 2]);
        b[i] = v + em[t][ext[i]];
      }
      a = b;
    }
    return s > 1 ? _lae(a[s - 1], a[s - 2]) : a[0];
  }

  static double _lae(double x, double y) {
    if (x == double.negativeInfinity) return y;
    if (y == double.negativeInfinity) return x;
    final m = math.max(x, y);
    return m + math.log(math.exp(x - m) + math.exp(y - m));
  }

  /// Mono 16-bit PCM WAV → samples on the ±32767 scale and the sample rate.
  static (Float64List, int) readWav(Uint8List bytes) {
    final d = ByteData.sublistView(bytes);
    if (bytes.length < 44 || String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') {
      throw const FormatException('Not a WAV file');
    }
    var p = 12, rate = 16000, channels = 1, bits = 16;
    while (p + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(p, p + 4));
      var size = d.getUint32(p + 4, Endian.little);
      if (id == 'fmt ') {
        channels = d.getUint16(p + 10, Endian.little);
        rate = d.getUint32(p + 12, Endian.little);
        bits = d.getUint16(p + 22, Endian.little);
      } else if (id == 'data') {
        if (bits != 16) throw const FormatException('Only 16-bit WAV is supported');
        if (size == 0 || size == 0xFFFFFFFF || p + 8 + size > bytes.length) size = bytes.length - p - 8;
        final n = size ~/ (2 * channels);
        final out = Float64List(n);
        for (var i = 0; i < n; i++) {
          out[i] = d.getInt16(p + 8 + i * 2 * channels, Endian.little).toDouble();
        }
        return (out, rate);
      }
      p += 8 + size + (size & 1);
    }
    throw const FormatException('WAV has no audio data');
  }
}
