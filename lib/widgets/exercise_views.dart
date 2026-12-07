import 'dart:math';

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../audio/dictionary.dart';
import '../audio/native_audio.dart';
import '../data/alphabet.dart';
import '../data/vocab.dart';
import '../models/exercise.dart';
import '../speech/recognizer.dart';
import '../speech/references.dart';
import '../state/progress.dart';
import '../theme.dart';
import 'hear_online.dart';
import 'speaker.dart';

/// Common interface the lesson screen uses to check any exercise.
abstract class ExerciseViewState<T extends StatefulWidget> extends State<T> {
  bool get ready;
  Future<bool> evaluate();

  /// Shown under "Correct answer" when the learner gets it wrong.
  String? get correction => null;

  /// Extra teaching note shown after checking.
  String? get note => null;

  /// Set once checked; views stop accepting input.
  bool locked = false;
}

Widget buildExerciseView(Exercise e, GlobalKey key, VoidCallback onChanged) => switch (e) {
  InfoCard() => InfoCardView(key: key, card: e),
  Choice() => ChoiceView(key: key, ex: e, onChanged: onChanged),
  MatchPairs() => MatchView(key: key, ex: e, onChanged: onChanged),
  BuildWord() => BuildWordView(key: key, ex: e, onChanged: onChanged),
  SpeakTask() => SpeakView(key: key, ex: e, onChanged: onChanged),
};

class _Prompt extends StatelessWidget {
  const _Prompt(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Text(text, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
  );
}

// ---------------------------------------------------------------- Info card

class InfoCardView extends StatefulWidget {
  const InfoCardView({super.key, required this.card});
  final InfoCard card;
  @override
  State<InfoCardView> createState() => _InfoCardViewState();
}

class _InfoCardViewState extends ExerciseViewState<InfoCardView> {
  @override
  void initState() {
    super.initState();
    final big = widget.card.big;
    if (widget.card.isNew && big != null) Sound.autoPlay(big.split('\n').first);
  }

  @override
  bool get ready => true;
  @override
  Future<bool> evaluate() async => true;

  @override
  Widget build(BuildContext context) {
    final c = widget.card;
    final scheme = Theme.of(context).colorScheme;
    final lines = c.big?.split('\n') ?? const [];
    final longest = lines.fold<int>(0, (m, l) => max(m, l.runes.length));
    final bigSize = longest > 14 ? 30.0 : (lines.length > 1 || longest > 7 ? 40.0 : (longest > 3 ? 56.0 : 96.0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (c.isNew)
              Container(
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(20)),
                child: const Text(
                  'NEW',
                  style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 12),
                ),
              ),
            Expanded(
              child: Text(
                c.title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (c.big != null)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                for (final l in lines)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          l,
                          textAlign: TextAlign.center,
                          style: choctawStyle(bigSize, color: scheme.onPrimaryContainer),
                        ),
                      ),
                      if (Sound.has(l)) ...[
                        const SizedBox(width: 8),
                        SpeakButton(l, size: lines.length > 1 ? 26 : 32, filled: lines.length == 1),
                      ],
                    ],
                  ),
                if (c.subtitle != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    c.subtitle!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(color: scheme.primary, fontWeight: FontWeight.w700),
                  ),
                ],
              ],
            ),
          ),
        if (c.body != null) ...[
          const SizedBox(height: 20),
          Text(c.body!, style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5)),
          ListenChips(c.body!),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- Choice

class ChoiceView extends StatefulWidget {
  const ChoiceView({super.key, required this.ex, required this.onChanged});
  final Choice ex;
  final VoidCallback onChanged;
  @override
  State<ChoiceView> createState() => _ChoiceViewState();
}

class _ChoiceViewState extends ExerciseViewState<ChoiceView> {
  @override
  void initState() {
    super.initState();
    final listen = widget.ex.listen;
    if (listen != null) Sound.play(listen);
  }

  int? selected;

  @override
  bool get ready => selected != null;
  @override
  Future<bool> evaluate() async => selected == widget.ex.correct;
  @override
  String? get correction => widget.ex.options[widget.ex.correct];
  @override
  String? get note => widget.ex.note;

  /// True when the learner must pick a symbol by its sound (heard, or written in Latin letters).
  bool get _soundIsTheQuestion => widget.ex.listen != null || (widget.ex.big != null && !widget.ex.bigIsTarget);

