import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/course.dart';
import '../models/exercise.dart';

String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The learner's saved progress: XP, streak, finished lessons, settings.
class Progress extends ChangeNotifier {
  Progress._(this._prefs);

  static const _key = 'progress_v1';
  final SharedPreferences? _prefs;

  int xp = 0;
  int streak = 0;
  int bestStreak = 0;
  String? lastActiveDay;
  int dailyGoal = 30;
  int perfectLessons = 0;

  /// Lesson settings.
  bool listeningExercises = true;
  bool speakingExercises = false;
  bool autoplaySounds = true;

  /// Speaking checks also compare the learner with downloaded native recordings.
  bool compareWithNative = true;

  final Set<String> completed = {};
  final Map<String, int> xpByDay = {};

  /// Clock override for tests.
  DateTime Function() now = DateTime.now;

  static Future<Progress> load() async {
    final prefs = await SharedPreferences.getInstance();
    final p = Progress._(prefs);
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        p._fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // Corrupt data: start fresh rather than crash.
      }
    }
    return p;
  }

  /// In-memory progress (tests, previews).
  factory Progress.memory() => Progress._(null);

  void _fromJson(Map<String, dynamic> j) {
    xp = j['xp'] as int? ?? 0;
    streak = j['streak'] as int? ?? 0;
    bestStreak = j['bestStreak'] as int? ?? 0;
    lastActiveDay = j['lastActiveDay'] as String?;
    dailyGoal = j['dailyGoal'] as int? ?? 30;
    perfectLessons = j['perfectLessons'] as int? ?? 0;
    listeningExercises = j['listening'] as bool? ?? true;
    speakingExercises = j['speaking'] as bool? ?? false;
    autoplaySounds = j['autoplay'] as bool? ?? true;
    compareWithNative = j['compare_native'] as bool? ?? true;
    completed.addAll((j['completed'] as List? ?? []).cast<String>());
    xpByDay.addAll((j['xpByDay'] as Map? ?? {}).cast<String, int>());
  }

  Map<String, dynamic> toJson() => {
    'xp': xp,
    'streak': streak,
    'bestStreak': bestStreak,
    'lastActiveDay': lastActiveDay,
    'dailyGoal': dailyGoal,
    'perfectLessons': perfectLessons,
    'listening': listeningExercises,
    'speaking': speakingExercises,
    'autoplay': autoplaySounds,
    'compare_native': compareWithNative,
    'completed': completed.toList(),
    'xpByDay': xpByDay,
  };

  Future<void> _save() async {
    notifyListeners();
    await _prefs?.setString(_key, jsonEncode(toJson()));
  }

  String get today => dayKey(now());
  String get yesterday {
    final n = now();
    return dayKey(DateTime(n.year, n.month, n.day - 1));
  }

  int get todayXp => xpByDay[today] ?? 0;

  /// The streak as it stands now (drops to 0 once a whole day is missed).
  int get currentStreak => (lastActiveDay == today || lastActiveDay == yesterday) ? streak : 0;

  bool get practicedToday => lastActiveDay == today;

  bool isUnlocked(Lesson lesson) {
    final i = allLessons.indexOf(lesson);
    return i <= 0 || completed.contains(allLessons[i - 1].id) || completed.contains(lesson.id);
  }

  Lesson? get nextLesson {
    for (final l in allLessons) {
      if (!completed.contains(l.id)) return l;
    }
    return null;
  }

  void _touchStreak() {
    if (lastActiveDay == today) return;
    streak = lastActiveDay == yesterday ? streak + 1 : 1;
    if (streak > bestStreak) bestStreak = streak;
    lastActiveDay = today;
  }

  /// Records a finished lesson (or review, when [lessonId] is null).
  Future<void> finishLesson(String? lessonId, {required int earnedXp, required bool perfect}) {
    _touchStreak();
    xp += earnedXp;
    xpByDay[today] = todayXp + earnedXp;
    if (perfect) perfectLessons++;
    if (lessonId != null) completed.add(lessonId);
    return _save();
  }

  Future<void> setLessonSettings({bool? listening, bool? speaking, bool? autoplay, bool? compareNative}) {
    compareWithNative = compareNative ?? compareWithNative;
    listeningExercises = listening ?? listeningExercises;
    speakingExercises = speaking ?? speakingExercises;
    autoplaySounds = autoplay ?? autoplaySounds;
    return _save();
  }

  /// Removes listening or speaking exercises the learner turned off.
  List<Exercise> applySettings(List<Exercise> steps) => [
    for (final e in steps)
      if (!(e is Choice && e.listen != null && !listeningExercises) && !(e is SpeakTask && !speakingExercises)) e,
  ];

  Future<void> setDailyGoal(int goal) {
    dailyGoal = goal;
    return _save();
  }

  Future<void> reset() {
    xp = 0;
    streak = 0;
    bestStreak = 0;
    lastActiveDay = null;
    perfectLessons = 0;
    completed.clear();
    xpByDay.clear();
    return _save();
  }
}

class ProgressScope extends InheritedNotifier<Progress> {
  const ProgressScope({super.key, required Progress progress, required super.child}) : super(notifier: progress);

  /// Reads progress without rebuilding when it changes (for callbacks).
  static Progress read(BuildContext context) => context.getInheritedWidgetOfExactType<ProgressScope>()!.notifier!;

  static Progress of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ProgressScope>()!.notifier!;
}
