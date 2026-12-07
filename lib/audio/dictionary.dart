/// Reading the Choctaw Nation online dictionary (dictionary.choctawnation.com).
///
/// The word list is served as HTML pages of 21 result cards, one page per request:
///   /word/?_sft_first_letter=h&sf_paged=2
/// Each card has the word in `h2.termTitle` (followed by its part of speech), the
/// English in `.partOfDefinition p`, and a button whose value is the MP3 recording.
library;

/// One dictionary entry that has a recording.
class DictEntry {
  const DictEntry(this.title, this.english, this.audioUrl);

  final String title;
  final String english;
  final String audioUrl;

  Map<String, String> toJson() => {'title': title, 'english': english, 'url': audioUrl};
}

const dictionaryHost = 'dictionary.choctawnation.com';
const pageSize = 21;

/// The letters the dictionary's word list is split by.
const dictionaryLetters = [
  'a', 'ʋ', 'b', 'c', 'e', 'f', 'h', 'i', 'k', 'l', 'm', 'n', 'o', 'p', 's', 't', 'u', 'w', 'y', //
];

Uri listingUri(String letter, int page) => Uri.https(dictionaryHost, '/word/', {
  '_sft_first_letter': letter,
  if (page > 1) 'sf_paged': '$page',
});

/// The dictionary letter a word is listed under.
String listingLetter(String key) {
  final c = key.isEmpty ? '' : key[0];
  return dictionaryLetters.contains(c) ? c : 'a';
}

final _mp3 = RegExp(r'''https?://[^"'\s<>]+?\.mp3''', caseSensitive: false);

/// The cards on one listing page, in order.
List<DictEntry> parseListing(String html) {
  final parts = html.split(RegExp(r'''class=["'][^"']*\btermTitle\b'''));
  if (parts.length < 2) return const [];
  // Some layouts put the audio button before the title, some after. Find out which
  // from the text before the first title.
  final audioFirst = _mp3.hasMatch(parts[0].substring(_lastCardStart(parts[0])));
  final out = <DictEntry>[];
  for (var i = 1; i < parts.length; i++) {
    final chunk = parts[i];
    final close = chunk.indexOf(RegExp('</h[1-6]>'));
    final rawTitle = close < 0 ? chunk : chunk.substring(chunk.indexOf('>') + 1, close);
    final title = _titleText(rawTitle);
    String? url;
    if (audioFirst) {
      final before = parts[i - 1];
      final matches = _mp3.allMatches(before).toList();
      url = matches.isEmpty ? null : matches.last.group(0);
    } else {
      url = _mp3.firstMatch(chunk)?.group(0);
    }
    if (title.isEmpty || url == null) continue;
    var english = '';
    final d = chunk.indexOf('partOfDefinition');
    if (d >= 0) {
      final p = RegExp(r'<p[^>]*>([\s\S]*?)</p>').firstMatch(chunk.substring(d));
      if (p != null) english = _plain(p.group(1)!);
    }
    out.add(DictEntry(title, english, decodeEntities(url)));
  }
  return out;
}

// Where the last card starts in [s] (so that audio from an earlier, title-less block
// is not mistaken for the first card's). Falls back to the whole string.
int _lastCardStart(String s) {
  final i = s.lastIndexOf(RegExp(r'</article>|</li>'));
  return i < 0 ? 0 : i;
}

String _titleText(String html) {
  // Drop the part of speech that follows the word.
  var s = html.replaceAll(RegExp(r'''<span[^>]*part-of-language[\s\S]*?</span>'''), '');
  // Underlined letters mark nasal vowels: <u>a</u> → a̱.
  s = s.replaceAllMapped(
    RegExp(r'''<(u|span[^>]*underline[^>]*)>([\s\S]*?)</(u|span)>''', caseSensitive: false),
    (m) => _plain(m.group(2)!).split('').map((c) => 'aeiouʋAEIOUƲ'.contains(c) ? '$c\u0331' : c).join(),
  );
  return _plain(s);
}

String _plain(String html) =>
    decodeEntities(html.replaceAll(RegExp(r'<[^>]*>'), ' ')).replaceAll(RegExp(r'\s+'), ' ').trim();

String decodeEntities(String s) => s
    .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)))
    .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m.group(1)!)))
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&');

/// A spelling reduced to what matters for matching course words with dictionary titles:
/// lower case, v written ʋ, nasal vowels with the underline (also from ogonek spellings
/// such as ą), lh written hl, no punctuation, single spaces.
String audioKey(String s) {
  var k = s.toLowerCase().trim();
  k = k
      .replaceAll('̨', '̱') // combining ogonek
      .replaceAll('̲', '̱') // combining low line
      .replaceAll('ą', 'a̱')
      .replaceAll('į', 'i̱')
      .replaceAll('ǫ', 'o̱')
      .replaceAll('ų', 'u̱')
      .replaceAll('v', 'ʋ')
      .replaceAll('lh', 'hl');
  k = k.replaceAll(RegExp(r'''[?!.,;:"“”‘’'()\[\]]'''), ' ');
  return k.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// The spellings a dictionary title gives, as match keys ("hʋsh, hash" → two).
List<String> titleKeys(String title) => [
  for (final part in title.replaceAll(RegExp(r'\([^)]*\)'), ' ').split(RegExp(r'[,;/]| or ')))
    if (audioKey(part).isNotEmpty) audioKey(part),
];
