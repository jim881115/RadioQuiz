/// The mode of a quiz session.
enum QuizMode {
  /// Standard timed exam with full question count.
  exam,

  /// Short daily practice (10 questions, no timer).
  daily,

  /// Review of frequently-missed questions (no timer).
  review,
}

/// Configuration for launching a quiz session.
///
/// Passed as route arguments from [HomeScreen] to [QuizScreen].
class QuizConfig {
  /// The difficulty level (e.g. `level1`, `level2`, `level3`).
  final String level;

  /// The quiz mode.
  final QuizMode mode;

  /// Whether the countdown timer is active.
  final bool isTimed;

  const QuizConfig({
    required this.level,
    this.mode = QuizMode.exam,
    this.isTimed = true,
  });

  /// Display label for the current mode.
  String get modeLabel {
    switch (mode) {
      case QuizMode.exam:
        return '一般考試';
      case QuizMode.daily:
        return '每日一練';
      case QuizMode.review:
        return '錯題複習';
    }
  }
}
