import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radioquiz/features/quiz/screens/level_mode_screen.dart';

/// Builds a [MaterialApp] wrapping [LevelModeScreen] for testing.
Widget buildTestApp({String level = 'level1'}) {
  return MaterialApp(
    home: LevelModeScreen(level: level),
    routes: {
      '/quiz': (context) => const Scaffold(
            body: Center(child: Text('Quiz Page')),
          ),
    },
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

      await tester.tap(find.text('每日一練'));
      await tester.pumpAndSettle();

      expect(find.text('Quiz Page'), findsOneWidget);
    });

    testWidgets('tapping "錯題複習" navigates to the quiz screen', (tester) async {
      await tester.pumpWidget(buildTestApp());

      await tester.tap(find.text('錯題複習'));
      await tester.pumpAndSettle();

      expect(find.text('Quiz Page'), findsOneWidget);
    });
  });
}
