import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:glint_audio_pure/glint_audio_pure.dart';

import 'features.dart';
import 'phone_net.dart';

/// The recogniser's view of a reference recording: for every 30 ms frame, the square
/// root of each sound-class probability (blank first), stored as 0 to 255.
class RefEmissions {
  RefEmissions(this.frames, this.classes, this.data);

  final int frames, classes;
  final Uint8List data;

  factory RefEmissions.fromLogProbs(List<Float64List> em) {
    final c = em.isEmpty ? 0 : em[0].length;
    final d = Uint8List(em.length * c);
    for (var t = 0; t < em.length; t++) {
      for (var k = 0; k < c; k++) {
        d[t * c + k] = (255 * math.exp(em[t][k] / 2)).round().clamp(0, 255);
      }
    }
    return RefEmissions(em.length, c, d);
  }

  /// Runs the recogniser on an MP3 recording. Null if it cannot be decoded.
  static RefEmissions? fromMp3(ByteData model, Uint8List mp3) {
    final pcm = mp3Decode(mp3);
    if (pcm.samples.isEmpty || pcm.channels < 1) return null;
    final n = pcm.samples.length ~/ pcm.channels;
    final mono = Float64List(n);
    for (var i = 0; i < n; i++) {
      var s = 0.0;
      for (var c = 0; c < pcm.channels; c++) {
        s += pcm.samples[i * pcm.channels + c];
      }
      mono[i] = 32767 * s / pcm.channels;
    }
    final net = PhoneNet.load(model);
    final em = net.emissions(SpeechFeatures.compute(SpeechFeatures.resample(mono, pcm.sampleRate)));
    return em.isEmpty ? null : RefEmissions.fromLogProbs(em);
  }

  /// File format (little endian): 'CRF1', u32 count, then per entry: u16 key length,
  /// UTF-8 key, u16 frames, u8 classes, frames*classes bytes.
  static Uint8List encode(Map<String, RefEmissions> refs) {
    final b = BytesBuilder();
    final head = ByteData(8)
      ..setUint8(0, 0x43)
      ..setUint8(1, 0x52)
      ..setUint8(2, 0x46)
      ..setUint8(3, 0x31)
      ..setUint32(4, refs.length, Endian.little);
    b.add(head.buffer.asUint8List());
    for (final MapEntry(key: k, value: r) in refs.entries) {
      final kb = utf8.encode(k);
      final h = ByteData(2)..setUint16(0, kb.length, Endian.little);
      b
        ..add(h.buffer.asUint8List())
        ..add(kb);
      final f = ByteData(3)
        ..setUint16(0, r.frames, Endian.little)
        ..setUint8(2, r.classes);
      b
        ..add(f.buffer.asUint8List())
        ..add(r.data);
    }
    return b.takeBytes();
  }

  static Map<String, RefEmissions> parse(Uint8List b) {
    final d = ByteData.sublistView(b);
    if (b.length < 8 || String.fromCharCodes(b.sublist(0, 4)) != 'CRF1') {
      throw const FormatException('Not a reference file');
    }
    final n = d.getUint32(4, Endian.little);
    var p = 8;
    final out = <String, RefEmissions>{};
    for (var i = 0; i < n; i++) {
      final kl = d.getUint16(p, Endian.little);
      final key = utf8.decode(b.sublist(p + 2, p + 2 + kl));
      p += 2 + kl;
      final frames = d.getUint16(p, Endian.little), classes = b[p + 2];
      p += 3;
      out[key] = RefEmissions(frames, classes, Uint8List.fromList(b.sublist(p, p + frames * classes)));
      p += frames * classes;
    }
    return out;
  }

  /// How different a recording (log-probabilities from PhoneNet.emissions) sounds from
  /// this reference: dynamic time warping with a Bhattacharyya frame cost, divided by
  /// the two lengths. 0 = identical.
  double distance(List<Float64List> em) {
    final n = em.length, m = frames;
    if (n == 0 || m == 0) return 1;
    final c = math.min(classes, em[0].length);
    final sq = [
      for (final e in em) Float64List.fromList([for (var k = 0; k < c; k++) math.exp(e[k] / 2)]),
    ];
    var prev = Float64List(m + 1)..fillRange(0, m + 1, double.infinity);
    prev[0] = 0;
    for (var i = 1; i <= n; i++) {
      final cur = Float64List(m + 1)..[0] = double.infinity;
      final x = sq[i - 1];
      for (var j = 1; j <= m; j++) {
        var dot = 0.0;
        final o = (j - 1) * classes;
        for (var k = 0; k < c; k++) {
          dot += x[k] * data[o + k];
        }
        cur[j] = 1 - dot / 255 + math.min(prev[j], math.min(cur[j - 1], prev[j - 1]));
      }
      prev = cur;
    }
    return prev[m] / (n + m);
  }
}
