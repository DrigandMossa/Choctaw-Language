import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:material_ui/material_ui.dart';

import '../audio/native_audio.dart';
import '../data/audio_manifest.dart';
import '../theme.dart';
import 'windows_sound.dart';

/// Plays pronunciation clips.
///
/// A recording by a Choctaw speaker, downloaded from the Choctaw Nation dictionary
/// (see [NativeAudio]), wins. Otherwise the clip bundled in assets/audio plays: most
/// are an approximate computer voice (see tool/audio).
class Sound {
  Sound._();

  /// Turned off in widget tests, where there is no audio plugin.
  static bool enabled = true;

  /// Whether new cards play by themselves (wired to the learner's setting).
  static bool Function() autoplayEnabled = () => true;

  static AudioPlayer? _player;

  /// Plays [text] only if automatic playback is on.
  static Future<void> autoPlay(String text) => autoplayEnabled() ? play(text) : Future.value();

  /// Plays a file recorded on this device.
  static Future<void> playFile(String path) async {
    if (!enabled) return;
    if (Platform.isWindows && _playOnWindows(await File(path).readAsBytes(), path)) return;
    try {
      final p = _player ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      await p.stop();
      await p.play(DeviceFileSource(path));
      _report('$path: played with the media player');
    } catch (e) {
      _report('$path: media player failed: $e');
    }
  }

  /// What happened the last time a sound was played (shown by "Test sound").
  static String lastReport = 'No sound played yet.';

  static void _report(String s) {
    lastReport = s;
    debugPrint('Sound: $s');
  }

  /// Windows: try the built-in PlaySound from memory, then from a temp file.
  static bool _playOnWindows(Uint8List wav, String name) {
    final notes = <String>[];
    try {
      notes.add('${WindowsSound.outputDevices} audio output device(s)');
      if (WindowsSound.playBytes(wav)) {
        _report('$name: played with Windows PlaySound (${notes.join(', ')})');
        return true;
      }
      notes.add('PlaySound from memory returned false');
      if (WindowsSound.playViaFile(wav)) {
        _report('$name: played with Windows PlaySound from a file (${notes.join(', ')})');
        return true;
      }
      notes.add('PlaySound from file returned false');
    } catch (e) {
      notes.add('PlaySound error: $e');
    }
    _report('$name: ${notes.join('; ')}');
    return false;
  }

  static bool has(String text) => audioClips.containsKey(text.trim()) || isNative(text);

  /// Whether [text] has a downloaded recording by a Choctaw speaker.
  static bool isNative(String text) => enabled && NativeAudio.instance.fileFor(text) != null;

  static bool isReal(String text) => isNative(text) || (audioClips[text.trim()]?.$2 ?? false);

  /// Plays a downloaded MP3 recording. Returns false if nothing could play it.
  static Future<bool> _playNative(String path) async {
    if (Platform.isWindows) {
      try {
        if (WindowsSound.playMp3(path)) {
          _report('$path: played with Windows MCI');
          return true;
        }
      } catch (e) {
        _report('$path: Windows MCI error: $e');
      }
    }
    try {
      final p = _player ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      await p.stop();
      await p.play(DeviceFileSource(path));
      _report('$path: played with the media player');
      return true;
    } catch (e) {
      _report('$path: media player failed: $e');
      return false;
    }
  }

  /// Every clip requested, in order (for tests: sound must only play when asked for).
  static final List<String> played = [];

  static Future<void> play(String text) async {
    played.add(text.trim());
    if (!enabled) return;
    final native = NativeAudio.instance.fileFor(text);
    if (native != null && await _playNative(native)) return;
    final clip = audioClips[text.trim()];
    if (clip == null) return;
    if (Platform.isWindows) {
      try {
        final data = await rootBundle.load('assets/${clip.$1}');
        if (_playOnWindows(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), clip.$1)) return;
      } catch (e) {
        _report('${clip.$1}: could not load the sound file: $e');
      }
    }
    try {
      final p = _player ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      await p.stop();
      await p.play(AssetSource(clip.$1));
      _report('${clip.$1}: played with the media player (${lastReport.split(': ').skip(1).join(': ')})');
    } catch (e) {
      _report('${clip.$1}: nothing worked. $lastReport; media player failed: $e');
    }
  }
}

/// A round speaker button that says [text] aloud. Renders nothing if there is
/// no clip for [text].
class SpeakButton extends StatelessWidget {
  const SpeakButton(this.text, {super.key, this.size = 28, this.filled = false, this.compact = false});

  final String text;
  final double size;
  final bool filled;

  /// Small, padding-free version for tight spots such as tiles.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (!Sound.has(text)) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final real = Sound.isReal(text);
    final icon = Icon(Icons.volume_up_rounded, size: size);
    return Tooltip(
      message: Sound.isNative(text)
          ? 'Listen (Choctaw speaker, Choctaw Nation dictionary)'
          : real
          ? 'Listen'
          : 'Listen (computer voice, approximate)',
      child: filled
          ? IconButton.filled(
              onPressed: () => Sound.play(text),
              icon: icon,
              style: IconButton.styleFrom(backgroundColor: scheme.secondary, foregroundColor: scheme.onSecondary),
            )
          : IconButton(
              onPressed: () => Sound.play(text),
              icon: icon,
              color: scheme.secondary,
              padding: compact ? EdgeInsets.zero : null,
              visualDensity: compact ? VisualDensity.compact : null,
              constraints: compact ? BoxConstraints.tight(Size.square(size + 8)) : null,
            ),
    );
  }
}

/// Choctaw words and phrases with a clip that can appear inside English sentences,
/// longest first so that "chim achukma" wins over "achukma". Single letters are left
/// out: "a" and "i" are English words too.
final List<String> _inlineKeys = [
  for (final k in audioClips.keys)
    if (k.runes.length > 2 && !k.contains(RegExp(r'[?.]'))) k,
]..sort((a, b) => b.length.compareTo(a.length));

bool _isLetter(String c) => RegExp(r'[\p{L}\p{M}]', unicode: true).hasMatch(c);

/// The Choctaw words and phrases in [text] that have a clip, in order, without repeats.
List<String> choctawRuns(String text) {
  final lower = text.toLowerCase();
  final taken = List<bool>.filled(text.length, false);
  final found = <(int, String)>[];
  for (final k in _inlineKeys) {
    final needle = k.toLowerCase();
    var from = 0;
    while (true) {
      final i = lower.indexOf(needle, from);
      if (i < 0) break;
      from = i + 1;
      final end = i + needle.length;
      final before = i == 0 ? '' : text[i - 1];
      final after = end >= text.length ? '' : text[end];
      if ((before.isNotEmpty && _isLetter(before)) || (after.isNotEmpty && _isLetter(after))) continue;
      if (taken.sublist(i, end).any((t) => t)) continue;
      taken.fillRange(i, end, true);
      found.add((i, k));
    }
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  return {for (final f in found) f.$2}.toList();
}

/// A row of small "listen" chips, one for each Choctaw word or phrase found in [text].
/// Used under paragraphs that mention Choctaw words inline.
class ListenChips extends StatelessWidget {
  const ListenChips(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final runs = choctawRuns(text);
    if (runs.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final r in runs)
            ActionChip(
              avatar: Icon(Icons.volume_up_rounded, size: 18, color: scheme.secondary),
              label: Text(r, style: const TextStyle(fontFamily: choctawFont, fontSize: 16)),
              tooltip: 'Listen',
              onPressed: () => Sound.play(r),
            ),
        ],
      ),
    );
  }
}
