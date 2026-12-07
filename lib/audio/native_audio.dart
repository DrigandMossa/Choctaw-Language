import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data' show BytesBuilder, ByteData, Uint8List;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../data/alphabet.dart';
import '../speech/recognizer.dart';
import '../speech/references.dart';
import 'dictionary.dart';

/// What the downloader is doing, for the progress bar.
class DownloadProgress {
  const DownloadProgress(this.message, [this.fraction]);
  final String message;
  final double? fraction;
}

/// A dictionary entry whose recording is saved on this device.
class SavedWord {
  const SavedWord(this.title, this.english, this.path);
  final String title, english, path;
}

/// Recordings by Choctaw speakers from the Choctaw Nation dictionary, downloaded on
/// request and kept on this device so that the app can play them offline.
///
/// Nothing here is bundled with the app: the learner downloads the recordings once,
/// while online, with the button in the Progress tab. The download asks the server
/// for one thing at a time with a pause in between, follows the site's robots.txt,
/// and picks up where it stopped if it is interrupted.
class NativeAudio extends ChangeNotifier {
  NativeAudio._();
  static final instance = NativeAudio._();

  /// Overridable for tests.
  static Future<Directory> Function() baseDir = getApplicationSupportDirectory;

  /// Loads the recogniser (overridable for tests).
  static Future<ByteData> Function() loadModel = () => rootBundle.load('assets/speech/phones.bin');

  /// Pause between requests (the site's Crawl-delay wins if it asks for longer).
  static Duration pause = const Duration(milliseconds: 400);

  Directory? _dir;
  List<Map<String, String>> _entries = [];
  Set<String> _lettersDone = {};
  bool _complete = false;
  List<SavedWord> _saved = [];
  Map<String, SavedWord> _byKey = {};
  Map<String, RefEmissions> _refs = {};
  String? downloadedOn;

  bool _busy = false;
  bool _cancel = false;
  DownloadProgress? progress;
  String? error;

  bool get busy => _busy;

  /// Number of recordings saved on this device.
  int get count => _saved.length;

  /// Every saved recording, in dictionary order.
  List<SavedWord> get saved => _saved;

  /// Whether every recording in the dictionary has been saved.
  bool get complete => _complete && _saved.length >= _entries.length;

  /// The saved recording for [text], if there is one.
  String? fileFor(String text) => _byKey[audioKey(text)]?.path;

  SavedWord? entryFor(String text) => _byKey[audioKey(text)];

  /// The speaking checker's view of the saved recordings of course words, by match key.
  Map<String, RefEmissions> get references => _refs;

  String _p(Directory d, String name) => '${d.path}${Platform.pathSeparator}$name';

  Future<Directory> _folder() async => _dir ??= Directory(_p(await baseDir(), 'native_audio'));

  /// Reads the list of saved recordings. Call once at start-up.
  Future<void> load() async {
    try {
      final d = await _folder();
      final f = File(_p(d, 'catalog.json'));
      if (f.existsSync()) {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        downloadedOn = j['downloaded'] as String?;
        _complete = j['complete'] == true;
        _lettersDone = {...(j['letters_done'] as List? ?? const []).cast<String>()};
        _entries = [for (final e in j['entries'] as List) (e as Map).cast<String, String>()];
      } else {
        _entries = [];
        _lettersDone = {};
        _complete = false;
      }
      _index(d);
      final r = File(_p(d, 'refs.bin'));
      _refs = r.existsSync() ? RefEmissions.parse(await r.readAsBytes()) : {};
    } catch (e) {
      debugPrint('NativeAudio: could not read saved recordings: $e');
    }
    notifyListeners();
  }

  void _index(Directory d) {
    _saved = [
      for (final e in _entries)
        if (File(_p(d, 'audio${Platform.pathSeparator}${e['file']}')).existsSync())
          SavedWord(e['title']!, e['english'] ?? '', _p(d, 'audio${Platform.pathSeparator}${e['file']}')),
    ];
    _byKey = {};
    for (final w in _saved) {
      for (final k in titleKeys(w.title)) {
        _byKey.putIfAbsent(k, () => w);
      }
    }
  }

