import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radioquiz/data/repositories/wrong_answer_repository.dart';
import 'package:radioquiz/features/quiz/screens/level_mode_screen.dart';
import 'package:radioquiz/features/quiz/viewmodels/quiz_viewmodel.dart';

class _WrongAnswerRepository implements WrongAnswerRepository {
  final counts = {'level1': 2, 'level2': 4};

  @override
  Future<int> countForLevel(String level) async => counts[level] ?? 0;

  @override
  Future<void> resetLevel(String level) async {
    counts.remove(level);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Builds a [MaterialApp] wrapping [LevelModeScreen] for testing.
Widget buildTestApp(
    {String level = 'level1', WrongAnswerRepository? repository}) {
  return ProviderScope(
    overrides: [
      wrongAnswerRepositoryProvider
          .overrideWithValue(repository ?? _WrongAnswerRepository()),
    ],
    child: MaterialApp(
      home: LevelModeScreen(level: level),
      routes: {
        '/quiz': (context) => const Scaffold(
              body: Center(child: Text('Quiz Page')),
            ),
      },
    ),
  );
}

void main() {
  group('LevelModeScreen', () {
    testWidgets('displays level label in the app bar', (tester) async {
      await tester.pumpWidget(buildTestApp(level: 'level1'));

      expect(find.text('Level 1'), findsOneWidget);
    });

    testWidgets('displays summary info for the given level', (tester) async {
      await tester.pumpWidget(buildTestApp(level: 'level2'));

      expect(find.text('Level 2 測驗'), findsOneWidget);
      expect(find.text('40 題'), findsOneWidget);
      expect(find.text('40 分鐘'), findsOneWidget);
    });

    testWidgets('shows all three mode options', (tester) async {
      await tester.pumpWidget(buildTestApp());

      expect(find.text('一般考試'), findsOneWidget);
      expect(find.text('每日一練'), findsOneWidget);
      expect(find.text('錯題複習'), findsOneWidget);
    });

    testWidgets('tapping "一般考試" navigates to the quiz screen', (tester) async {
      await tester.pumpWidget(buildTestApp());

      await tester.tap(find.text('一般考試'));
      await tester.pumpAndSettle();

      expect(find.text('Quiz Page'), findsOneWidget);
    });

    testWidgets('tapping "每日一練" navigates to the quiz screen', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('每日一練'));
      await tester.pumpAndSettle();

      expect(find.text('Quiz Page'), findsOneWidget);
    });

    testWidgets('tapping "錯題複習" navigates to the quiz screen', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('錯題複習'));
      await tester.pumpAndSettle();

      expect(find.text('Quiz Page'), findsOneWidget);
    });

    testWidgets('clears only the selected level after confirmation',
        (tester) async {
      final repository = _WrongAnswerRepository();
      await tester.pumpWidget(buildTestApp(repository: repository));
      await tester.pumpAndSettle();

      Future<void> openClearDialog() async {
        await tester.tap(find.byTooltip('設定'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('清除錯題紀錄'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Level 1 有 2 筆錯題紀錄'), findsOneWidget);
      }

      await openClearDialog();
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(repository.counts['level1'], 2);

      await openClearDialog();
      await tester.tap(find.text('清除'));
      await tester.pumpAndSettle();

      expect(repository.counts, {'level2': 4});
      for (final label in ['每日一練', '錯題複習']) {
        final tile = find.ancestor(
            of: find.text(label), matching: find.byType(ListTile));
        expect(tester.widget<ListTile>(tile).enabled, label == '每日一練');
      }
      expect(find.text('尚無錯題紀錄，請先進行一般考試'), findsOneWidget);
      await tester.tap(find.text('每日一練'));
      await tester.pumpAndSettle();
      expect(find.text('Quiz Page'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tester.tap(find.text('一般考試'));
      await tester.pumpAndSettle();
      expect(find.text('Quiz Page'), findsOneWidget);

      repository.counts['level1'] = 1;
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('10 題 / 不計時'), findsOneWidget);
      for (final label in ['每日一練', '錯題複習']) {
        final tile = find.ancestor(
            of: find.text(label), matching: find.byType(ListTile));
        expect(tester.widget<ListTile>(tile).enabled, isTrue);
      }
    });
  });
}
