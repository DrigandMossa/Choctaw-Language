import 'package:material_ui/material_ui.dart';

import '../models/exercise.dart';
import '../state/progress.dart';
import '../theme.dart';
import '../widgets/speaker.dart';
import '../widgets/exercise_views.dart';

const maxHearts = 5;

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.title, required this.exercises, this.lessonId});

  final String title;
  final List<Exercise> exercises;

  /// Null for review sessions.
  final String? lessonId;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _Feedback {
  const _Feedback(this.correct, {this.correction, this.note, this.retrySame = false});
  final bool correct;
  final String? correction;
  final String? note;
  final bool retrySame;
}

class _LessonScreenState extends State<LessonScreen> {
  late final List<Exercise> queue = widget.exercises.toList();
  int index = 0;
  int hearts = maxHearts;
  int mistakes = 0;
  int checked = 0;
  int correctFirstTry = 0;
  final Set<int> retried = {};
  GlobalKey<ExerciseViewState> viewKey = GlobalKey();
  _Feedback? feedback;
  bool checking = false;

  Exercise get current => queue[index];

  Future<void> _check() async {
    final view = viewKey.currentState;
    if (view == null || !view.ready || checking) return;
    if (current is InfoCard) return _advance();
    setState(() => checking = true);
    final ok = await view.evaluate();
    if (!mounted) return;
    view.locked = true;
    // Speaking gets another go on the same item instead of costing a heart.
    final isRetry = current is SpeakTask;
    setState(() {
      checking = false;
      checked++;
      if (ok) {
        if (!retried.contains(index)) correctFirstTry++;
      } else if (!isRetry) {
        hearts--;
        mistakes++;
        queue.add(current); // ask again at the end
        retried.add(queue.length - 1);
      }
      feedback = _Feedback(ok, correction: ok ? null : view.correction, note: view.note, retrySame: !ok && isRetry);
    });
  }

  void _advance() {
    if (feedback?.retrySame == true) {
      setState(() {
        feedback = null;
        viewKey = GlobalKey();
      });
      return;
    }
    if (hearts <= 0) {
      _outOfHearts();
      return;
    }
    if (index + 1 >= queue.length) {
      _finish();
      return;
    }
    setState(() {
      index++;
      feedback = null;
      viewKey = GlobalKey();
    });
  }

