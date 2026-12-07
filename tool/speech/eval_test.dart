// ignore_for_file: avoid_print
// Measures the pronunciation checker on a folder of clips:
//   CLIPS=assets/audio flutter test tool/speech/eval_test.dart
// For every word and letter clip it ranks the expected text among the texts the app
// compares against, and prints how often the right one comes first or within the pass rank.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chahta_learn/data/alphabet.dart';
import 'package:chahta_learn/data/audio_manifest.dart';
import 'package:chahta_learn/data/vocab.dart';
import 'package:chahta_learn/speech/recognizer.dart';

void main() {
  test('rank clips', () {
    final dir = Platform.environment['CLIPS'] ?? 'assets/audio';
    final model = ByteData.sublistView(File('assets/speech/phones.bin').readAsBytesSync());
    final words = {for (final w in allWords) w.choctaw, for (final l in alphabet) ?l.example}.toList();
    final letters = [for (final l in alphabet) l.glyph];
    for (final (name, items, others) in [('words', words, words), ('letters', letters, letters)]) {
      final ranks = <int>[];
      for (final t in items) {
        final clip = audioClips[t];
        if (clip == null) continue;
        final f = File('$dir/${clip.$1.split('/').last}');
        if (!f.existsSync()) continue;
        final r = ChoctawSpeech.checkBytes(model, f.readAsBytesSync(), t, others, passRank: 1);
        ranks.add(r.rank);
        if (r.rank > 8) print('  $t ranked ${r.rank}, heard ${r.heard}');
      }
      String pct(int k) => '${(100 * ranks.where((r) => r <= k).length / ranks.length).round()}%';
      print('$name (${ranks.length} clips, ${others.length} candidates): top1 ${pct(1)}, top3 ${pct(3)}, top6 ${pct(6)}, top8 ${pct(8)}');
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
