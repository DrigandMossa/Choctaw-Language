import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chahta_learn/audio/dictionary.dart';
import 'package:chahta_learn/audio/native_audio.dart';
import 'package:chahta_learn/speech/recognizer.dart';
import 'package:chahta_learn/widgets/hear_online.dart';
import 'package:chahta_learn/speech/references.dart';

const _audioAfter = '''
<div class="results"><article class="word">
<h2 class='termTitle'>hʋbina<span class='part-of-language'> (v)</span></h2>
<div class="partOfDefinition"><p>to receive a gift &amp; keep it</p></div>
<button class="audiobutton" value="https://dictionary.choctawnation.com/wp-content/uploads/2022/08/hvbinah-cho01051.mp3">Play</button>
</article><article class="word">
<h2 class="termTitle">a<u>ba</u>, <u>a</u>ba</h2>
<div class="partOfDefinition"><p>up, above</p></div>
<button value='https://dictionary.choctawnation.com/wp-content/uploads/2022/08/aba.mp3' class='audiobutton'></button>
</article><article class="word">
<h2 class="termTitle">no audio</h2><div class="partOfDefinition"><p>x</p></div>
</article></div>''';

const _audioBefore = '''
<article><button class="audiobutton" value="https://x.org/a/one.mp3"></button>
<h2 class="termTitle">chim achukma</h2><div class="partOfDefinition"><p>you are well</p></div></article>
<article><button class="audiobutton" value="https://x.org/a/two.mp3"></button>
<h2 class="termTitle">halito</h2><div class="partOfDefinition"><p>hello</p></div></article>''';

void main() {
  _more();
  test('reads cards with the audio after the title', () {
    final e = parseListing(_audioAfter);
    expect(e.map((x) => x.title), ['hʋbina', 'aba̱, a̱ba']);
    expect(e[0].english, 'to receive a gift & keep it');
    expect(e[0].audioUrl, endsWith('hvbinah-cho01051.mp3'));
    expect(e[1].audioUrl, endsWith('/aba.mp3'));
  });

  test('reads cards with the audio before the title', () {
    final e = parseListing(_audioBefore);
    expect([for (final x in e) (x.title, x.audioUrl)], [
      ('chim achukma', 'https://x.org/a/one.mp3'),
      ('halito', 'https://x.org/a/two.mp3'),
    ]);
  });

  test('matching keys', () {
    expect(audioKey('Hvbina'), audioKey('hʋbina'));
    expect(audioKey('ą'), 'a̱');
    expect(audioKey('Chim achukma?'), 'chim achukma');
    expect(audioKey('lhafa'), audioKey('hlafa'));
    expect(titleKeys('aba̱, a̱ba (adv)'), ['aba̱', 'a̱ba']);
    expect(listingLetter(audioKey('vlla')), 'ʋ');
    expect(listingLetter('chukka'), 'c');
    expect(listingUri('h', 2).toString(),
        'https://dictionary.choctawnation.com/word/?_sft_first_letter=h&sf_paged=2');
  });

  test('a recording is closer to its own reference than to another word', () {
    final model = ByteData.sublistView(File('assets/speech/phones.bin').readAsBytesSync());
    final ref = RefEmissions.fromMp3(model, File('test/fixtures/halito.mp3').readAsBytesSync())!;
    expect(ref.frames, greaterThan(20));
    final again = RefEmissions.parse(RefEmissions.encode({'halito': ref}))['halito']!;
    expect(again.data, ref.data);
    final same = ChoctawSpeech.emissionsOf(model, File('assets/audio/halito.wav').readAsBytesSync());
    final other = ChoctawSpeech.emissionsOf(model, File('assets/audio/yakoke.wav').readAsBytesSync());
    expect(ref.distance(same), lessThan(ref.distance(other)));
  });

  test('online dictionary link', () {
    expect(dictionarySearchUri('chim achukma').toString(),
        'https://dictionary.choctawnation.com/word/?_sf_s=chim+achukma');
  });

  test('robots.txt rules', () {
    const txt = 'User-agent: Googlebot\nDisallow: /\n\nUser-agent: *\nDisallow: /wp-admin/\nAllow: /wp-admin/admin-ajax.php\n';
    expect(robotsBlock(txt, '/word/?_sft_first_letter=a'), isFalse);
    expect(robotsBlock(txt, '/wp-admin/x'), isTrue);
    expect(robotsBlock(txt, '/wp-admin/admin-ajax.php'), isFalse);
    expect(robotsBlock('User-agent: *\nDisallow: /*?', '/word/?_sft_first_letter=a'), isTrue);
    expect(robotsBlock('User-agent: *\nDisallow:', '/word/'), isFalse);
  });

  test('downloads every recording, resumes, and finds them again', () async {
    NativeAudio.loadModel = () async => ByteData.sublistView(File('assets/speech/phones.bin').readAsBytesSync());
    final tmp = await Directory.systemTemp.createTemp('native');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final base = 'http://127.0.0.1:${server.port}';
    final requested = <String>[];
    var robots = 'User-agent: *\nDisallow: /wp-admin/\n';
    final mp3 = File('test/fixtures/halito.mp3').readAsBytesSync();
    server.listen((req) async {
      requested.add(req.uri.toString());
      final letter = req.uri.queryParameters['_sft_first_letter'];
      if (req.uri.path == '/robots.txt') {
        req.response.write(robots);
      } else if (req.uri.path.endsWith('.mp3')) {
        req.response.add(req.uri.path.contains('halito') ? mp3 : List.filled(1000, 7));
      } else if (letter == 'h' && !req.uri.queryParameters.containsKey('sf_paged')) {
        req.response.write('<h2 class="termTitle">halito</h2><button class="audiobutton" value="$base/halito.mp3"></button>'
            '<h2 class="termTitle">hina</h2><div class="partOfDefinition"><p>road</p></div>'
            '<button class="audiobutton" value="$base/hina.mp3"></button>');
      } else {
        req.response.write('<p>nothing</p>');
      }
      await req.response.close();
    });
    final client = _Redirect(server.port);
    NativeAudio.baseDir = () async => tmp;
    NativeAudio.pause = Duration.zero;
    final na = NativeAudio.instance;
    await na.download(['halito', 'yakoke', 'a'], client: client);
    expect(na.error, isNull);
    expect(na.count, 2);
    expect(na.complete, isTrue);
    expect(File(na.fileFor('Halito')!).lengthSync(), mp3.length);
    expect(na.saved.map((w) => (w.title, w.english)), [('halito', ''), ('hina', 'road')]);
    expect(na.fileFor('yakoke'), isNull);
    expect(na.references.keys, ['halito'], reason: 'course words get a reference for the speaking checker');
    final letters = requested.where((r) => r.contains('first_letter')).toList();
    expect(letters.length, dictionaryLetters.length);

    // Reloading finds everything; downloading again fetches no recordings.
    await na.load();
    expect(na.count, 2);
    expect(na.references.keys, ['halito']);
    requested.clear();
    await na.download(['halito'], client: client);
    expect(requested.where((r) => r.endsWith('.mp3')), isEmpty);
    expect(requested.where((r) => r.contains('first_letter')), isEmpty);

    // A robots.txt that forbids it stops the download.
    await na.deleteAll();
    robots = 'User-agent: *\nDisallow: /word/\n';
    await na.download(['halito'], client: client);
    expect(na.error, contains('robots.txt'));
    expect(na.count, 0);

    await na.deleteAll();
    await server.close(force: true);
    client.close(force: true);
  }, timeout: const Timeout(Duration(minutes: 3)));
}

