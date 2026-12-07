import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chahta_learn/speech/features.dart';
import 'package:chahta_learn/speech/phone_net.dart';
import 'package:chahta_learn/speech/recognizer.dart';

void main() {
  final wav = File('test/fixtures/halito_8k.wav').readAsBytesSync();
  final ref = jsonDecode(File('test/fixtures/halito_8k.json').readAsStringSync()) as Map<String, dynamic>;
  final model = ByteData.sublistView(File('assets/speech/phones.bin').readAsBytesSync());

  test('features match the Python front end', () {
    final (samples, rate) = ChoctawSpeech.readWav(wav);
    expect(rate, 8000);
    final f = SpeechFeatures.compute(samples);
    expect(f.length, ref['frames']);
    final want = (ref['feat0'] as List).cast<num>();
    for (var i = 0; i < want.length; i++) {
      expect(f[1][i], closeTo(want[i], 1e-2), reason: 'feature $i');
    }
  });

  test('quantised network gives the same sounds as the reference', () {
    final (samples, _) = ChoctawSpeech.readWav(wav);
    final net = PhoneNet.load(model);
    final em = net.emissions(SpeechFeatures.compute(samples));
    expect(ChoctawSpeech.greedy(em, net.tokens), (ref['greedy'] as List).cast<String>());
  });

  test('words split into sound classes', () {
    expect(ChoctawSpeech.textTokens('halito'), ['h', 'a', 'l', 'i', 't', 'o']);
    expect(ChoctawSpeech.textTokens('achʋffa'), ['a', 'ch', 'v', 'f', 'a'], reason: 'ff is one long sound');
    expect(ChoctawSpeech.textTokens('mi̱ko'), ['m', 'e', 'k', 'o']);
    expect(ChoctawSpeech.textTokens('tahlapi'), ['t', 'a', 'hl', 'a', 'p', 'i']);
  });

  test('a recording of halito matches halito better than other words', () {
    final r = ChoctawSpeech.checkBytes(model, wav, 'halito', ['yakoke', 'keyu', 'ofi', 'chukfi', 'ohoyo']);
    expect(r.tooQuiet, isFalse);
    expect(r.rank, 1);
    expect(r.passed, isTrue);
  });

  test('silence is reported as too quiet', () {
    final silent = Uint8List.fromList(wav)..fillRange(44, wav.length, 0);
    final r = ChoctawSpeech.checkBytes(model, silent, 'halito', ['yakoke']);
    expect(r.tooQuiet, isTrue);
    expect(r.passed, isFalse);
  });
}
