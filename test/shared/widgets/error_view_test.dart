import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radioquiz/shared/widgets/error_view.dart';

void main() {
  testWidgets('displays the error message text', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
          home: Scaffold(body: ErrorView(message: 'Something went wrong'))),
    );

    expect(find.text('Something went wrong'), findsOneWidget);
  });

  testWidgets('shows default "重試" button when onRetry is provided',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ErrorView(message: 'Error', onRetry: _doNothing),
        ),
      ),
    );

    expect(find.text('重試'), findsOneWidget);
  });

  testWidgets('hides button when both onRetry and action are null',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ErrorView(message: 'Error'))),
    );

    expect(find.text('重試'), findsNothing);
  });

  testWidgets('tapping default button calls onRetry callback', (tester) async {
    bool retryCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ErrorView(
            message: 'Error',
            onRetry: () => retryCalled = true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('重試'));
    await tester.pump();

    expect(retryCalled, isTrue);
  });

  testWidgets('uses custom buttonLabel instead of default', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ErrorView(
            message: 'Error',
            onRetry: _doNothing,
            buttonLabel: '回上一頁',
          ),
        ),
      ),
    );

    expect(find.text('回上一頁'), findsOneWidget);
    expect(find.text('重試'), findsNothing);
  });

  testWidgets('renders custom action widget instead of default button',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ErrorView(
            message: 'Error',
            action: ElevatedButton(
              onPressed: _doNothing,
              child: const Text('自訂按鈕'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('自訂按鈕'), findsOneWidget);
    expect(find.text('重試'), findsNothing);
  });
}

/// A no-op callback used as a placeholder for [ErrorView.onRetry].
void _doNothing() {}