  Future<void> _finish() async {
    final perfect = mistakes == 0;
    final earned = (widget.lessonId == null ? 8 : 10) + (perfect ? 5 : 0);
    final progress = ProgressScope.of(context);
    final wasStreak = progress.practicedToday;
    await progress.finishLesson(widget.lessonId, earnedXp: earned, perfect: perfect);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LessonCompleteScreen(
          xp: earned,
          perfect: perfect,
          accuracy: checked == 0 ? 1 : (checked - mistakes) / checked,
          streak: progress.currentStreak,
          streakExtended: !wasStreak,
        ),
      ),
    );
  }

  Future<void> _outOfHearts() async {
    final retry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.heart_broken, color: AppColors.bad, size: 40),
        title: const Text('Out of hearts'),
        content: const Text('Mistakes are how we learn. Take a breath and try this lesson again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Quit')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Try again')),
        ],
      ),
    );
    if (!mounted) return;
    if (retry == true) {
      setState(() {
        queue
          ..clear()
          ..addAll(widget.exercises);
        index = 0;
        hearts = maxHearts;
        mistakes = checked = correctFirstTry = 0;
        retried.clear();
        feedback = null;
        viewKey = GlobalKey();
      });
    } else {
      Navigator.pop(context);
    }
  }

  Future<bool> _confirmQuit() async {
    if (index == 0 && feedback == null) return true;
    final quit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave this lesson?'),
        content: const Text("Your progress in this lesson won't be saved."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Leave')),
          FilledButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep learning')),
        ],
      ),
    );
    return quit == true;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ready = viewKey.currentState?.ready ?? current is InfoCard;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmQuit() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Close',
                          icon: const Icon(Icons.close),
                          onPressed: () async {
                            if (await _confirmQuit() && context.mounted) Navigator.pop(context);
                          },
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(end: (index + (feedback?.correct == true ? 1 : 0)) / queue.length),
                              duration: const Duration(milliseconds: 300),
                              builder: (_, v, _) => LinearProgressIndicator(
                                value: v,
                                minHeight: 14,
                                color: AppColors.good,
                                backgroundColor: scheme.surfaceContainerHighest,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Icon(Icons.favorite, color: AppColors.bad),
                        const SizedBox(width: 4),
                        Text(
                          '$hearts',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.bad),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      child: buildExerciseView(current, viewKey, () => setState(() {})),
                    ),
                  ),
                  _bottomBar(ready),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(bool ready) {
    final fb = feedback;
    final scheme = Theme.of(context).colorScheme;
    if (fb == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: FilledButton(
          onPressed: ready && !checking ? _check : null,
          child: Text(current is InfoCard ? 'CONTINUE' : (checking ? 'CHECKING…' : 'CHECK')),
        ),
      );
    }
    final color = fb.correct ? AppColors.good : AppColors.bad;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        border: Border(top: BorderSide(color: color.withValues(alpha: 0.5), width: 2)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(fb.correct ? Icons.check_circle : Icons.cancel, color: color, size: 30),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  fb.correct ? _praise() : (fb.retrySame ? 'Not quite' : 'Correct answer:'),
                  style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 20),
                ),
              ),
            ],
          ),
          if (fb.correction != null) ...[
            const SizedBox(height: 6),
            Text(
              fb.correction!,
              style: choctawStyle(20, color: color, weight: FontWeight.w700),
            ),
          ],
          if (fb.note != null) ...[
            const SizedBox(height: 6),
            Text(fb.note!, style: TextStyle(color: scheme.onSurface)),
          ],
          ListenChips('${fb.correction ?? ''} ${fb.note ?? ''} ${fb.correct ? _praise() : ''}'),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: _advance,
            child: Text(fb.retrySame ? 'TRY AGAIN' : 'CONTINUE'),
          ),
        ],
      ),
    );
  }

  String _praise() => const ['Great!', 'Well done!', 'Achukma! (Good!)', 'Nice!', 'Correct!'][checked % 5];
}

class LessonCompleteScreen extends StatelessWidget {
  const LessonCompleteScreen({
    super.key,
    required this.xp,
    required this.perfect,
    required this.accuracy,
    required this.streak,
    required this.streakExtended,
  });

  final int xp;
  final bool perfect;
  final double accuracy;
  final int streak;
  final bool streakExtended;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget stat(String label, String value, Color color, IconData icon) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: color, size: 20),
                  const SizedBox(width: 4),
                  Text(
                    value,
                    style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 20),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: FittedBox(
                          child: Text('achukma', style: choctawStyle(96, color: theme.colorScheme.primary)),
                        ),
                      ),
                      const SpeakButton('achukma', size: 32),
                    ],
                  ),
                  Text('good, well done', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Text(
                    perfect ? 'Perfect lesson!' : 'Lesson complete!',
                    style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      stat('XP EARNED', '+$xp', AppColors.gold, Icons.bolt),
                      const SizedBox(width: 12),
                      stat('ACCURACY', '${(accuracy * 100).round()}%', AppColors.good, Icons.track_changes),
                      const SizedBox(width: 12),
                      stat('STREAK', '$streak', AppColors.clay, Icons.local_fire_department),
                    ],
                  ),
                  if (streakExtended) ...[
                    const SizedBox(height: 20),
                    Text(
                      streak <= 1 ? 'You started a streak. Come back tomorrow!' : 'Streak extended to $streak days!',
                      style: theme.textTheme.titleMedium?.copyWith(color: AppColors.clay, fontWeight: FontWeight.w700),
                    ),
                  ],
                  const Spacer(),
                  FilledButton(onPressed: () => Navigator.pop(context), child: const Text('CONTINUE')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
