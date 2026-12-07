import 'package:material_ui/material_ui.dart';

import '../audio/dictionary.dart';
import '../audio/native_audio.dart';
import '../data/vocab.dart';
import '../theme.dart';
import '../widgets/hear_online.dart';
import '../widgets/native_audio_card.dart';
import '../widgets/speaker.dart';

/// Every recording saved from the Choctaw Nation dictionary, searchable in Choctaw or
/// English, playable offline.
class _Header extends StatelessWidget {
  const _Header(this.text, this.style);
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text(text, style: style));
}

class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key});

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final na = NativeAudio.instance;
  String query = '';

  @override
  void initState() {
    super.initState();
    na.addListener(_changed);
  }

  @override
  void dispose() {
    na.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final q = query.trim().toLowerCase();
    final qk = audioKey(q);
    bool hit(String choctaw, String english) =>
        q.isEmpty || audioKey(choctaw).contains(qk) || english.toLowerCase().contains(q);
    final words = [for (final w in na.saved) if (hit(w.title, w.english)) w];
    // Course words without a saved recording: computer voice here, a speaker online.
    final course = [
      for (final w in {for (final w in allWords) w.choctaw: w}.values)
        if (HearOnlineButton.applies(w.choctaw) && hit(w.choctaw, w.english)) w,
    ];
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: const Text('Dictionary')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search in Choctaw or English (type v for ʋ)',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => query = v),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                if (na.count > 0) ...[
                  _Header('Recorded by Choctaw speakers (${words.length})', muted),
                  for (final w in words)
                    ListTile(
                      title: Text(w.title, style: const TextStyle(fontFamily: choctawFont, fontSize: 18)),
                      subtitle: w.english.isEmpty ? null : Text(w.english, maxLines: 3, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        tooltip: 'Listen (Choctaw speaker)',
                        icon: Icon(Icons.volume_up_rounded, color: Theme.of(context).colorScheme.secondary),
                        onPressed: () => Sound.playFile(w.path),
                      ),
                      onTap: () => Sound.playFile(w.path),
                    ),
                ],
                if (course.isNotEmpty) ...[
                  _Header(
                    'Course words: computer voice here, or tap the globe to hear a Choctaw speaker in '
                    'the Choctaw Nation dictionary (online)',
                    muted,
                  ),
                  for (final w in course)
                    ListTile(
                      title: Text(w.choctaw, style: const TextStyle(fontFamily: choctawFont, fontSize: 18)),
                      subtitle: Text(w.english),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [SpeakButton(w.choctaw, size: 24), HearOnlineButton(w.choctaw, compact: true)],
                      ),
                    ),
                ],
                if (na.count == 0)
                  const Padding(padding: EdgeInsets.all(12), child: NativeAudioCard()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