  /// Bytes used by saved recordings.
  Future<int> sizeOnDisk() async {
    final d = await _folder();
    if (!d.existsSync()) return 0;
    var n = 0;
    for (final f in d.listSync(recursive: true).whereType<File>()) {
      n += f.lengthSync();
    }
    return n;
  }

  void cancel() => _cancel = true;

  /// Deletes every saved recording.
  Future<void> deleteAll() async {
    final d = await _folder();
    if (d.existsSync()) await d.delete(recursive: true);
    _entries = [];
    _lettersDone = {};
    _complete = false;
    _refs = {};
    downloadedOn = null;
    _index(d);
    notifyListeners();
  }

  void _set(DownloadProgress p) {
    progress = p;
    notifyListeners();
  }

  Future<void> _save(Directory d) async {
    downloadedOn = DateTime.now().toIso8601String().substring(0, 10);
    await File(_p(d, 'catalog.json')).writeAsString(
      jsonEncode({
        'downloaded': downloadedOn,
        'complete': _complete,
        'letters_done': _lettersDone.toList(),
        'entries': _entries,
      }),
      flush: true,
    );
  }

  /// Saves every recording in the dictionary. [courseTexts] are the Choctaw texts the
  /// app teaches: their recordings are also prepared for the speaking checker.
  Future<void> download(Iterable<String> courseTexts, {HttpClient? client}) async {
    if (_busy) return;
    _busy = true;
    _cancel = false;
    error = null;
    final http = client ?? HttpClient();
    http.connectionTimeout = const Duration(seconds: 20);
    try {
      final d = await _folder();
      await Directory(_p(d, 'audio')).create(recursive: true);
      var delay = pause;

      // 0. Follow the site's robots.txt.
      _set(const DownloadProgress('Checking the dictionary site…'));
      final robots = await _robots(http);
      if (robots != null) {
        if (robots.blocks('/word/?_sft_first_letter=a&sf_paged=2') || robots.blocks('/wp-content/uploads/a.mp3')) {
          throw const _Refused();
        }
        if (robots.crawlDelay != null && robots.crawlDelay! > delay) delay = robots.crawlDelay!;
      }

      // 1. The word list, letter by letter (kept, so an interrupted download resumes).
      final seen = {for (final e in _entries) e['url']};
      for (var li = 0; li < dictionaryLetters.length; li++) {
        final letter = dictionaryLetters[li];
        if (_lettersDone.contains(letter)) continue;
        for (var page = 1; page <= 80; page++) {
          if (_cancel) throw const _Cancelled();
          _set(DownloadProgress(
            'Reading the word list: "$letter", page $page (${_entries.length} words so far)',
            0.1 * li / dictionaryLetters.length,
          ));
          final cards = parseListing(await _get(http, listingUri(letter, page)));
          for (final c in cards) {
            if (seen.add(c.audioUrl)) {
              _entries.add({...c.toJson(), 'file': '${_fnv(c.audioUrl)}.mp3'});
            }
          }
          await Future<void>.delayed(delay);
          if (cards.length < pageSize) break;
        }
        _lettersDone.add(letter);
        await _save(d);
      }

      // 2. The recordings, one at a time. Files already saved are skipped.
      final missing = [
        for (final e in _entries)
          if (!File(_p(d, 'audio${Platform.pathSeparator}${e['file']}')).existsSync()) e,
      ];
      var failed = 0;
      for (var i = 0; i < missing.length; i++) {
        if (_cancel) throw const _Cancelled();
        final e = missing[i];
        final left = Duration(milliseconds: (missing.length - i) * (delay.inMilliseconds + 300));
        _set(DownloadProgress(
          'Saving recordings: ${i + 1} of ${missing.length} (about ${_mins(left)} left)',
          0.1 + 0.8 * i / missing.length,
        ));
        try {
          final bytes = await _getBytes(http, Uri.parse(e['url']!));
          if (bytes.length > 200) {
            final f = File(_p(d, 'audio${Platform.pathSeparator}${e['file']}.part'));
            await f.writeAsBytes(bytes, flush: true);
            await f.rename(f.path.substring(0, f.path.length - 5));
          }
        } on HttpException catch (x) {
          if (x.message.contains('403')) rethrow;
          failed++; // A missing file: skip it.
        }
        if (i % 25 == 24) {
          _index(d);
          await _save(d);
          notifyListeners();
        }
        await Future<void>.delayed(delay);
      }
      _complete = true;
      _index(d);
      await _save(d);

      // 3. Prepare the course words' recordings for the speaking checker.
      await _prepareReferences(d, courseTexts);

      progress = DownloadProgress(
        'Saved ${_saved.length} recordings.${failed > 0 ? ' $failed could not be downloaded.' : ''}',
        1,
      );
    } on _Cancelled {
      await _afterStop();
      progress = const DownloadProgress('Paused. Tap the button again to carry on where it stopped.');
    } on _Refused {
      await _afterStop();
      error = "The dictionary site's robots.txt asks programs not to download from it, so the app stopped.";
      progress = null;
    } catch (e) {
      await _afterStop();
      error = e is HttpException && e.message.contains('403')
          ? _explain(e)
          : '${_explain(e)} Tap the button again to carry on where it stopped.';
      progress = null;
    } finally {
      _busy = false;
      if (client == null) http.close(force: true);
      notifyListeners();
    }
  }

