// ignore_for_file: avoid_print
// Measures the pronunciation checker on a folder of clips of the course texts:
//   CLIPS=<folder> [REFS=<folder of .mp3>] flutter test tool/speech/eval_test.dart
// Clips are named like assets/audio (see lib/data/audio_manifest.dart). Use clips made
// by a different voice than the bundled one, since the bundled clips are the references.
// For each clip it reports how often the right text passes, and how often a wrong text
// would pass (the clip compared as if the learner had been asked for another text), for
// the old letter rule (all letters, pass = top 8) and the current one (the letter's own
// group of vowels or consonants, pass = top 4).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chahta_learn/data/alphabet.dart';
import 'package:chahta_learn/data/audio_manifest.dart';
import 'package:chahta_learn/data/vocab.dart';
import 'package:chahta_learn/speech/phone_net.dart';
import 'package:chahta_learn/speech/recognizer.dart';
import 'package:chahta_learn/speech/references.dart';

void main() {
  test('rank clips', () {
    final dir = Platform.environment['CLIPS'] ?? 'assets/audio';
    final model = ByteData.sublistView(File('assets/speech/phones.bin').readAsBytesSync());
    final words = {for (final w in allWords) w.choctaw, for (final l in alphabet) ?l.example}.toList();
    final letters = [for (final l in alphabet) l.glyph];
    final tokens = PhoneNet.load(model).tokens;
    final cache = <String, List<Float64List>>{};

    final refsDir = Platform.environment['REFS'];
    final refs = <String, RefEmissions>{};
    if (refsDir != null) {
      for (final t in words) {
        final clip = audioClips[t];
        final f = File('$refsDir/${clip?.$1.split('/').last.replaceAll('.wav', '.mp3')}');
        if (clip != null && f.existsSync()) {
          final r = RefEmissions.fromMp3(model, f.readAsBytesSync());
          if (r != null) refs[t] = r;
        }
      }
    }

    void run(String name, List<String> items, List<String> Function(String) others, int pass, [Map<String, RefEmissions>? refs]) {
      final ok = <bool>[], wrong = <bool>[];
      for (final said in items) {
        final clip = audioClips[said];
        if (clip == null) continue;
        final f = File('$dir/${clip.$1.split('/').last}');
        if (!f.existsSync()) continue;
        final em = cache[f.path] ??= ChoctawSpeech.emissionsOf(model, f.readAsBytesSync());
        bool passes(String asked, List<String> list) =>
            ChoctawSpeech.rankOf(em, tokens, [asked, ...list.where((x) => x != asked)], refs: refs) <= pass;
        // Asked for [said]: should pass.
        ok.add(passes(said, others(said)));
        // Asked for something else: should fail. Rivals outside the candidate list never pass.
        for (final asked in items) {
          if (asked == said) continue;
          final list = others(asked);
          if (!list.contains(said)) {
            wrong.add(false);
            continue;
          }
          wrong.add(passes(asked, list));
        }
      }
      String pct(List<bool> v) => '${(100 * v.where((x) => x).length / v.length).round()}%';
      print('$name: right one passes ${pct(ok)}, wrong one passes ${pct(wrong)} (${ok.length} clips)');
    }

    run('words (against all words, pass = top 8)', words, (_) => words, 8);
    if (refs.isNotEmpty) {
      final withRefs = [for (final w in words) if (refs.containsKey(w)) w];
      run('words compared with REFS recordings (${withRefs.length} words, pass = top 8)', withRefs, (_) => withRefs, 8, refs);
      run('same words without them', withRefs, (_) => withRefs, 8);
    }
    run('letters, old rule (against all 24 letters, pass = top 8)', letters, (_) => letters, 8);
    run('letters, new rule (against its own group, pass = top 4)', letters, ChoctawSpeech.letterRivals, 4);
  }, timeout: const Timeout(Duration(minutes: 60)));
}
