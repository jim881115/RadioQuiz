import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radioquiz/core/constants/ui_constants.dart';
import 'package:radioquiz/data/models/question.dart';
import 'package:radioquiz/features/quiz/models/quiz_config.dart';
import 'package:radioquiz/features/quiz/screens/results_screen.dart';
import 'package:radioquiz/features/quiz/viewmodels/quiz_viewmodel.dart';
import 'package:radioquiz/features/quiz/widgets/question_nav_bar.dart';

MaterialApp buildResultsApp(QuizState state) {
  return MaterialApp(
    initialRoute: '/results',
    routes: {
      '/': (context) => const Scaffold(body: Center(child: Text('Home'))),
      '/results': (context) {
        UIConstants().init(context);
        return ResultsScreen(
          config: const QuizConfig(level: 'level1'),
          quizState: state,
        );
      },
    },
  );
}

/// Creates a sample question with the given [id] and [answerIndex].
Question makeQuestion({int id = 1, int answerIndex = 0}) {
  return Question(
    id: id,
    type: 'Test',
    questionId: id,
    question: 'Test question $id?',
    options: ['A1', 'B2', 'C3', 'D4'],
    answerIndex: answerIndex,
    hasImage: false,
  );
}

void main() {
  testWidgets('shows score 1 / 1 when all answers are correct', (tester) async {
    final questions = [makeQuestion(id: 1, answerIndex: 0)];
    final state = QuizState(
      questions: questions,
      selectedAnswers: [0], // All correct.
      imagePaths: {},
      remainingTime: 0,
      isCompleted: true,
    );

    await tester.pumpWidget(buildResultsApp(state));

    // Score row shows all correct.
    expect(find.textContaining('1 / 1'), findsOneWidget);
    expect(find.text('合格標準: 40 題'), findsOneWidget);
    // All questions are shown for review (not a separate congrats page).
    expect(find.text('Test question 1?'), findsOneWidget);
  });

  testWidgets('shows all questions in review regardless of correctness',
      (tester) async {
    final questions = [
      makeQuestion(id: 1, answerIndex: 0),
      makeQuestion(id: 2, answerIndex: 1),
    ];
    final state = QuizState(
      questions: questions,
      selectedAnswers: [0, 0], // Second answer is wrong.
      imagePaths: {},
      remainingTime: 0,
      isCompleted: true,
    );

    await tester.pumpWidget(buildResultsApp(state));

    // Starts at question 1 (currentIndex=0), which is correct.
    expect(find.text('Test question 1?'), findsOneWidget);
    // Score row shows 1 / 2.
    expect(find.textContaining('1 / 2'), findsOneWidget);
  });

  testWidgets('navigates to incorrect question via nav bar', (tester) async {
    final questions = [
      makeQuestion(id: 1, answerIndex: 0),
      makeQuestion(id: 2, answerIndex: 1),
    ];
    final state = QuizState(
      questions: questions,
      selectedAnswers: [0, 0], // Second is wrong.
      imagePaths: {},
      remainingTime: 0,
      isCompleted: true,
    );

    await tester.pumpWidget(buildResultsApp(state));

    // Tap question number "2" in the nav bar.
    final navBar = find.byType(QuestionNavBar);
    await tester.tap(find.descendant(of: navBar, matching: find.text('2')));
    await tester.pump();

    // Now shows question 2 (the wrong one).
    expect(find.text('Test question 2?'), findsOneWidget);
  });

  testWidgets('swiping options in results changes questions within bounds',
      (tester) async {
    await tester.pumpWidget(buildResultsApp(QuizState(
      questions: [makeQuestion(id: 1), makeQuestion(id: 2)],
      selectedAnswers: [0, null],
      isCompleted: true,
    )));

    final nav = find.byType(QuestionNavBar);
    for (final (offset, question) in [
      (const Offset(100, 0), 1),
      (const Offset(-100, 0), 2),
      (const Offset(-100, 0), 2),
      (const Offset(0, -100), 2),
      (const Offset(100, 0), 1),
    ]) {
      await tester.drag(find.text('A1'), offset);
      await tester.pumpAndSettle();
      expect(find.text('Test question $question?'), findsOneWidget);
      expect(tester.widget<QuestionNavBar>(nav).answerStates, [0, null]);
    }
  });

  testWidgets('shows "回主頁" button', (tester) async {
    final questions = [makeQuestion(id: 1, answerIndex: 0)];
    final state = QuizState(
      questions: questions,
      selectedAnswers: [0],
      imagePaths: {},
      remainingTime: 0,
      isCompleted: true,
    );

    await tester.pumpWidget(buildResultsApp(state));

    expect(find.text('回主頁'), findsOneWidget);
  });

  testWidgets('tapping "回主頁" does not throw', (tester) async {
    final questions = [makeQuestion(id: 1, answerIndex: 0)];
    final state = QuizState(
      questions: questions,
      selectedAnswers: [0],
      imagePaths: {},
      remainingTime: 0,
      isCompleted: true,
    );

    await tester.pumpWidget(buildResultsApp(state));

    // Verify tapping the button completes without throwing.
    await tester.tap(find.text('回主頁'));
    await tester.pumpAndSettle();
  });
}
