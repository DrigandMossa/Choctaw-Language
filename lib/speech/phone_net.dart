import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// A small int8-quantised copy of a multilingual phone recogniser
/// (5-layer bidirectional LSTM, 320 units each way), trimmed to the
/// phones Choctaw uses. See tool/speech/README.md for where it comes from.
class PhoneNet {
  PhoneNet._(this.tokens, this.tokenMembers, this._wi, this._wh, this._b, this._out, this._outBias);

  /// Choctaw sound classes the scorer uses (index 0 of [emissions] is "blank").
  final List<String> tokens;
  final List<List<int>> tokenMembers;
  final List<_Mat> _wi, _wh;
  final List<Float32List> _b;
  final _Mat _out;
  final Float32List _outBias;

  static PhoneNet load(ByteData data) {
    var p = 0;
    String magic = String.fromCharCodes([for (var i = 0; i < 4; i++) data.getUint8(i)]);
    if (magic != 'TSR1') throw const FormatException('Not a Chahta speech model');
    p = 4;
    final hlen = data.getUint32(p, Endian.little);
    p += 4;
    final header =
        jsonDecode(utf8.decode(data.buffer.asUint8List(data.offsetInBytes + p, hlen))) as Map<String, dynamic>;
    p += hlen;
    p = (p + 3) & ~3;
    _Mat read() {
      final rows = data.getUint32(p, Endian.little), cols = data.getUint32(p + 4, Endian.little);
      p += 8;
      final m = _Mat(rows, cols);
      final scales = Float32List(rows);
      for (var r = 0; r < rows; r++) {
        scales[r] = data.getFloat32(p, Endian.little);
        p += 4;
      }
      final q = data.buffer.asInt8List(data.offsetInBytes + p, rows * cols);
      p += (rows * cols + 3) & ~3;
      final f = m.data.buffer.asFloat32List();
      for (var r = 0; r < rows; r++) {
        final s = scales[r];
        final base = r * m.stride * 4;
        for (var c = 0; c < cols; c++) {
          f[base + c] = q[r * cols + c] * s;
        }
      }
      return m;
    }

    Float32List readVec() {
      final n = data.getUint32(p, Endian.little);
      p += 4;
      final v = Float32List(n);
      for (var i = 0; i < n; i++) {
        v[i] = data.getFloat32(p, Endian.little);
        p += 4;
      }
      return v;
    }

    final layers = header['layers'] as int;
    final wi = <_Mat>[], wh = <_Mat>[], b = <Float32List>[];
    for (var i = 0; i < layers * 2; i++) {
      wi.add(read());
      wh.add(read());
      b.add(readVec());
    }
    final out = read();
    final outBias = readVec();
    return PhoneNet._(
      (header['tokens'] as List).cast<String>(),
      [for (final m in header['members'] as List) (m as List).cast<int>()],
      wi,
      wh,
      b,
      out,
      outBias,
    );
  }

  /// Per frame log-probabilities: [blank, token 1, token 2, ...].
  List<Float64List> emissions(List<Float32List> feats) {
    if (feats.isEmpty) return const [];
    var x = feats;
    for (var l = 0; l < _wi.length ~/ 2; l++) {
      final f = _lstm(x, 2 * l, false), r = _lstm(x, 2 * l + 1, true);
      x = [
        for (var t = 0; t < x.length; t++)
          Float32List(f[t].length + r[t].length)
            ..setAll(0, f[t])
            ..setAll(f[t].length, r[t]),
      ];
    }
    final out = <Float64List>[];
    final z = Float64List(_out.rows);
    for (final h in x) {
      final y = _out.mul(h);
      var mx = -double.infinity;
      for (var i = 0; i < z.length; i++) {
        z[i] = y[i] + _outBias[i];
        if (z[i] > mx) mx = z[i];
      }
      var s = 0.0;
      for (var i = 0; i < z.length; i++) {
        s += math.exp(z[i] - mx);
      }
      final lse = mx + math.log(s);
      final e = Float64List(tokens.length + 1);
      e[0] = z[0] - lse;
      for (var k = 0; k < tokens.length; k++) {
        var m2 = -double.infinity;
        for (final i in tokenMembers[k]) {
          if (z[i] > m2) m2 = z[i];
        }
        var s2 = 0.0;
        for (final i in tokenMembers[k]) {
          s2 += math.exp(z[i] - m2);
        }
        e[k + 1] = m2 + math.log(s2) - lse;
      }
      out.add(e);
    }
    return out;
  }

  List<Float32List> _lstm(List<Float32List> x, int idx, bool reverse) {
    final wi = _wi[idx], wh = _wh[idx], b = _b[idx];
    final hsize = wh.cols;
    final out = List<Float32List>.filled(x.length, Float32List(0));
    var h = Float32List(hsize);
    final c = Float32List(hsize);
    for (var k = 0; k < x.length; k++) {
      final t = reverse ? x.length - 1 - k : k;
      final a = wi.mul(x[t]);
      final r = wh.mul(h);
      final nh = Float32List(hsize);
      for (var j = 0; j < hsize; j++) {
        final ig = _sig(a[j] + r[j] + b[j]);
        final fg = _sig(a[hsize + j] + r[hsize + j] + b[hsize + j]);
        final gg = _tanh(a[2 * hsize + j] + r[2 * hsize + j] + b[2 * hsize + j]);
        final og = _sig(a[3 * hsize + j] + r[3 * hsize + j] + b[3 * hsize + j]);
        c[j] = fg * c[j] + ig * gg;
        nh[j] = og * _tanh(c[j]);
      }
      h = nh;
      out[t] = nh;
    }
    return out;
  }

  static double _sig(double v) => 1 / (1 + math.exp(-v));
  static double _tanh(double v) {
    if (v > 20) return 1;
    if (v < -20) return -1;
    final e = math.exp(2 * v);
    return (e - 1) / (e + 1);
  }
}

class _Mat {
  _Mat(this.rows, this.cols) : stride = (cols + 3) >> 2, data = Float32x4List(rows * ((cols + 3) >> 2));
  final int rows, cols, stride;
  final Float32x4List data;

  Float32List mul(Float32List v) {
    final vv = Float32x4List(stride);
    final vf = vv.buffer.asFloat32List();
    vf.setRange(0, v.length, v);
    final out = Float32List(rows);
    for (var r = 0; r < rows; r++) {
      var acc = Float32x4.zero();
      final base = r * stride;
      for (var i = 0; i < stride; i++) {
        acc += data[base + i] * vv[i];
      }
      out[r] = acc.x + acc.y + acc.z + acc.w;
    }
    return out;
  }
}
