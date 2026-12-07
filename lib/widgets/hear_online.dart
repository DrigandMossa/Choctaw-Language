import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../audio/native_audio.dart';
import '../data/alphabet.dart';

/// The Choctaw Nation dictionary's search page for [text], where a Choctaw speaker
/// can be heard (online only).
Uri dictionarySearchUri(String text) => Uri.https('dictionary.choctawnation.com', '/word/', {'_sf_s': text});

/// "Hear a Choctaw speaker online": opens the Choctaw Nation dictionary in the web
/// browser. Shown for words that have no saved native recording. Renders nothing for
/// single letters or words that already have one.
class HearOnlineButton extends StatelessWidget {
  const HearOnlineButton(this.text, {super.key, this.compact = false});
  final String text;
  final bool compact;

  static bool applies(String text) =>
      splitLetters(text).length > 1 && NativeAudio.instance.fileFor(text) == null;

  Future<void> _open(BuildContext context) async {
    final ok = await launchUrl(dictionarySearchUri(text), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the web browser.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!applies(text)) return const SizedBox.shrink();
    const tip = 'Hear a Choctaw speaker in the Choctaw Nation dictionary (online)';
    if (compact) {
      return IconButton(tooltip: tip, icon: const Icon(Icons.public), onPressed: () => _open(context));
    }
    return Center(
      child: Tooltip(
        message: tip,
        child: TextButton.icon(
          onPressed: () => _open(context),
          icon: const Icon(Icons.public, size: 18),
          label: const Text('Hear a Choctaw speaker online'),
        ),
      ),
    );
  }
}