  /// Where to put audio files for [importFolder]: a "Chahta audio" folder in the
  /// learner's Documents on Windows, the app's own folder on Android.
  static Future<Directory> Function() importDir = () async {
    if (Platform.isWindows) {
      final home = Platform.environment['USERPROFILE'] ?? '';
      return Directory('$home\\Documents\\Chahta audio');
    }
    final ext = Platform.isAndroid ? await getExternalStorageDirectory() : null;
    return Directory('${(ext ?? await getApplicationDocumentsDirectory()).path}${Platform.pathSeparator}Chahta audio');
  };

  /// Adds the MP3 and WAV files in [importDir]. Each file is named after the Choctaw
  /// word or phrase it says ("halito.mp3", "chim achukma.wav"); "v" may stand for ʋ.
  /// Returns how many were added or updated.
  Future<int> importFolder(Iterable<String> courseTexts) async {
    if (_busy) return 0;
    _busy = true;
    error = null;
    var n = 0;
    try {
      final src = await importDir();
      if (!src.existsSync()) await src.create(recursive: true);
      final d = await _folder();
      await Directory(_p(d, 'audio')).create(recursive: true);
      final files = src.listSync().whereType<File>().where((f) => RegExp(r'\.(mp3|wav)$', caseSensitive: false).hasMatch(f.path));
      for (final f in files) {
        final name = f.uri.pathSegments.last;
        final dot = name.lastIndexOf('.');
        final title = Uri.decodeComponent(name.substring(0, dot)).replaceAll('_', ' ').trim();
        if (title.isEmpty) continue;
        final file = 'own-${_fnv(audioKey(title))}${name.substring(dot).toLowerCase()}';
        _set(DownloadProgress('Importing $name'));
        await f.copy(_p(d, 'audio${Platform.pathSeparator}$file'));
        _entries.removeWhere((e) => e['file'] == file);
        _entries.insert(0, {'title': title, 'english': '', 'url': 'file:$name', 'file': file});
        for (final k in titleKeys(title)) {
          _refs.remove(k);
        }
        n++;
      }
      _index(d);
      await _save(d);
      await _prepareReferences(d, courseTexts);
      progress = DownloadProgress(
        n == 0 ? 'No MP3 or WAV files found in ${src.path}.' : 'Imported $n recordings from ${src.path}.',
        1,
      );
    } catch (e) {
      error = 'The import stopped: $e';
      progress = null;
    } finally {
      _busy = false;
      notifyListeners();
    }
    return n;
  }

  Future<void> _afterStop() async {
    final d = await _folder();
    if (d.existsSync()) await _save(d);
    await load();
  }

  Future<void> _prepareReferences(Directory d, Iterable<String> courseTexts) async {
    final todo = <String, String>{}; // key → path
    for (final t in courseTexts) {
      if (splitLetters(t).length <= 1) continue;
      final k = audioKey(t);
      final w = _byKey[k];
      if (w != null && !_refs.containsKey(k)) todo[k] = w.path;
    }
    if (todo.isEmpty) return;
    final model = await loadModel();
    final keys = todo.keys.toList();
    for (var i = 0; i < keys.length; i += 8) {
      if (_cancel) throw const _Cancelled();
      _set(DownloadProgress(
        'Preparing the speaking checker: ${i + 1} of ${keys.length}',
        0.9 + 0.1 * i / keys.length,
      ));
      final batch = {for (final k in keys.skip(i).take(8)) k: await File(todo[k]!).readAsBytes()};
      final done = await Isolate.run(() => _refsFor(model, batch));
      _refs.addAll(done);
      await File(_p(d, 'refs.bin')).writeAsBytes(RefEmissions.encode(_refs), flush: true);
    }
  }

