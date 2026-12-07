import 'package:material_ui/material_ui.dart';

import '../data/course.dart';
import '../data/vocab.dart';
import '../state/progress.dart';
import '../theme.dart';
import '../widgets/speaker.dart';
import '../widgets/lesson_settings.dart';
import '../widgets/native_audio_card.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = ProgressScope.of(context);
    final theme = Theme.of(context);
    Widget stat(IconData icon, Color color, String value, String label) => Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                    Text(label, style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // Last 7 days of XP.
    final now = p.now();
    final days = [for (var d = 6; d >= 0; d--) DateTime(now.year, now.month, now.day - d)];
    final maxXp = days.map((d) => p.xpByDay[dayKey(d)] ?? 0).fold<int>(p.dailyGoal, (a, b) => a > b ? a : b);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Your progress', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Row(
          children: [
            stat(Icons.local_fire_department, AppColors.clay, '${p.currentStreak}', 'Day streak'),
            stat(Icons.bolt, AppColors.gold, '${p.xp}', 'Total XP'),
          ],
        ),
        Row(
          children: [
            stat(Icons.school, AppColors.river, '${p.completed.length}/${allLessons.length}', 'Lessons'),
            stat(Icons.chat_bubble_outline, const Color(0xFF8C3B5E), '${_wordsLearned(p)}/${allWords.length}', 'Words learned'),
          ],
        ),
        Row(
          children: [
            stat(Icons.emoji_events, AppColors.gold, '${p.bestStreak}', 'Best streak'),
            stat(Icons.verified, AppColors.good, '${p.perfectLessons}', 'Perfect lessons'),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('This week', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 120,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final d in days)
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text('${p.xpByDay[dayKey(d)] ?? 0}', style: const TextStyle(fontSize: 11)),
                              const SizedBox(height: 2),
                              Container(
                                height: 80 * ((p.xpByDay[dayKey(d)] ?? 0) / maxXp) + 2,
                                margin: const EdgeInsets.symmetric(horizontal: 6),
                                decoration: BoxDecoration(
                                  color: (p.xpByDay[dayKey(d)] ?? 0) >= p.dailyGoal ? AppColors.gold : AppColors.river,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][d.weekday - 1],
                                style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const LessonSettingsCard(),
        const NativeAudioCard(),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Daily goal', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 10, label: Text('Casual')),
                    ButtonSegment(value: 30, label: Text('Regular')),
                    ButtonSegment(value: 50, label: Text('Serious')),
                  ],
                  selected: {p.dailyGoal},
                  onSelectionChanged: (v) => p.setDailyGoal(v.first),
                ),
                const SizedBox(height: 6),
                Text('${p.dailyGoal} XP a day', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('About this course', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text(_about, style: TextStyle(height: 1.45)),
                const ListenChips(_about),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            await Sound.play('halito');
            await Future<void>.delayed(const Duration(milliseconds: 300));
            if (!context.mounted) return;
            showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Sound test'),
                content: SelectableText(
                  'You should have heard "halito" (hello). If you heard nothing, send this to the app maker:\n\n'
                  '${Sound.lastReport}',
                ),
                actions: [
                  TextButton(onPressed: () => Sound.play('halito'), child: const Text('Play again')),
                  FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                ],
              ),
            );
          },
          icon: const Icon(Icons.volume_up_rounded),
          label: const Text('Test sound'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.bad),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Reset all progress?'),
                content: const Text('This clears your XP, streak and finished lessons. It cannot be undone.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.bad),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Reset'),
                  ),
                ],
              ),
            );
            if (ok == true) await p.reset();
          },
          icon: const Icon(Icons.restart_alt),
          label: const Text('Reset progress'),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

int _wordsLearned(Progress p) => {
  for (final l in allLessons)
    if (p.completed.contains(l.id)) ...l.words.map((w) => w.choctaw),
}.length;

const _about =
    'Chahta anumpa is the Choctaw language, spoken by the Choctaw Nation of Oklahoma, the '
    'Mississippi Band of Choctaw Indians and the Jena Band of Choctaw Indians.\n\n'
    'Words and spellings follow the Choctaw Nation School of Choctaw Language (its dictionary, '
    '"Choctaw 1" lessons and phrasebook), written in the traditional alphabet with ʋ and the '
    'nasal underline. Spellings vary between communities, so learn alongside fluent speakers '
    'whenever you can. The Choctaw Nation offers free classes and an online dictionary with '
    'real speakers at choctawnation.com.\n\n'
    'Recordings of Choctaw speakers come from the Choctaw Nation dictionary '
    '(dictionary.choctawnation.com), courtesy of the Choctaw Nation of Oklahoma. They are '
    'not part of the app: you download them to your own device with "Download native audio" '
    'above, for personal study.\n\n'
    'Other sounds are a computer voice (Piper "lessac") reading Choctaw sounds. It is not a '
    'fluent speaker: listen to it as a rough guide only.\n\n'
    'Speaking exercises are checked on your device by a multilingual phone recognizer '
    '(Allosaurus, GPL-3.0) limited to Choctaw sounds. Treat its verdict as a guide.\n\n'
    'Choctaw text uses the Noto Sans font (SIL Open Font License).';