void _more() {
  test('imports recordings saved by the learner', () async {
    final tmp = await Directory.systemTemp.createTemp('native');
    final src = Directory('${tmp.path}/in')..createSync();
    File('test/fixtures/halito.mp3').copySync('${src.path}/Halito.mp3');
    File('assets/audio/achukma.wav').copySync('${src.path}/chim_achukma.wav');
    File('${src.path}/notes.txt').writeAsStringSync('x');
    NativeAudio.baseDir = () async => tmp;
    NativeAudio.importDir = () async => src;
    NativeAudio.loadModel = () async => ByteData.sublistView(File('assets/speech/phones.bin').readAsBytesSync());
    final na = NativeAudio.instance;
    await na.load();
    expect(await na.importFolder(['halito', 'chim achukma', 'yakoke']), 2);
    expect(na.error, isNull);
    expect(na.fileFor('halito'), endsWith('.mp3'));
    expect(na.fileFor('chim achukma'), endsWith('.wav'));
    expect(na.references.keys.toSet(), {'halito', 'chim achukma'});
    await na.deleteAll();
  });

  test('stops, without retrying, when the site refuses apps', () async {
    final tmp = await Directory.systemTemp.createTemp('native');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final agents = <String?>[];
    server.listen((req) async {
      agents.add(req.headers.value('user-agent'));
      req.response.statusCode = req.uri.path == '/robots.txt' ? 404 : 403;
      await req.response.close();
    });
    final client = _Redirect(server.port);
    NativeAudio.baseDir = () async => tmp;
    final na = NativeAudio.instance;
    await na.download(['halito'], client: client);
    expect(na.error, contains('does not allow downloads from apps'));
    expect(agents.length, 2, reason: 'robots.txt, then one refused page, then stop');
    expect(agents.every((a) => a!.startsWith('ChahtaSteps/')), isTrue);
    await server.close(force: true);
    client.close(force: true);
  });
}

/// Sends every request to the local test server instead of the internet.
class _Redirect implements HttpClient {
  _Redirect(this.port);
  final int port;
  final _inner = HttpClient();

  @override
  Future<HttpClientRequest> getUrl(Uri url) => _inner.getUrl(url.replace(scheme: 'http', host: '127.0.0.1', port: port));

  @override
  void close({bool force = false}) => _inner.close(force: force);

  @override
  dynamic noSuchMethod(Invocation i) => null;
}