  static Map<String, RefEmissions> _refsFor(ByteData model, Map<String, Uint8List> files) => {
    for (final MapEntry(key: k, value: b) in files.entries) k: ?_ref(model, b),
  };

  static RefEmissions? _ref(ByteData model, Uint8List b) {
    try {
      if (b.length > 4 && String.fromCharCodes(b.sublist(0, 4)) == 'RIFF') {
        final em = ChoctawSpeech.emissionsOf(model, b);
        return em.isEmpty ? null : RefEmissions.fromLogProbs(em);
      }
      return RefEmissions.fromMp3(model, b);
    } catch (_) {
      return null;
    }
  }

  static String _mins(Duration d) => d.inMinutes < 1 ? 'under a minute' : '${d.inMinutes} min';

  /// The app says what it is. If the site turns it away, it stops: it does not pose as
  /// a web browser or try to get around the site's protection.
  static const _headers = {'User-Agent': 'ChahtaSteps/1.0 (Choctaw learning app; personal use)'};

  Future<_Robots?> _robots(HttpClient http) async {
    try {
      return _Robots.parse(await _get(http, Uri.https(dictionaryHost, '/robots.txt')));
    } on HttpException {
      return null; // No robots.txt: nothing is asked of us.
    }
  }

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
      await Future<void>.delayed(Duration(seconds: attempt * 5));
    }
  }

  Future<String> _get(HttpClient http, Uri uri) async => utf8.decode(await _getBytes(http, uri), allowMalformed: true);

  static String _explain(Object e) {
    if (e is SocketException || e is TimeoutException) {
      return 'Could not reach the Choctaw Nation dictionary. Check the internet connection.';
    }
    if (e is HttpException && e.message.contains('403')) {
      return 'The dictionary website does not allow downloads from apps (HTTP 403), so the app '
          'stopped. You can still add recordings you have saved yourself with "Import recordings".';
    }
    return 'The download stopped: $e.';
  }
}

/// The rules in robots.txt that apply to every program ("User-agent: *").
@visibleForTesting
bool robotsBlock(String robotsTxt, String path) => _Robots.parse(robotsTxt).blocks(path);

class _Robots {
  _Robots(this.disallow, this.allow, this.crawlDelay);
  final List<String> disallow, allow;
  final Duration? crawlDelay;

  static _Robots parse(String txt) {
    final disallow = <String>[], allow = <String>[];
    Duration? delay;
    var mine = false, inAgents = false;
    for (var line in const LineSplitter().convert(txt)) {
      line = line.split('#').first.trim();
      final i = line.indexOf(':');
      if (i < 0) continue;
      final field = line.substring(0, i).trim().toLowerCase(), value = line.substring(i + 1).trim();
      if (field == 'user-agent') {
        if (!inAgents) mine = false;
        inAgents = true;
        if (value == '*') mine = true;
        continue;
      }
      inAgents = false;
      if (!mine) continue;
      if (field == 'disallow' && value.isNotEmpty) disallow.add(value);
      if (field == 'allow' && value.isNotEmpty) allow.add(value);
      if (field == 'crawl-delay') {
        final s = double.tryParse(value);
        if (s != null) delay = Duration(milliseconds: (s.clamp(0, 10) * 1000).round());
      }
    }
    return _Robots(disallow, allow, delay);
  }

  bool blocks(String path) {
    bool matches(String rule) {
      final end = rule.endsWith(r'$');
      final body = (end ? rule.substring(0, rule.length - 1) : rule).split('*').map(RegExp.escape).join('.*');
      return RegExp('^$body${end ? r'$' : ''}').hasMatch(path);
    }

    int longest(List<String> rules) => rules.where(matches).fold(-1, (a, r) => r.length > a ? r.length : a);
    final d = longest(disallow);
    return d >= 0 && d >= longest(allow);
  }
}

/// A short stable name for a file.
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

class _Refused implements Exception {
  const _Refused();
}