  @override
  Widget build(BuildContext context) {
    final ex = widget.ex;
    final scheme = Theme.of(context).colorScheme;
    Widget option(int i) {
      final isSel = selected == i;
      final showRight = locked && i == ex.correct;
      final showWrong = locked && isSel && i != ex.correct;
      final border = showRight
          ? AppColors.good
          : showWrong
          ? AppColors.bad
          : isSel
          ? scheme.secondary
          : scheme.outlineVariant;
      return Material(
        color: isSel ? scheme.secondaryContainer.withValues(alpha: 0.6) : scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border, width: isSel || showRight ? 3 : 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: locked
              ? null
              : () {
                  setState(() => selected = i);
                  widget.onChanged();
                },
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: ex.targetOptions ? 10 : 18),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    ex.options[i],
                    textAlign: ex.targetOptions ? TextAlign.center : TextAlign.start,
                    style: ex.targetOptions
                        ? choctawStyle(ex.options[i].runes.length > 9 ? 20 : (ex.options[i].runes.length > 3 ? 26 : 40))
                        : Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              // Listening would give the answer away in sound exercises, so there it appears after checking.
              if (ex.targetOptions && Sound.has(ex.options[i]) && (locked || !_soundIsTheQuestion))
                Positioned(top: 4, right: 4, child: SpeakButton(ex.options[i], size: 20, compact: true)),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Prompt(ex.prompt),
        if (ex.listen != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Center(
              child: SizedBox(
                width: 96,
                height: 96,
                child: IconButton.filled(
                  onPressed: () => Sound.play(ex.listen!),
                  icon: const Icon(Icons.volume_up_rounded, size: 48),
                  tooltip: 'Play again',
                ),
              ),
            ),
          ),
        if (ex.big != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    ex.big!,
                    textAlign: TextAlign.center,
                    style: ex.bigIsTarget
                        ? choctawStyle(ex.big!.runes.length > 14 ? 30 : (ex.big!.runes.length > 6 ? 44 : 80), color: scheme.primary)
                        : choctawStyle(44, color: scheme.primary, weight: FontWeight.w700).copyWith(letterSpacing: 2),
                  ),
                ),
                if (ex.bigIsTarget && Sound.has(ex.big!)) ...[
                  const SizedBox(width: 8),
                  SpeakButton(ex.big!, size: 30, filled: true),
                ],
              ],
            ),
          ),
        if (ex.targetOptions)
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 2.0,
            children: [for (var i = 0; i < ex.options.length; i++) option(i)],
          )
        else
          for (var i = 0; i < ex.options.length; i++)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: option(i)),
      ],
    );
  }
}

// ---------------------------------------------------------------- Match pairs

class MatchView extends StatefulWidget {
  const MatchView({super.key, required this.ex, required this.onChanged});
  final MatchPairs ex;
  final VoidCallback onChanged;
  @override
  State<MatchView> createState() => _MatchViewState();
}

class _MatchViewState extends ExerciseViewState<MatchView> {
  late final List<int> left = List.generate(widget.ex.pairs.length, (i) => i)..shuffle();
  late final List<int> right = List.generate(widget.ex.pairs.length, (i) => i)..shuffle();
  final Set<int> matched = {};
  int? selLeft, selRight;
  int? wrongLeft, wrongRight;

  @override
  bool get ready => matched.length == widget.ex.pairs.length;
  @override
  Future<bool> evaluate() async => true;

  void _tap(bool isLeft, int pair) {
    if (locked || matched.contains(pair)) return;
    setState(() {
      wrongLeft = wrongRight = null;
      if (isLeft) {
        selLeft = pair;
      } else {
        selRight = pair;
      }
      if (selLeft != null && selRight != null) {
        if (selLeft == selRight) {
          matched.add(selLeft!);
        } else {
          wrongLeft = selLeft;
          wrongRight = selRight;
        }
        selLeft = selRight = null;
      }
    });
    widget.onChanged();
  }

