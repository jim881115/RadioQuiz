import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Recognizes one question change per horizontal swipe.
class QuestionSwipeArea extends StatefulWidget {
  const QuestionSwipeArea({
    super.key,
    required this.onPrevious,
    required this.onNext,
    required this.child,
  });

  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final Widget child;

  @override
  State<QuestionSwipeArea> createState() => _QuestionSwipeAreaState();
}

class _QuestionSwipeAreaState extends State<QuestionSwipeArea> {
  static const _minimumSwipeDistance = 40.0;
  double _horizontalOffset = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: (_) => _horizontalOffset = 0,
      onHorizontalDragUpdate: (details) {
        _horizontalOffset += details.delta.dx;
      },
      onHorizontalDragEnd: (_) {
        if (_horizontalOffset <= -_minimumSwipeDistance) {
          widget.onNext();
        } else if (_horizontalOffset >= _minimumSwipeDistance) {
          widget.onPrevious();
        }
      },
      child: widget.child,
    );
  }
}
