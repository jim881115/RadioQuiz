import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:radioquiz/core/constants/app_constants.dart';
import 'package:radioquiz/core/constants/ui_constants.dart';
import 'package:radioquiz/data/models/question.dart';
import 'package:radioquiz/data/models/wrong_answer_record.dart';
import 'package:radioquiz/data/repositories/question_repository.dart';
import 'package:radioquiz/data/repositories/image_repository.dart';
import 'package:radioquiz/data/repositories/wrong_answer_repository.dart';
import 'package:radioquiz/features/quiz/models/quiz_config.dart';
import 'package:radioquiz/features/quiz/screens/quiz_screen.dart';
import 'package:radioquiz/features/quiz/screens/results_screen.dart';
import 'package:radioquiz/features/quiz/viewmodels/quiz_viewmodel.dart';
import 'package:radioquiz/features/quiz/widgets/question_nav_bar.dart';
import 'package:radioquiz/main.dart';
import 'package:radioquiz/shared/widgets/error_view.dart';

/// A [QuizController] that does nothing on [load], allowing tests to
/// pre-configure the exact [QuizState] without side effects.
class _SilentQuizController extends QuizController {
  _SilentQuizController(
    super.questionRepository,
    super.imageRepository,
    super.wrongAnswerRepository,
  );

  @override
  Future<void> load(QuizConfig config) async {
    // No-op: prevent initState from overriding the test state.
  }
}

/// Creates a [ProviderScope] wrapping [QuizScreen] with a [QuizController]
/// whose state is pre-configured to [state].
///
/// The [level] argument must match the argument passed to [QuizScreen].
ProviderScope buildQuizApp(QuizState state,
    {String level = 'level1', required WrongAnswerRepository wrongAnswerRepo}) {
  final questionRepo = QuestionRepository();
  final imageRepo = ImageRepository();
  final controller =
      _SilentQuizController(questionRepo, imageRepo, wrongAnswerRepo);

  // ignore: invalid_use_of_protected_member
  controller.state = state;

  return ProviderScope(
    overrides: [
      quizControllerProvider.overrideWith((ref, _) => controller),
    ],
    child: MaterialApp(
      home: Builder(
        builder: (context) {
          UIConstants().init(context);
          return QuizScreen(config: QuizConfig(level: level));
        },
      ),
      routes: {
        '/results': (context) => const Scaffold(
              body: Center(child: Text('Results Page')),
            ),
      },
    ),
  );
}

/// Sample question used across loading and navigation tests.
Question sampleQuestion({int id = 1, int answerIndex = 0}) {
  return Question(
    id: id,
    type: 'Test Category',
    questionId: id,
    question: 'Sample test question $id?',
    options: ['Answer A', 'Answer B', 'Answer C', 'Answer D'],
    answerIndex: answerIndex,
    hasImage: false,
  );
}

class _SessionQuestionRepository extends QuestionRepository {
  _SessionQuestionRepository(this._nextQuestions);

  final Future<List<Question>> Function() _nextQuestions;

  @override
  Future<List<Question>> fetchQuestions(String level) => _nextQuestions();

  @override
  Future<List<Question>> fetchQuestionsByIds(
      String level, List<int> ids) async {
    return ids.map((id) => sampleQuestion(id: id)).toList();
  }

  @override
  Future<List<Question>> fetchRandomQuestions(
    String level, {
    required int limit,
    required List<int> excludedIds,
  }) async =>
      [];
}

class _SessionWrongAnswerRepository extends WrongAnswerRepository {
  _SessionWrongAnswerRepository(super.db);

  int writtenWrongAnswers = 0;
  Future<void>? pendingWrite;

  @override
  Future<int> countForLevel(String level) async => 1;

  @override
  Future<List<int>> getRandomWrongQuestionIds(String level,
          {int limit = 10}) async =>
      [2];

  @override
  Future<void> incrementAll(
    String level,
    List<({int questionId, String category})> answers,
  ) async {
    if (answers.isEmpty) return;
    await pendingWrite;
    writtenWrongAnswers += answers.length;
  }

  @override
  Future<List<WrongAnswerRecord>> getTopWrongQuestions(
    String level, {
    int limit = 10,
  }) async {
    return [
      WrongAnswerRecord(
        level: level,
        questionId: 3,
        category: 'Test Category',
        wrongCount: 1,
        lastWrongDate: DateTime(2025),
      ),
    ];
  }
}