  Widget _tile(bool isLeft, int pair) {
    final scheme = Theme.of(context).colorScheme;
    final text = isLeft ? widget.ex.pairs[pair].$1 : widget.ex.pairs[pair].$2;
    final done = matched.contains(pair);
    final sel = isLeft ? selLeft == pair : selRight == pair;
    final wrong = isLeft ? wrongLeft == pair : wrongRight == pair;
    final color = done
        ? AppColors.good
        : wrong
        ? AppColors.bad
        : sel
        ? scheme.secondary
        : scheme.outlineVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: done ? 0.45 : 1,
        child: Material(
          color: sel ? scheme.secondaryContainer.withValues(alpha: 0.6) : scheme.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: color, width: sel ? 3 : 2),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _tap(isLeft, pair),
            child: SizedBox(
              height: 64,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          text,
                          textAlign: TextAlign.center,
                          style: isLeft
                              ? choctawStyle(text.runes.length > 9 ? 17 : (text.runes.length > 3 ? 22 : 30))
                              : Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (isLeft && Sound.has(text)) SpeakButton(text, size: 20, compact: true),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Prompt(widget.ex.prompt),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Column(children: [for (final i in left) _tile(true, i)])),
            const SizedBox(width: 12),
            Expanded(child: Column(children: [for (final i in right) _tile(false, i)])),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Build a word

class BuildWordView extends StatefulWidget {
  const BuildWordView({super.key, required this.ex, required this.onChanged});
  final BuildWord ex;
  final VoidCallback onChanged;
  @override
  State<BuildWordView> createState() => _BuildWordViewState();
}

class _BuildWordViewState extends ExerciseViewState<BuildWordView> {
  final List<int> chosen = [];

  @override
  bool get ready => chosen.isNotEmpty;
  @override
  Future<bool> evaluate() async {
    final got = [for (final i in chosen) widget.ex.tiles[i]];
    return got.join() == widget.ex.answer.join();
  }

  @override
  String? get correction => widget.ex.answer.join();

  Widget _tile(String glyph, VoidCallback? onTap, {bool ghost = false}) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: ghost ? scheme.surfaceContainerHigh : scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: locked ? null : onTap,
        child: SizedBox(
          width: 58,
          height: 64,
          child: ghost
              ? null
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(glyph, style: choctawStyle(30)),
                  ],
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.ex;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Prompt('Spell this word in Choctaw'),
        Text(
          '"${ex.english}"',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800),
        ),
        Row(
          children: [
            if (ex.hint != null)
              Text(ex.hint!, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.onSurfaceVariant)),
            // Hearing the word before answering would give the spelling away.
            if (locked && Sound.has(ex.answer.join())) SpeakButton(ex.answer.join(), size: 24),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          constraints: const BoxConstraints(minHeight: 96),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outlineVariant, width: 2)),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in chosen)
                _tile(ex.tiles[i], () {
                  setState(() => chosen.remove(i));
                  widget.onChanged();
                }),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < ex.tiles.length; i++)
              chosen.contains(i)
                  ? _tile(ex.tiles[i], null, ghost: true)
                  : _tile(ex.tiles[i], () {
                      setState(() => chosen.add(i));
                      widget.onChanged();
                    }),
          ],
        ),
      ],
    );
  }
}

/// Small helper used by screens: a random sample.
List<T> sample<T>(List<T> list, int n, [Random? rnd]) => (list.toList()..shuffle(rnd)).take(n).toList();

// ---------------------------------------------------------------- Speak

class SpeakView extends StatefulWidget {
  const SpeakView({super.key, required this.ex, required this.onChanged});
  final SpeakTask ex;
  final VoidCallback onChanged;
  @override
  State<SpeakView> createState() => _SpeakViewState();
}

class _SpeakViewState extends ExerciseViewState<SpeakView> {
  AudioRecorder? _rec;
  bool recording = false;
  String? mine;
  bool skipped = false;
  String? problem;
  bool checkingSpeech = false;
  SpeechCheck? heard;

  @override
  void initState() {
    super.initState();
    Sound.autoPlay(widget.ex.text);
  }

  bool get _single => splitLetters(widget.ex.text).length == 1;

  /// Other Choctaw texts the recording is compared against.
  List<String> get _others {
    if (_single) return ChoctawSpeech.letterRivals(widget.ex.text);
    return {for (final w in allWords) w.choctaw, for (final l in alphabet) ?l.example}.toList();
  }

