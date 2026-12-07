import 'dart:math' as math;
import 'dart:typed_data';

/// Acoustic features for the phone recognizer.
///
/// This reproduces the "mfcc_hires" front end the model was trained with:
/// 8 kHz audio, 25 ms Povey windows every 10 ms, 40 mel filters from 40 to 3800 Hz,
/// 40 cepstra with a lifter of 22, per-utterance mean/variance normalisation,
/// then three neighbouring frames stacked and every third frame kept (120 values, 30 ms apart).
class SpeechFeatures {
  static const sampleRate = 8000;
  static const _frameLen = 200;
  static const _frameStep = 80;
  static const _nfft = 256;
  static const _nfilt = 40;
  static const _ncep = 40;
  static const dim = _ncep * 3;

  static final Float64List _window = Float64List.fromList([
    for (var i = 0; i < _frameLen; i++)
      math.pow(0.5 - 0.5 * math.cos(2 * math.pi / (_frameLen - 1) * i), 0.85).toDouble(),
  ]);

  static double _hz2mel(double hz) => 1127 * math.log(1 + hz / 700.0);

  static final List<Float64List> _filters = () {
    const lowmel = 0.0;
    final low = _hz2mel(40), high = _hz2mel(3800);
    final delta = (high - low) / (_nfilt + 1);
    return [
      for (var j = 0; j < _nfilt; j++)
        () {
          final row = Float64List(_nfft ~/ 2 + 1);
          final l = low + j * delta, c = low + (j + 1) * delta, r = low + (j + 2) * delta;
          for (var i = 0; i < _nfft ~/ 2; i++) {
            final mel = _hz2mel(i * sampleRate / _nfft) + lowmel;
            if (mel > l && mel < r) row[i] = mel < c ? (mel - l) / (c - l) : (r - mel) / (r - c);
          }
          return row;
        }(),
    ];
  }();

  static final List<Float64List> _dct = [
    for (var k = 0; k < _ncep; k++)
      Float64List.fromList([
        for (var n = 0; n < _nfilt; n++)
          (k == 0 ? math.sqrt(1 / _nfilt) : math.sqrt(2 / _nfilt)) *
              math.cos(math.pi * k * (2 * n + 1) / (2 * _nfilt)) *
              (1 + 11 * math.sin(math.pi * k / 22)),
      ]),
  ];

  /// Downsamples 16-bit PCM to 8 kHz (low-pass windowed-sinc, then decimate).
  static Float64List resample(List<double> x, int fromRate) {
    if (fromRate == sampleRate) return Float64List.fromList(x);
    final ratio = fromRate / sampleRate;
    final cutoff = 0.5 / ratio * 0.95;
    const half = 32;
    final taps = Float64List(2 * half + 1);
    for (var i = -half; i <= half; i++) {
      final sinc = i == 0 ? 2 * cutoff : math.sin(2 * math.pi * cutoff * i) / (math.pi * i);
      final w = 0.54 + 0.46 * math.cos(math.pi * i / half);
      taps[i + half] = sinc * w;
    }
    final n = (x.length / ratio).floor();
    final out = Float64List(n);
    for (var j = 0; j < n; j++) {
      final center = j * ratio;
      final c = center.round();
      var s = 0.0;
      for (var i = -half; i <= half; i++) {
        final k = c + i;
        if (k >= 0 && k < x.length) s += x[k] * taps[i + half];
      }
      out[j] = s;
    }
    return out;
  }

  /// [samples] at 8 kHz on the 16-bit scale (about ±32767). Returns frames of [dim] values.
  static List<Float32List> compute(Float64List samples) {
    if (samples.length < _frameLen) return const [];
    final nframes = 1 + (samples.length - _frameLen) ~/ _frameStep;
    final cep = List.generate(nframes, (_) => Float64List(_ncep));
    final re = Float64List(_nfft), im = Float64List(_nfft);
    final frame = Float64List(_frameLen);
    final logmel = Float64List(_nfilt);
    for (var f = 0; f < nframes; f++) {
      final start = f * _frameStep;
      var mean = 0.0;
      for (var i = 0; i < _frameLen; i++) {
        frame[i] = samples[start + i];
        mean += frame[i];
      }
      mean /= _frameLen;
      for (var i = 0; i < _frameLen; i++) {
        frame[i] -= mean;
      }
      re.fillRange(0, _nfft, 0);
      im.fillRange(0, _nfft, 0);
      re[0] = (1 - 0.97) * frame[0] * _window[0];
      for (var i = 1; i < _frameLen; i++) {
        re[i] = (frame[i] - 0.97 * frame[i - 1]) * _window[i];
      }
      _fft(re, im);
      for (var j = 0; j < _nfilt; j++) {
        final row = _filters[j];
        var e = 0.0;
        for (var i = 0; i <= _nfft ~/ 2; i++) {
          if (row[i] != 0) e += row[i] * (re[i] * re[i] + im[i] * im[i]);
        }
        logmel[j] = math.log(e == 0 ? 2.220446049250313e-16 : e);
      }
      final c = cep[f];
      for (var k = 0; k < _ncep; k++) {
        final d = _dct[k];
        var s = 0.0;
        for (var n = 0; n < _nfilt; n++) {
          s += d[n] * logmel[n];
        }
        c[k] = s;
      }
    }
    // Per-utterance mean and variance normalisation.
    for (var k = 0; k < _ncep; k++) {
      var s = 0.0, s2 = 0.0;
      for (final c in cep) {
        s += c[k];
        s2 += c[k] * c[k];
      }
      final m = s / nframes;
      final sd = math.sqrt(math.max(s2 / nframes - m * m, 1e-12));
      for (final c in cep) {
        c[k] = (c[k] - m) / sd;
      }
    }
    // Stack previous, current and next frame (wrapping at the ends) and keep every third.
    final out = <Float32List>[];
    for (var t = 0; t < nframes; t += 3) {
      final v = Float32List(dim);
      final p = cep[(t - 1 + nframes) % nframes], c = cep[t], n = cep[(t + 1) % nframes];
      for (var k = 0; k < _ncep; k++) {
        v[k] = p[k];
        v[_ncep + k] = c[k];
        v[2 * _ncep + k] = n[k];
      }
      out.add(v);
    }
    return out;
  }

  static void _fft(Float64List re, Float64List im) {
    final n = re.length;
    for (var i = 1, j = 0; i < n; i++) {
      var bit = n >> 1;
      for (; j & bit != 0; bit >>= 1) {
        j ^= bit;
      }
      j ^= bit;
      if (i < j) {
        var t = re[i];
        re[i] = re[j];
        re[j] = t;
        t = im[i];
        im[i] = im[j];
        im[j] = t;
      }
    }
    for (var len = 2; len <= n; len <<= 1) {
      final ang = -2 * math.pi / len;
      final wr = math.cos(ang), wi = math.sin(ang);
      for (var i = 0; i < n; i += len) {
        var cr = 1.0, ci = 0.0;
        for (var k = 0; k < len ~/ 2; k++) {
          final ar = re[i + k + len ~/ 2] * cr - im[i + k + len ~/ 2] * ci;
          final ai = re[i + k + len ~/ 2] * ci + im[i + k + len ~/ 2] * cr;
          re[i + k + len ~/ 2] = re[i + k] - ar;
          im[i + k + len ~/ 2] = im[i + k] - ai;
          re[i + k] += ar;
          im[i + k] += ai;
          final ncr = cr * wr - ci * wi;
          ci = cr * wi + ci * wr;
          cr = ncr;
        }
      }
    }
  }
}