void main() {
  late WrongAnswerRepository wrongAnswerRepo;
  late _SessionWrongAnswerRepository sessionWrongAnswerRepo;
  late Database db;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    wrongAnswerRepo = WrongAnswerRepository(db);
    await wrongAnswerRepo.initTable();
  });

  setUp(() {
    sessionWrongAnswerRepo = _SessionWrongAnswerRepository(db);
  });

  tearDownAll(() async => db.close());

  Widget buildSessionApp(
    QuestionRepository questions, {
    DateTime Function()? now,
  }) {
    ImageRepository.seedCache('level1', {});
    addTearDown(ImageRepository.resetCache);
    return ProviderScope(
      overrides: [
        quizNowProvider.overrideWithValue(
          now ?? TestWidgetsFlutterBinding.instance.clock.now,
        ),
        questionRepositoryProvider.overrideWithValue(questions),
        wrongAnswerRepositoryProvider.overrideWithValue(
          sessionWrongAnswerRepo,
        ),
      ],
      child: const QuizApp(),
    );
  }

  Future<void> openQuiz(WidgetTester tester, String label) async {
    await tester.tap(find.text('Level 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  for (final (label, questionId) in [('每日一練', 2), ('錯題複習', 3)]) {
    testWidgets('leaving a timed exam keeps $label active', (tester) async {
      var questionIdToLoad = 0;
      await tester.pumpWidget(buildSessionApp(_SessionQuestionRepository(
        () async => [sampleQuestion(id: ++questionIdToLoad)],
      )));
      await openQuiz(tester, '一般考試');
      expect(find.text('40:00'), findsOneWidget);
      await tester.tap(find.text('2'));
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('放棄作答'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));

      expect(find.byType(ResultsScreen), findsNothing);
      expect(find.text('Sample test question $questionId?'), findsOneWidget);
      await tester.tap(find.text('結束作答'));
      await tester.pumpAndSettle();
      expect(find.text('還有 1 題未作答'), findsOneWidget);
      await tester.tap(find.text('繼續作答'));
      await tester.pumpAndSettle();
      expect(find.byType(ResultsScreen), findsNothing);
      await tester.tap(find.text('結束作答'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('交卷'));
      await tester.pumpAndSettle();

      final results = tester.widget<ResultsScreen>(find.byType(ResultsScreen));
      expect(find.text('Quiz Results'), findsOneWidget);
      expect(find.text('答對題數: 0 / 1', findRichText: true), findsOneWidget);
      expect(find.textContaining('合格標準'), findsNothing);
      expect(results.quizState.questions.single.questionId, questionId);
      expect(results.quizState.selectedAnswers, [null]);
    });
  }

  for (final label in ['一般考試', '每日一練', '錯題複習']) {
    testWidgets('$label requires confirmation before abandoning an active quiz',
        (tester) async {
      final isReview = label == '錯題複習';
      await tester.pumpWidget(buildSessionApp(_SessionQuestionRepository(
        () async => [sampleQuestion()],
      )));
      await openQuiz(tester, label);
      await tester.tap(find.text('2'));
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(isReview ? '離開錯題複習？' : '放棄本次作答？'), findsOneWidget);
      if (isReview) {
        expect(find.text('離開後，本次複習的作答進度不會保留。'), findsOneWidget);
      }
      await tester.tap(find.text(isReview ? '繼續複習' : '繼續作答'));
      await tester.pumpAndSettle();

      final navBar = tester.widget<QuestionNavBar>(find.byType(QuestionNavBar));
      expect(navBar.answerStates, [1]);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(isReview ? '離開複習' : '放棄作答'));
      await tester.pumpAndSettle();

      expect(find.text('選擇練習模式'), findsOneWidget);
      expect(find.byType(QuizScreen), findsNothing);
      expect(find.byType(ResultsScreen), findsNothing);
      expect(sessionWrongAnswerRepo.writtenWrongAnswers, 0);
    });
  }

  testWidgets('time runs out while the abandon dialog is open', (tester) async {
    await tester.pumpWidget(buildSessionApp(_SessionQuestionRepository(
      () async => [sampleQuestion()],
    )));
    await openQuiz(tester, '一般考試');
    await tester.tap(find.widgetWithText(ElevatedButton, '2'));
    await tester.pump(Duration(seconds: AppConstants.quizDuration - 2));
    expect(find.text('0:02'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('放棄本次作答？'), findsOneWidget);

    final write = Completer<void>();
    sessionWrongAnswerRepo.pendingWrite = write.future;
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(ResultsScreen), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.binding.handlePopRoute();

    write.complete();
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    final results = tester.widget<ResultsScreen>(find.byType(ResultsScreen));
    expect(results.quizState.remainingTime, 0);
    expect(results.quizState.selectedAnswers, [1]);
    expect(sessionWrongAnswerRepo.writtenWrongAnswers, 1);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('選擇練習模式'), findsOneWidget);
    expect(find.byType(QuizScreen), findsNothing);
  });

  testWidgets(
      'resuming recalculates from the original deadline and submits once',
      (tester) async {
    var now = DateTime.utc(2026);
    await tester.pumpWidget(buildSessionApp(
      _SessionQuestionRepository(() async => [sampleQuestion()]),
      now: () => now,
    ));
    await openQuiz(tester, '一般考試');
    await tester.tap(find.widgetWithText(ElevatedButton, '2'));
    await tester.pump();

    void resumeAfter(Duration elapsed) {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      now = now.add(elapsed);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    }

    resumeAfter(const Duration(seconds: 45, milliseconds: 500));
    await tester.pump();
    expect(find.text('39:15'), findsOneWidget);

    await tester.tap(find.text('結束作答'));
    await tester.pumpAndSettle();
    expect(find.text('確認交卷？'), findsOneWidget);

    final write = Completer<void>();
    sessionWrongAnswerRepo.pendingWrite = write.future;
    resumeAfter(const Duration(minutes: 40));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    resumeAfter(const Duration(seconds: 1));
    write.complete();
    await tester.pumpAndSettle();
    final results = tester.widget<ResultsScreen>(find.byType(ResultsScreen));
    expect(results.quizState.remainingTime, 0);
    expect(results.quizState.selectedAnswers, [1]);
    expect(sessionWrongAnswerRepo.writtenWrongAnswers, 1);
  });

  testWidgets(
      'manual submission waits for storage and can retry a failed write',
      (tester) async {
    await tester.pumpWidget(buildSessionApp(_SessionQuestionRepository(
      () async => [sampleQuestion()],
    )));
    await openQuiz(tester, '一般考試');
    await tester.tap(find.widgetWithText(ElevatedButton, '2'));
    await tester.pump();

    final write = Completer<void>();
    sessionWrongAnswerRepo.pendingWrite = write.future;
    await tester.tap(find.text('結束作答'));
    await tester.pumpAndSettle();
    expect(find.text('已完成所有題目。'), findsOneWidget);
    await tester.tap(find.text('交卷'));
    await tester.pump();
    await tester.pump(const Duration(seconds: AppConstants.quizDuration));

    expect(find.byType(ResultsScreen), findsNothing);
    write.completeError(StateError('Write failed'));
    await tester.pumpAndSettle();
    expect(find.byType(ResultsScreen), findsNothing);
    expect(sessionWrongAnswerRepo.writtenWrongAnswers, 0);

    sessionWrongAnswerRepo.pendingWrite = null;
    await tester.tap(find.text('重新交卷'));
    await tester.pumpAndSettle();
    expect(find.byType(ResultsScreen), findsOneWidget);
    expect(sessionWrongAnswerRepo.writtenWrongAnswers, 1);
  });

  testWidgets('a load completed after leaving an exam cannot replace practice',
      (tester) async {
    final examQuestions = Completer<List<Question>>();
    var loadingExam = true;
    await tester.pumpWidget(buildSessionApp(_SessionQuestionRepository(() {
      if (loadingExam) return examQuestions.future;
      return Future.value([sampleQuestion(id: 2)]);
    })));
    await tester.tap(find.text('Level 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('一般考試'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    loadingExam = false;
    await tester.tap(find.text('每日一練'));
    await tester.pumpAndSettle();
    examQuestions.complete([sampleQuestion()]);
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(ResultsScreen), findsNothing);
    expect(find.text('Sample test question 2?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows CircularProgressIndicator when isLoading', (tester) async {
    final state = QuizState(isLoading: true, questions: []);
    await tester
        .pumpWidget(buildQuizApp(state, wrongAnswerRepo: wrongAnswerRepo));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows ErrorView with retry button when error is set',
      (tester) async {
    final state = QuizState(
      isLoading: false,
      questions: [],
      error: 'Network error',
    );
    await tester
        .pumpWidget(buildQuizApp(state, wrongAnswerRepo: wrongAnswerRepo));

    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.text('重試'), findsOneWidget);
  });

  testWidgets('displays question text when questions are loaded',
      (tester) async {
    final state = QuizState(
      isLoading: false,
      questions: List.generate(
        3,
        (i) => sampleQuestion(id: i + 1),
      ),
      selectedAnswers: List<int?>.filled(3, null),
      remainingTime: AppConstants.quizDuration,
    );
    await tester
        .pumpWidget(buildQuizApp(state, wrongAnswerRepo: wrongAnswerRepo));

    expect(find.text('Sample test question 1?'), findsOneWidget);
  });

  testWidgets('shows question index indicator', (tester) async {
    final state = QuizState(
      isLoading: false,
      questions: List.generate(
        3,
        (i) => sampleQuestion(id: i + 1),
      ),
      selectedAnswers: List<int?>.filled(3, null),
      remainingTime: AppConstants.quizDuration,
    );
    await tester
        .pumpWidget(buildQuizApp(state, wrongAnswerRepo: wrongAnswerRepo));

    expect(find.text('1 / 3'), findsOneWidget);
  });

  testWidgets('tapping answer button records the selection', (tester) async {
    final state = QuizState(
      isLoading: false,
      questions: [sampleQuestion()],
      selectedAnswers: [null],
      remainingTime: AppConstants.quizDuration,
    );
    await tester
        .pumpWidget(buildQuizApp(state, wrongAnswerRepo: wrongAnswerRepo));

    // Tap answer button with label "2" (index 1).
    await tester.tap(find.text('2'));
    await tester.pump();

    // The button should still be present (answer recorded in controller).
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Sample test question 1?'), findsOneWidget);
  });

  testWidgets('swiping over answer buttons changes questions without answering',
      (tester) async {
    await tester.pumpWidget(buildQuizApp(
      QuizState(
        questions: [sampleQuestion(id: 1), sampleQuestion(id: 2)],
        selectedAnswers: [null, null],
      ),
      wrongAnswerRepo: wrongAnswerRepo,
    ));

    final answerButton = find.widgetWithText(ElevatedButton, '2');
    final nav = find.byType(QuestionNavBar);
    for (final (offset, index) in [
      (100.0, 0),
      (-100.0, 1),
      (-100.0, 1),
      (100.0, 0),
    ]) {
      await tester.drag(answerButton, Offset(offset, 0));
      await tester.pumpAndSettle();
      final bar = tester.widget<QuestionNavBar>(nav);
      expect(bar.currentIndex, index);
      expect(bar.answerStates, [null, null]);
    }

    await tester.tap(answerButton);
    await tester.pump();
    expect(tester.widget<QuestionNavBar>(nav).answerStates, [1, null]);
  });

  testWidgets('tapping a question number in the nav bar jumps to that question',
      (tester) async {
    final state = QuizState(
      isLoading: false,
      questions: [
        sampleQuestion(id: 1, answerIndex: 0),
        sampleQuestion(id: 2, answerIndex: 1),
      ],
      selectedAnswers: [null, null],
      remainingTime: AppConstants.quizDuration,
    );
    await tester
        .pumpWidget(buildQuizApp(state, wrongAnswerRepo: wrongAnswerRepo));

    // Initially shows question 1.
    expect(find.text('Sample test question 1?'), findsOneWidget);

    // Tap question number "2" inside the nav bar (not the answer button).
    final navBar = find.byType(QuestionNavBar);
    await tester.tap(find.descendant(of: navBar, matching: find.text('2')));
    await tester.pump();

    // Now shows question 2.
    expect(find.text('Sample test question 2?'), findsOneWidget);
  });

  testWidgets('tapping a previous question number in the nav bar goes back',
      (tester) async {
    final state = QuizState(
      isLoading: false,
      currentIndex: 1, // Start at question 2.
      questions: [
        sampleQuestion(id: 1, answerIndex: 0),
        sampleQuestion(id: 2, answerIndex: 1),
      ],
      selectedAnswers: [null, null],
      remainingTime: AppConstants.quizDuration,
    );
    await tester
        .pumpWidget(buildQuizApp(state, wrongAnswerRepo: wrongAnswerRepo));

    // Initially shows question 2.
    expect(find.text('Sample test question 2?'), findsOneWidget);

    // Tap question number "1" inside the nav bar.
    final navBar = find.byType(QuestionNavBar);
    await tester.tap(find.descendant(of: navBar, matching: find.text('1')));
    await tester.pump();

    // Now shows question 1.
    expect(find.text('Sample test question 1?'), findsOneWidget);
  });
}
