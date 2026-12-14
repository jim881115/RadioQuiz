import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:radioquiz/data/repositories/wrong_answer_repository.dart';

void main() {
  late Database db;
  late WrongAnswerRepository repository;

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    repository = WrongAnswerRepository(db);
    await repository.initTable();
  });

  tearDown(() async {
    await db.close();
  });

  group('WrongAnswerRepository', () {
    test('initTable creates the wrong_answers table', () async {
      // Verify the table exists by querying it.
      final result = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='wrong_answers'");
      expect(result, isNotEmpty);
    });

    test('increment inserts a new record on first call', () async {
      await repository.increment('level1', 1, '法規');

      final count = await repository.getWrongCount('level1', 1);
      expect(count, 1);
    });

    test('increment increases wrong_count on subsequent calls', () async {
      await repository.increment('level1', 1, '法規');
      await repository.increment('level1', 1, '法規');
      await repository.increment('level1', 1, '法規');

      final count = await repository.getWrongCount('level1', 1);
      expect(count, 3);
    });

    test('getWrongCount returns 0 for a question with no record', () async {
      final count = await repository.getWrongCount('level1', 999);
      expect(count, 0);
    });

    test('getTopWrongQuestions returns questions ordered by wrong_count',
        () async {
      await repository.increment('level1', 1, '法規');
      await repository.increment('level1', 1, '法規');
      await repository.increment('level1', 2, '通訊');

      final top = await repository.getTopWrongQuestions('level1', limit: 5);

      expect(top.length, 2);
      // Question 1 has wrong_count=2, should be first.
      expect(top[0].questionId, 1);
      expect(top[0].wrongCount, 2);
      expect(top[1].questionId, 2);
      expect(top[1].wrongCount, 1);
    });

    test('resetLevel removes all records for the given level', () async {
      await repository.increment('level1', 1, '法規');
      await repository.increment('level1', 1, '法規');
      await repository.increment('level2', 1, '法規');

      expect(await repository.countForLevel('level1'), 1);
      await repository.resetLevel('level1');

      expect(await repository.countForLevel('level1'), 0);
      expect(await repository.getRandomWrongQuestionIds('level1'), isEmpty);
      expect(await repository.getWrongCount('level2', 1), 1);
    });

    test('samples up to ten distinct wrong questions from the selected level',
        () async {
      await repository.incrementAll('level1', [
        for (var id = 1; id <= 12; id++) (questionId: id, category: '法規'),
      ]);
      await repository.increment('level2', 13, '法規');

      final sample = await repository.getRandomWrongQuestionIds('level1');
      expect(sample.toSet(), hasLength(10));
      expect(sample.every((id) => id >= 1 && id <= 12), isTrue);
      expect(await repository.getRandomWrongQuestionIds('level2'), [13]);
    });
  });
}
