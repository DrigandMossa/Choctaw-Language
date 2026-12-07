import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:chahta_learn/audio/dictionary.dart';
import 'package:chahta_learn/audio/native_audio.dart';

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

  test('downloads matching recordings and finds them again', () async {
    final tmp = await Directory.systemTemp.createTemp('native');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final base = 'http://127.0.0.1:${server.port}';
    final requested = <String>[];
    server.listen((req) async {
      requested.add(req.uri.toString());
      final letter = req.uri.queryParameters['_sft_first_letter'];
      if (req.uri.path.endsWith('.mp3')) {
        req.response.add(List.filled(1000, 7));
      } else if (letter == 'h' && !req.uri.queryParameters.containsKey('sf_paged')) {
        req.response.write('<h2 class="termTitle">halito</h2><button class="audiobutton" value="$base/h.mp3"></button>');
      } else {
        req.response.write('<p>nothing</p>');
      }
      await req.response.close();
    });
    final client = _Redirect(server.port);
    NativeAudio.baseDir = () async => tmp;
    final na = NativeAudio.instance;
    await na.download(['halito', 'yakoke', 'a'], client: client);
    expect(na.error, isNull);
    expect(na.count, 1);
    expect(File(na.fileFor('Halito')!).lengthSync(), 1000);
    expect(na.fileFor('yakoke'), isNull);
    expect(requested.where((r) => r.contains('first_letter')).map((r) => Uri.parse(r).queryParameters['_sft_first_letter']),
        ['h', 'y']);
    await na.deleteAll();
    expect(na.fileFor('halito'), isNull);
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
