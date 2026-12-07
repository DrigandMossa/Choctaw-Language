import 'package:material_ui/material_ui.dart';

import '../audio/native_audio.dart';
import '../state/progress.dart';

/// Switches for which kinds of exercises appear in lessons.
class LessonSettingsCard extends StatelessWidget {
  const LessonSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = ProgressScope.of(context);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Lesson settings', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.hearing),
              title: const Text('Listening exercises'),
              subtitle: const Text('"What do you hear?" questions'),
              value: p.listeningExercises,
              onChanged: (v) => p.setLessonSettings(listening: v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.mic_none),
              title: const Text('Speaking exercises'),
              subtitle: const Text('Say it out loud and compare your recording. Uses the microphone.'),
              value: p.speakingExercises,
              onChanged: (v) => p.setLessonSettings(speaking: v),
            ),
            if (p.speakingExercises && NativeAudio.instance.references.isNotEmpty)
              SwitchListTile(
                secondary: const Icon(Icons.record_voice_over_outlined),
                title: const Text('Compare with native recordings (experimental)'),
                subtitle: const Text(
                  'Also check how close you sound to the Choctaw speaker. Turn off if correct words keep failing.',
                ),
                value: p.compareWithNative,
                onChanged: (v) => p.setLessonSettings(compareNative: v),
              ),
            SwitchListTile(
              secondary: const Icon(Icons.volume_up_outlined),
              title: const Text('Play sounds automatically'),
              subtitle: const Text('Say new letters and words when they appear'),
              value: p.autoplaySounds,
              onChanged: (v) => p.setLessonSettings(autoplay: v),
            ),
          ],
        ),
      ),
    );
  }
}

void showLessonSettings(BuildContext context) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const SafeArea(
      child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(12, 0, 12, 16), child: LessonSettingsCard()),
    ),
  );
}
