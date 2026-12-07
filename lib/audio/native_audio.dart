import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../data/alphabet.dart';
import 'dictionary.dart';

/// What the downloader is doing, for the progress bar.
class DownloadProgress {
  const DownloadProgress(this.message, [this.fraction]);
  final String message;
  final double? fraction;
}

/// Recordings by Choctaw speakers from the Choctaw Nation dictionary, downloaded on
/// request and kept on this device so that the app can play them offline.
///
/// Nothing here is bundled with the app: the learner downloads the recordings once,
/// while online, with the button in the Progress tab.
class NativeAudio extends ChangeNotifier {
  NativeAudio._();
  static final instance = NativeAudio._();

  /// Overridable for tests.
  static Future<Directory> Function() baseDir = getApplicationSupportDirectory;

  Directory? _dir;
  Map<String, Map<String, String>> _clips = {};
  String? downloadedOn;

  bool _busy = false;
  bool _cancel = false;
  DownloadProgress? progress;
  String? error;

  bool get busy => _busy;
  int get count => _clips.length;

  /// The saved recording for [text], if there is one.
  String? fileFor(String text) {
    final c = _clips[audioKey(text)];
    final d = _dir;
    if (c == null || d == null) return null;
    return '${d.path}${Platform.pathSeparator}${c['file']}';
  }

  /// The dictionary headword and meaning a recording was saved from.
  Map<String, String>? entryFor(String text) => _clips[audioKey(text)];

  Future<Directory> _folder() async =>
      _dir ??= Directory('${(await baseDir()).path}${Platform.pathSeparator}native_audio');

  File _index(Directory d) => File('${d.path}${Platform.pathSeparator}index.json');

  /// Reads the list of saved recordings. Call once at start-up.
  Future<void> load() async {
    try {
      final d = await _folder();
      final f = _index(d);
      if (!f.existsSync()) return;
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      downloadedOn = j['downloaded'] as String?;
      _clips = {
        for (final e in (j['clips'] as Map<String, dynamic>).entries)
          if (File('${d.path}${Platform.pathSeparator}${(e.value as Map)['file']}').existsSync())
            e.key: (e.value as Map).cast<String, String>(),
      };
      notifyListeners();
    } catch (e) {
      debugPrint('NativeAudio: could not read saved recordings: $e');
    }
  }

  /// Bytes used by saved recordings.
  Future<int> sizeOnDisk() async {
    final d = await _folder();
    if (!d.existsSync()) return 0;
    var n = 0;
    for (final f in d.listSync().whereType<File>()) {
      n += f.lengthSync();
    }
    return n;
  }

  void cancel() => _cancel = true;

  /// Deletes every saved recording.
  Future<void> deleteAll() async {
    final d = await _folder();
    if (d.existsSync()) await d.delete(recursive: true);
    _clips = {};
    downloadedOn = null;
    notifyListeners();
  }

  void _set(DownloadProgress p) {
    progress = p;
    notifyListeners();
  }