  Future<void> _score(String path) async {
    setState(() {
      checkingSpeech = true;
      heard = null;
    });
    SpeechCheck? r;
    try {
      // A word passes when it is among the best 8 of about 70 words; a letter when it is
      // among the best 4 of its group (9 vowels or 15 consonants). See tool/speech/README.md.
      // With native recordings of the word and of at least 15 other course words, the
      // word is compared with those words only, and with their recordings too.
      var others = _others, pass = _single ? 4 : 8;
      Map<String, RefEmissions>? refs;
      final native = NativeAudio.instance.references;
      final target = widget.ex.text;
      if (!_single && ProgressScope.of(context).compareWithNative && native.containsKey(audioKey(target))) {
        final withRef = [for (final o in others) if (o != target && native.containsKey(audioKey(o))) o];
        if (withRef.length >= 15) {
          pass = max(3, (pass * (withRef.length + 1) / (others.length + 1)).round());
          others = withRef;
          refs = {for (final t in [target, ...withRef]) t: native[audioKey(t)]!};
        }
      }
      r = await ChoctawSpeech.check(path, target, others, passRank: pass, refs: refs);
    } catch (_) {
      r = null; // Recognizer unavailable: fall back to listening and comparing.
    }
    if (!mounted) return;
    setState(() {
      checkingSpeech = false;
      heard = r;
    });
    widget.onChanged();
  }

  @override
  void dispose() {
    _rec?.dispose();
    super.dispose();
  }

  @override
  bool get ready => (mine != null && !checkingSpeech) || skipped;

  @override
  Future<bool> evaluate() async => skipped || (heard?.passed ?? true);

  @override
  String? get note {
    if (skipped) return 'Skipped. You can turn speaking exercises off in Lesson settings.';
    final h = heard;
    if (h == null) return 'Compare your recording with the voice. Say it again until it feels natural.';
    if (h.tooQuiet) return "I couldn't hear you. Hold the device closer and speak up, or tap CAN'T SPEAK NOW.";
    final what = h.heard.isEmpty ? '' : ' I heard something like "${h.heard}".';
    return h.passed
        ? 'That sounded like "${widget.ex.text}".$what'
        : 'That sounded closer to another word.$what Listen to the voice and try again.';
  }

  Future<void> _toggle() async {
    if (locked) return;
    try {
      final rec = _rec ??= AudioRecorder();
      if (recording) {
        final path = await rec.stop();
        setState(() {
          recording = false;
          mine = path;
        });
        widget.onChanged();
        if (path != null) {
          Sound.playFile(path);
          _score(path);
        }
        return;
      }
      if (!await rec.hasPermission()) {
        setState(() => problem = 'Microphone access is off. Allow it in your device settings, or skip for now.');
        return;
      }
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}${Platform.pathSeparator}chahta_say.wav';
      await rec.start(const RecordConfig(encoder: AudioEncoder.wav, numChannels: 1, sampleRate: 16000), path: path);
      setState(() {
        recording = true;
        problem = null;
        heard = null;
      });
    } catch (e) {
      setState(() {
        recording = false;
        problem = 'Could not use the microphone on this device. You can skip this one.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.ex;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Prompt('Say it out loud'),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                ex.text,
                textAlign: TextAlign.center,
                style: choctawStyle(ex.text.runes.length > 12 ? 34 : (ex.text.runes.length > 3 ? 48 : 80), color: scheme.primary),
              ),
            ),
            const SizedBox(width: 8),
            SpeakButton(ex.text, size: 30, filled: true),
          ],
        ),
        Text(
          [if (ex.english != null) '"${ex.english}"', ?ex.hint].join('  ·  '),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        HearOnlineButton(ex.text),
        const SizedBox(height: 20),
        Center(
          child: SizedBox(
            width: 96,
            height: 96,
            child: IconButton.filled(
              onPressed: locked || skipped ? null : _toggle,
              style: IconButton.styleFrom(backgroundColor: recording ? AppColors.bad : scheme.primary),
              icon: Icon(recording ? Icons.stop_rounded : Icons.mic_rounded, size: 48),
              tooltip: recording ? 'Stop' : 'Record yourself',
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          recording
              ? 'Recording… tap to stop'
              : checkingSpeech
              ? 'Checking your pronunciation…'
              : (mine == null ? 'Tap the microphone and say it' : 'Tap again to re-record'),
          textAlign: TextAlign.center,
          style: TextStyle(color: recording ? AppColors.bad : scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
        ),
        if (mine != null && !recording)
          Center(
            child: TextButton.icon(
              onPressed: () => Sound.playFile(mine!),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Play my recording'),
            ),
          ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              problem!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.bad),
            ),
          ),
        const SizedBox(height: 8),
        if (!locked && mine == null)
          Center(
            child: TextButton(
              onPressed: () {
                setState(() => skipped = true);
                widget.onChanged();
              },
              child: const Text("CAN'T SPEAK NOW"),
            ),
          ),
      ],
    );
  }
}
