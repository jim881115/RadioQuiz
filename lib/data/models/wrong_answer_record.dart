/// A record of a question answered incorrectly.
///
/// Maps to the `wrong_answers` table in the shared database.
class WrongAnswerRecord {
  /// The difficulty level (e.g. `level1`, `level2`, `level3`).
  final String level;

  /// The original question ID from the question bank.
  final int questionId;

  /// Question category, e.g. "無線電規章與相關法規".
  final String category;

  /// Number of times this question was answered incorrectly.
  final int wrongCount;

  /// Most recent date/time this question was answered incorrectly.
  final DateTime lastWrongDate;

  const WrongAnswerRecord({
    required this.level,
    required this.questionId,
    required this.category,
    required this.wrongCount,
    required this.lastWrongDate,
  });

  /// Creates a [WrongAnswerRecord] from a database row [map].
  factory WrongAnswerRecord.fromMap(Map<String, dynamic> map) {
    return WrongAnswerRecord(
      level: map['level'] as String,
      questionId: map['question_id'] as int,
      category: map['category'] as String,
      wrongCount: map['wrong_count'] as int,
      lastWrongDate: DateTime.parse(map['last_wrong_date'] as String),
    );
  }
}
