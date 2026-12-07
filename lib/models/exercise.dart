/// The kinds of steps a lesson is made of.
library;

sealed class Exercise {
  const Exercise();
}

/// A teaching card. No answer needed.
class InfoCard extends Exercise {
  const InfoCard({required this.title, this.big, this.subtitle, this.body, this.isNew = false});
  final String title;
  final String? big;
  final String? subtitle;
  final String? body;

  /// Shows a "New" badge (used to introduce a syllable or word).
  final bool isNew;
}

/// Pick one option.
class Choice extends Exercise {
  const Choice({
    required this.prompt,
    required this.options,
    required this.correct,
    this.big,
    this.bigIsTarget = true,
    this.targetOptions = false,
    this.note,
    this.listen,
  });
  final String prompt;

  /// Choctaw text to play aloud as the question ("What do you hear?").
  final String? listen;
  final String? big;
  /// Whether [big] is Choctaw (shown large, with a speaker) or an English prompt.
  final bool bigIsTarget;
  final List<String> options;
  final int correct;
  /// Whether the options are Choctaw letters or words (shown large, with speakers).
  final bool targetOptions;

  /// Shown after answering.
  final String? note;
}

/// Tap matching pairs: left is Choctaw, right is the meaning or sound.
class MatchPairs extends Exercise {
  const MatchPairs({required this.pairs, this.prompt = 'Tap the matching pairs'});
  final String prompt;
  final List<(String, String)> pairs;
}

/// Spell a word by tapping letter tiles in order.
class BuildWord extends Exercise {
  const BuildWord({required this.english, required this.answer, required this.tiles, this.hint});
  final String english;
  /// Optional pronunciation guide shown under the meaning.
  final String? hint;
  final List<String> answer;
  final List<String> tiles;
}

/// Say a letter sound, word or phrase out loud after hearing it.
///
/// The learner records themselves; the on-device checker compares the
/// recording with the expected word and with other words in the course.
class SpeakTask extends Exercise {
  const SpeakTask({required this.text, this.hint, this.english});
  final String text;

  /// Optional guide shown under the text, e.g. 'ch as in "church"'.
  final String? hint;
  final String? english;
}
