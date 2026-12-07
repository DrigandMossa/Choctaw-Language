import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../audio/native_audio.dart';
import '../data/audio_manifest.dart';
import '../theme.dart';
import 'speaker.dart';

/// Settings card: download recordings by Choctaw speakers so they play offline.
class NativeAudioCard extends StatefulWidget {
  const NativeAudioCard({super.key});

  @override
  State<NativeAudioCard> createState() => _NativeAudioCardState();
}

class _NativeAudioCardState extends State<NativeAudioCard> {
  final na = NativeAudio.instance;
  int? bytes;

  Future<void> _import(BuildContext context) async {
    final dir = await NativeAudio.importDir();
    if (!dir.existsSync()) await dir.create(recursive: true);
    if (!context.mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import recordings'),
        content: SelectableText(
          'Put MP3 or WAV files in this folder, each named after the Choctaw word or phrase it '
          'says, such as "halito.mp3" or "chim achukma.mp3" (you can type v for ʋ):\n\n${dir.path}\n\n'
          'Then tap Import. The files are copied into the app, so they play offline. A file with '
          'the same name as a course word replaces its computer voice.',
        ),
        actions: [
          if (Platform.isWindows)
            TextButton(
              onPressed: () => Process.run('explorer', [dir.path]),
              child: const Text('Open folder'),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Import')),
        ],
      ),
    );
    if (go == true) await na.importFolder(audioClips.keys);
  }

  @override
  void initState() {
    super.initState();
    na.addListener(_changed);
    _measure();
  }

  @override
  void dispose() {
    na.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!na.busy) _measure();
    if (mounted) setState(() {});
  }

  Future<void> _measure() async {
    try {
      final b = await na.sizeOnDisk();
      if (mounted) setState(() => bytes = b);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.4);
    final p = na.progress;
    final size = bytes == null || bytes == 0 ? '' : ' (${(bytes! / 1048576).toStringAsFixed(1)} MB)';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Native speaker audio', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              na.count == 0
                  ? 'The app speaks with a computer voice. Add recordings of Choctaw speakers and they '
                        'play offline from then on: in lessons wherever a word has one, and in the '
                        'Dictionary under Practice.\n\n'
                        'Download tries to save the Choctaw Nation dictionary\'s recordings (the site may '
                        'refuse apps). Import adds audio files you have saved yourself.'
                  : '${na.count} recordings of Choctaw speakers are '
                        'saved on this device$size. Lessons use them wherever a word has one; letter '
                        'sounds and other words keep the computer voice.'
                        '${na.complete ? '' : ' The download is not finished yet.'}',
              style: muted,
            ),
            if (na.busy) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(value: p?.fraction),
              const SizedBox(height: 6),
              Text(p?.message ?? 'Starting…', style: muted),
            ] else if (p != null) ...[
              const SizedBox(height: 8),
              Text(p.message, style: TextStyle(color: AppColors.good, fontWeight: FontWeight.w600)),
            ],
            if (na.error != null) ...[
              const SizedBox(height: 8),
              Text(na.error!, style: TextStyle(color: AppColors.bad)),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (na.busy)
                  OutlinedButton.icon(onPressed: na.cancel, icon: const Icon(Icons.stop), label: const Text('Stop'))
                else ...[
                  FilledButton.icon(
                    onPressed: () => na.download(audioClips.keys),
                    icon: const Icon(Icons.download),
                    label: Text(
                      na.count == 0
                          ? 'Download native audio'
                          : na.complete
                          ? 'Check for new recordings'
                          : 'Carry on downloading',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _import(context),
                    icon: const Icon(Icons.folder_open),
                    label: const Text('Import recordings'),
                  ),
                  if (na.count > 0)
                    OutlinedButton.icon(
                      onPressed: () => Sound.play('halito'),
                      icon: const Icon(Icons.volume_up_rounded),
                      label: const Text('Play "halito"'),
                    ),
                  if (na.count > 0)
                    TextButton(
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Delete the recordings?'),
                            content: const Text('The app will use the computer voice again until you download them again.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                            ],
                          ),
                        );
                        if (ok == true) await na.deleteAll();
                      },
                      child: const Text('Delete recordings'),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
