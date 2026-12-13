import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:radioquiz/core/constants/ui_constants.dart';
import 'package:radioquiz/core/constants/app_constants.dart';
import 'package:radioquiz/core/theme/app_theme.dart';
import 'package:radioquiz/features/quiz/viewmodels/quiz_viewmodel.dart';
import 'package:radioquiz/features/quiz/widgets/question_nav_bar.dart';
import 'package:radioquiz/features/quiz/models/quiz_config.dart';
import 'package:radioquiz/shared/widgets/error_view.dart';
import 'package:flutter_svg/flutter_svg.dart';

class QuizScreen extends ConsumerStatefulWidget {
  final QuizConfig config;

  const QuizScreen({super.key, required this.config});

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  final _sessionProvider = quizControllerProvider(Object());
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isActive == false) return;

      ref.read(_sessionProvider.notifier).load(widget.config);
    });
  }

  void _navigateToResults(QuizState state) {
    if (_navigated) return;
    _navigated = true;

    Navigator.pushReplacementNamed(
      context,
      '/results',
      arguments: (level: widget.config.level, state: state),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(_sessionProvider, (prev, next) {
      if (prev != null && !prev.isCompleted && next.isCompleted) {
        _navigateToResults(next);
      }
    });

    final state = ref.watch(_sessionProvider);
    final controller = ref.read(_sessionProvider.notifier);

    return PopScope<Object?>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) controller.cancel();
      },
      child: _buildContent(state, controller),
    );
  }

  Widget _buildContent(QuizState state, QuizController controller) {
    if (state.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (state.error != null) {
      // In review mode, "重試" is pointless — show "回上一頁" instead.
      final bool isReview = widget.config.mode == QuizMode.review;

      return Scaffold(
        body: ErrorView(
          message: '載入失敗：${state.error}',
          icon: isReview ? Icons.info_outline : Icons.error_outline,
          buttonLabel: isReview ? '回上一頁' : null,
          onRetry: isReview
              ? () => Navigator.maybePop(context)
              : () => controller.load(widget.config),
        ),
      );
    }

    if (state.questions.isEmpty) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final currentQuestion = state.currentQuestion;
    final minutes = state.remainingTime ~/ 60;
    final seconds = state.remainingTime % 60;
    final screenHeight = UIConstants().screenHeight;
    final levelTitle =
        '${widget.config.level[0].toUpperCase()}${widget.config.level.substring(1)} Radio Quiz';

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: UIConstants().screenWidth * 0.2,
        leading: SvgPicture.asset(AppConstants.iconPath),
        title: Text(
          levelTitle,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // top bar
            _buildStatusBar(state, minutes, seconds, controller),
            const SizedBox(height: 20),

            // question text
            SizedBox(
              width: MediaQuery.of(context).size.width,
              child: Text(
                currentQuestion.question,
                style: const TextStyle(fontSize: 18),
                textAlign: TextAlign.justify,
              ),
            ),
            const SizedBox(height: 20),

            // question image (if exists)
            if (currentQuestion.hasImage)
              Image.asset(
                state.imagePaths[currentQuestion.image] ?? '',
                fit: BoxFit.contain,
                height: screenHeight * 0.33,
                width: double.infinity,
              )
            else
              const SizedBox(height: 40),

            // options
            Expanded(
              child: ListView.builder(
                itemCount: 4,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${index + 1}. ",
                          style: const TextStyle(fontSize: 16, height: 1.5),
                        ),
                        Expanded(
                          child: Text(
                            currentQuestion.options[index],
                            style: const TextStyle(fontSize: 16, height: 1.3),
                            textAlign: TextAlign.justify,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // answer buttons
            _buildAnswerButtons(state, controller),

            const SizedBox(height: 8),

            // question navigation bar
            QuestionNavBar(
              totalQuestions: state.totalQuestions,
              currentIndex: state.currentIndex,
              answerStates: state.selectedAnswers,
              onQuestionTap: (index) => controller.goToQuestion(index),
            ),
          ],
        ),
      ),
    );
  }

  /// top bar: question index, countdown timer (if timed), submit button
  Widget _buildStatusBar(
      QuizState state, int minutes, int seconds, QuizController controller) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // question index
        Container(
          padding: const EdgeInsets.all(14),
          width: 100,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: AppTheme.infoBlue,
          ),
          child: Text(
            "${state.currentIndex + 1} / ${state.totalQuestions}",
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
        // countdown timer (hidden when not timed)
        if (widget.config.isTimed)
          Expanded(
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: AppTheme.warningRed,
                ),
                child: Text(
                  "$minutes:${seconds.toString().padLeft(2, '0')}",
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        // submit button
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            backgroundColor: AppTheme.primaryGreen,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: () => _showSubmitDialog(context, state, controller),
          child: const Text(
            "結束作答",
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ),
      ],
    );
  }

  /// submit check dialog
  void _showSubmitDialog(
      BuildContext context, QuizState state, QuizController controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("提醒"),
        content: Text(
          state.hasUnanswered
              ? "您還有未作答的題目，確定要結束作答並提交嗎？"
              : "您已完成所有題目，確定要結束作答並提交嗎？",
          style: const TextStyle(fontSize: 18),
        ),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                    textStyle: const TextStyle(fontSize: 24),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    controller.submit();
                  },
                  child: const Text("是"),
                ),
              ),
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                    textStyle: const TextStyle(fontSize: 24),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text("否"),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// answer buttons (1~4)
  Widget _buildAnswerButtons(QuizState state, QuizController controller) {
    return Column(
      children: [
        GridView.builder(
          shrinkWrap: true,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2,
          ),
          itemCount: 4,
          itemBuilder: (context, index) {
            final isSelected =
                state.selectedAnswers[state.currentIndex] == index;
            return ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isSelected ? AppTheme.selectedBlue : Colors.white70,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () => controller.selectAnswer(index),
              child: Text(
                (index + 1).toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}
