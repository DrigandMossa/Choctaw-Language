import 'package:material_ui/material_ui.dart';

import '../audio/dictionary.dart';
import '../audio/native_audio.dart';
import '../theme.dart';
import '../widgets/native_audio_card.dart';
import '../widgets/speaker.dart';

/// Every recording saved from the Choctaw Nation dictionary, searchable in Choctaw or
/// English, playable offline.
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
    final words = q.isEmpty
        ? na.saved
        : [
            for (final w in na.saved)
              if (audioKey(w.title).contains(qk) || w.english.toLowerCase().contains(q)) w,
          ];
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: const Text('Dictionary')),
      body: na.count == 0
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                Text(
                  'No recordings yet. Download them once while you are online and they will play here, '
                  'offline, from then on.',
                ),
                SizedBox(height: 12),
                NativeAudioCard(),
              ],
            )
          : Column(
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
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text(
                    '${words.length} of ${na.count} words · recordings: Choctaw Nation dictionary',
                    style: muted,
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: words.length,
                    itemBuilder: (context, i) {
                      final w = words[i];
                      return ListTile(
                        title: Text(w.title, style: const TextStyle(fontFamily: choctawFont, fontSize: 18)),
                        subtitle: w.english.isEmpty ? null : Text(w.english, maxLines: 3, overflow: TextOverflow.ellipsis),
                        trailing: IconButton(
                          tooltip: 'Listen (Choctaw speaker)',
                          icon: Icon(Icons.volume_up_rounded, color: Theme.of(context).colorScheme.secondary),
                          onPressed: () => Sound.playFile(w.path),
                        ),
                        onTap: () => Sound.playFile(w.path),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