  /// Finds the course's words in the dictionary and saves their recordings.
  /// [texts] are the Choctaw texts the app can say. Single letters are skipped: the
  /// dictionary has words, not letter sounds.
  Future<void> download(Iterable<String> texts, {HttpClient? client}) async {
    if (_busy) return;
    _busy = true;
    _cancel = false;
    error = null;
    final http = client ?? HttpClient();
    http.connectionTimeout = const Duration(seconds: 20);
    try {
      final wanted = <String, String>{}; // key → text
      for (final t in texts) {
        if (splitLetters(t).length <= 1) continue;
        wanted.putIfAbsent(audioKey(t), () => t);
      }
      // 1. Read the word list for every letter a course word starts with.
      final letters = [for (final l in dictionaryLetters) if (wanted.keys.any((k) => listingLetter(k) == l)) l];
      final found = <String, DictEntry>{};
      for (var li = 0; li < letters.length; li++) {
        final letter = letters[li];
        for (var page = 1; page <= 80; page++) {
          if (_cancel) throw const _Cancelled();
          _set(DownloadProgress(
            'Reading the dictionary: words starting with "$letter", page $page',
            0.6 * li / letters.length,
          ));
          final html = await _get(http, listingUri(letter, page));
          final cards = parseListing(html);
          for (final c in cards) {
            for (final k in titleKeys(c.title)) {
              if (wanted.containsKey(k)) found.putIfAbsent(k, () => c);
            }
          }
          if (cards.length < pageSize) break;
        }
      }
      // 2. Save the recordings.
      final d = await _folder();
      await d.create(recursive: true);
      final clips = Map.of(_clips);
      var i = 0;
      for (final MapEntry(key: k, value: e) in found.entries) {
        if (_cancel) throw const _Cancelled();
        i++;
        _set(DownloadProgress('Saving recordings: $i of ${found.length}', 0.6 + 0.4 * i / found.length));
        final name = 'w${_fnv(k)}.mp3';
        final f = File('${d.path}${Platform.pathSeparator}$name');
        if (!(clips[k]?['url'] == e.audioUrl && f.existsSync())) {
          final bytes = await _getBytes(http, Uri.parse(e.audioUrl));
          if (bytes.length < 200) continue;
          await f.writeAsBytes(bytes, flush: true);
        }
        clips[k] = {'file': name, 'text': wanted[k]!, ...e.toJson()};
        // Save as we go, so that a cancelled download keeps what it got.
        if (i % 10 == 0) await _save(d, clips);
      }
      await _save(d, clips);
      _clips = clips;
      progress = DownloadProgress(
        found.isEmpty ? 'No course words were found in the dictionary.' : 'Saved ${found.length} recordings.',
        1,
      );
    } on _Cancelled {
      await load();
      progress = const DownloadProgress('Stopped. Recordings saved so far are kept.');
    } catch (e) {
      await load();
      error = _explain(e);
      progress = null;
    } finally {
      _busy = false;
      if (client == null) http.close(force: true);
      notifyListeners();
    }
  }

  Future<void> _save(Directory d, Map<String, Map<String, String>> clips) async {
    downloadedOn = DateTime.now().toIso8601String().substring(0, 10);
    await _index(d).writeAsString(jsonEncode({'downloaded': downloadedOn, 'clips': clips}), flush: true);
  }

  static const _headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9',
  };

  Future<List<int>> _getBytes(HttpClient http, Uri uri) async {
    for (var attempt = 1;; attempt++) {
      try {
        final req = await http.getUrl(uri);
        _headers.forEach(req.headers.set);
        final res = await req.close().timeout(const Duration(seconds: 30));
        if (res.statusCode != 200) {
          await res.drain<void>();
          throw HttpException('HTTP ${res.statusCode}', uri: uri);
        }
        final b = BytesBuilder(copy: false);
        await for (final chunk in res.timeout(const Duration(seconds: 30))) {
          b.add(chunk);
        }
        return b.takeBytes();
      } on HttpException catch (e) {
        if (attempt >= 3 || e.message.contains('403') || e.message.contains('404')) rethrow;
      } on SocketException {
        if (attempt >= 3) rethrow;
      } on TimeoutException {
        if (attempt >= 3) rethrow;
      }
      await Future<void>.delayed(Duration(seconds: attempt * 2));
    }
  }

  Future<String> _get(HttpClient http, Uri uri) async => utf8.decode(await _getBytes(http, uri), allowMalformed: true);

  static String _explain(Object e) {
    if (e is SocketException || e is TimeoutException) {
      return 'Could not reach the Choctaw Nation dictionary. Check the internet connection and try again.';
    }
    if (e is HttpException && e.message.contains('403')) {
      return 'The dictionary website refused the download (HTTP 403). Try again later.';
    }
    return 'The download stopped: $e';
  }
}

/// A short stable name for a word's file.
String _fnv(String s) {
  var h = 0x811c9dc5;
  for (final b in utf8.encode(s)) {
    h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

class _Cancelled implements Exception {
  const _Cancelled();
}
