import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/course.dart';
import '../state/progress.dart';
import '../theme.dart';
import '../widgets/speaker.dart';
import '../widgets/lesson_settings.dart';
import 'lesson_screen.dart';

class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = ProgressScope.of(context);
    var n = 0;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: StatsBar(progress: progress)),
        for (final unit in course) ...[
          SliverToBoxAdapter(
            child: _UnitHeader(unit: unit, index: course.indexOf(unit)),
          ),
          SliverList.list(
            children: [for (final lesson in unit.lessons) _LessonNode(lesson: lesson, unit: unit, position: n++)],
          ),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
            child: Text(
              'More units are on the way. Keep practicing letter sounds and spelling in the other tabs!',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      ],
    );
  }
}

class StatsBar extends StatelessWidget {
  const StatsBar({super.key, required this.progress});
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final goalPct = (progress.todayXp / progress.dailyGoal).clamp(0.0, 1.0);
    Widget chip(IconData icon, Color color, String text, String tip) => Tooltip(
      message: tip,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: color),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Column(
        children: [
          Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Chahta',
                    style: choctawStyle(24, color: scheme.primary, weight: FontWeight.w700),
                  ),
                ),
              ),
              const SpeakButton('Chahta', size: 20, compact: true),
              const Spacer(),
              chip(
                Icons.local_fire_department,
                progress.currentStreak > 0 ? AppColors.clay : AppColors.locked,
                '${progress.currentStreak}',
                'Day streak',
              ),
              const SizedBox(width: 18),
              chip(Icons.bolt, AppColors.gold, '${progress.xp}', 'Total XP'),
              IconButton(
                tooltip: 'Lesson settings',
                onPressed: () => showLessonSettings(context),
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'Daily goal',
                style: TextStyle(fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: goalPct,
                    minHeight: 10,
                    color: AppColors.gold,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${progress.todayXp}/${progress.dailyGoal} XP',
                style: TextStyle(fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UnitHeader extends StatelessWidget {
  const _UnitHeader({required this.unit, required this.index});
  final Unit unit;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: unit.color,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: unit.color.withValues(alpha: 0.35), offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'UNIT ${index + 1}',
            style: const TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            unit.title,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22),
          ),
          const SizedBox(height: 2),
          Text(unit.description, style: const TextStyle(color: Colors.white, fontSize: 15)),
        ],
      ),
    );
  }
}

class _LessonNode extends StatelessWidget {
  const _LessonNode({required this.lesson, required this.unit, required this.position});
  final Lesson lesson;
  final Unit unit;
  final int position;

  @override
  Widget build(BuildContext context) {
    final progress = ProgressScope.of(context);
    final done = progress.completed.contains(lesson.id);
    final unlocked = progress.isUnlocked(lesson);
    final isNext = progress.nextLesson == lesson;
    final color = unlocked ? unit.color : AppColors.locked;
    final offset = sin(position * 0.9) * 70;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Transform.translate(
          offset: Offset(offset, 0),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _open(context, unlocked, done),
            child: Column(
              children: [
                if (isNext)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerLowest,
                      border: Border.all(color: color, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'START',
                      style: TextStyle(color: color, fontWeight: FontWeight.w800),
                    ),
                  ),
                Semantics(
                  button: true,
                  label:
                      '${lesson.title}${done
                          ? ', completed'
                          : unlocked
                          ? ''
                          : ', locked'}',
                  child: Container(
                    width: 76,
                    height: 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? AppColors.gold : color,
                      boxShadow: [
                        BoxShadow(
                          color: Color.lerp(done ? AppColors.gold : color, Colors.black, 0.3)!,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Icon(
                      done ? Icons.check : (unlocked ? lesson.icon : Icons.lock),
                      color: Colors.white,
                      size: 34,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: 180,
                  child: Text(
                    lesson.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: unlocked ? null : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, bool unlocked, bool done) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(lesson.title, style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(switch (lesson.kind) {
                LessonKind.letters =>
                  'Learn ${lesson.letters.length} letters: ${lesson.letters.map((l) => l.glyph).join(' ')}',
                LessonKind.vocab =>
                  'Learn ${lesson.words.length} words: ${lesson.words.map((w) => w.english).join(', ')}',
                LessonKind.grammar => 'Grammar: how Choctaw works',
              }, style: Theme.of(ctx).textTheme.bodyLarge),
              const SizedBox(height: 20),
              if (!unlocked)
                const Text('Finish the lesson before this one to unlock it.', textAlign: TextAlign.center)
              else
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: unit.color),
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => LessonScreen(
                          title: lesson.title,
                          lessonId: lesson.id,
                          exercises: ProgressScope.read(context).applySettings(buildLesson(lesson)),
                        ),
                      ),
                    );
                  },
                  child: Text(done ? 'PRACTICE AGAIN  +10 XP' : 'START  +10 XP'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
