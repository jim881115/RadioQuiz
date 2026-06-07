import 'package:flutter/material.dart';

/// A reusable error view widget that displays an error message and an optional
/// action button.
///
/// Simple usage (shows a "重試" button):
/// ```dart
/// ErrorView(message: '...', onRetry: () => retry())
/// ```
///
/// Custom button label:
/// ```dart
/// ErrorView(message: '...', onRetry: () => pop(), buttonLabel: '回上一頁')
/// ```
///
/// Fully custom action area (ignores [onRetry] and [buttonLabel]):
/// ```dart
/// ErrorView(
///   message: '...',
///   action: Row(children: [ElevatedButton(...), TextButton(...)]),
/// )
/// ```
class ErrorView extends StatelessWidget {
  /// The error message to display.
  final String message;

  /// Called when the action button is tapped. When `null`, no default button
  /// is shown (unless [action] is provided).
  final VoidCallback? onRetry;

  /// Icon displayed above the message.
  final IconData icon;

  /// Label for the action button. When `null`, defaults to `'重試'`.
  final String? buttonLabel;

  /// Fully custom action widget. When provided, [onRetry] and [buttonLabel]
  /// are ignored.
  final Widget? action;

  const ErrorView({
    super.key,
    required this.message,
    this.onRetry,
    this.icon = Icons.error_outline,
    this.buttonLabel,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
            ),
            const SizedBox(height: 24),
            // Custom action → use it; otherwise onRetry → default button.
            if (action != null)
              action!
            else if (onRetry != null)
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: Text(buttonLabel ?? '重試'),
              ),
          ],
        ),
      ),
    );
  }
}
