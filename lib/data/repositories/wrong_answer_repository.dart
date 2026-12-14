import 'package:sqflite/sqflite.dart';
import 'package:radioquiz/core/constants/app_constants.dart';
import 'package:radioquiz/data/models/wrong_answer_record.dart';

/// Repository for tracking questions that have been answered incorrectly.
///
/// Uses the `wrong_answers` table inside the shared [Database] to persist
/// wrong-count and last-wrong-date per question per level.
class WrongAnswerRepository {
  final Database _db;

  /// Creates a repository backed by the given [db].
  ///
  /// The caller is responsible for calling [initTable] once before usage.
  WrongAnswerRepository(this._db);

  /// Creates the `wrong_answers` table if it does not already exist.
  Future<void> initTable() async {
    await _db.execute('''
      CREATE TABLE IF NOT EXISTS ${AppConstants.wrongAnswersTable} (
        level TEXT NOT NULL,
        question_id INTEGER NOT NULL,
        category TEXT NOT NULL,
        wrong_count INTEGER NOT NULL DEFAULT 1,
        last_wrong_date TEXT NOT NULL,
        PRIMARY KEY (level, question_id)
      )
    ''');
  }

  /// Increments the wrong count for the given [level]/[questionId].
  ///
  /// If no record exists yet, inserts one with `wrong_count = 1`.
  /// Updates the last wrong date to the current time on every call.
  Future<void> increment(String level, int questionId, String category) =>
      incrementAll(level, [(questionId: questionId, category: category)]);

  /// Persists all wrong answers from one submission in a single transaction.
  Future<void> incrementAll(
    String level,
    List<({int questionId, String category})> answers,
  ) async {
    if (answers.isEmpty) return;

    final now = DateTime.now().toIso8601String();
    final batch = _db.batch();

    for (final answer in answers) {
      batch.rawInsert('''
      INSERT INTO ${AppConstants.wrongAnswersTable}
        (level, question_id, category, wrong_count, last_wrong_date)
      VALUES (?, ?, ?, 1, ?)
      ON CONFLICT(level, question_id) DO UPDATE SET
        wrong_count = wrong_count + 1,
        last_wrong_date = ?
    ''', [level, answer.questionId, answer.category, now, now]);
    }
    await batch.commit(noResult: true);
  }

  /// Counts distinct wrong-answer records for [level].
  Future<int> countForLevel(String level) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) FROM ${AppConstants.wrongAnswersTable} WHERE level = ?',
      [level],
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  /// Samples wrong questions for [level] without replacement.
  Future<List<int>> getRandomWrongQuestionIds(String level,
      {int limit = 10}) async {
    final rows = await _db.query(
      AppConstants.wrongAnswersTable,
      columns: ['question_id'],
      where: 'level = ?',
      whereArgs: [level],
      orderBy: 'RANDOM()',
      limit: limit,
    );
    return rows.map((row) => row['question_id'] as int).toList();
  }

  /// Returns the top [limit] questions with the highest wrong count for [level].
  Future<List<WrongAnswerRecord>> getTopWrongQuestions(
    String level, {
    int limit = 10,
  }) async {
    final maps = await _db.query(
      AppConstants.wrongAnswersTable,
      where: 'level = ?',
      whereArgs: [level],
      orderBy: 'wrong_count DESC, last_wrong_date DESC',
      limit: limit,
    );
    return maps.map((m) => WrongAnswerRecord.fromMap(m)).toList();
  }

  /// Returns the most recently wrong-answered [limit] questions for [level].
  Future<List<WrongAnswerRecord>> getRecentWrongQuestions(
    String level, {
    int limit = 10,
  }) async {
    final maps = await _db.query(
      AppConstants.wrongAnswersTable,
      where: 'level = ?',
      whereArgs: [level],
      orderBy: 'last_wrong_date DESC',
      limit: limit,
    );
    return maps.map((m) => WrongAnswerRecord.fromMap(m)).toList();
  }

  /// Returns the wrong count for a single (level, questionId) combination,
  /// or `0` if no record exists.
  Future<int> getWrongCount(String level, int questionId) async {
    final maps = await _db.query(
      AppConstants.wrongAnswersTable,
      columns: ['wrong_count'],
      where: 'level = ? AND question_id = ?',
      whereArgs: [level, questionId],
    );
    if (maps.isEmpty) return 0;
    return maps.first['wrong_count'] as int;
  }

  /// Deletes all wrong-answer records for the given [level].
  Future<void> resetLevel(String level) async {
    await _db.delete(
      AppConstants.wrongAnswersTable,
      where: 'level = ?',
      whereArgs: [level],
    );
  }
}
