import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:radioquiz/core/constants/ui_constants.dart';
import 'package:radioquiz/core/constants/app_constants.dart';
import 'package:radioquiz/core/theme/app_theme.dart';
import 'package:radioquiz/features/quiz/viewmodels/quiz_viewmodel.dart';
import 'package:radioquiz/features/quiz/widgets/question_nav_bar.dart';
import 'package:radioquiz/features/quiz/widgets/question_swipe_area.dart';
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
  late final AppLifecycleListener _lifecycleListener;
  DialogRoute<bool>? _confirmationDialog;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onResume: () => ref.read(_sessionProvider.notifier).refreshCountdown(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isActive == false) return;

      ref.read(_sessionProvider.notifier).load(widget.config);
    });
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  void _navigateToResults(QuizState state) {
    if (_navigated) return;
    _navigated = true;

    Navigator.of(context).pushReplacementNamed(
      '/results',
      arguments: (config: widget.config, state: state),
    );
  }

  Future<bool?> _showConfirmation({
    required String title,
    required String message,
    required String cancelLabel,
    required String confirmLabel,
  }) async {
    if (_confirmationDialog != null || _navigated) return null;

    final dialog = DialogRoute<bool>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints.tightFor(width: 320),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(cancelLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    _confirmationDialog = dialog;
    try {
      return await Navigator.of(context).push(dialog);
    } finally {
      _confirmationDialog = null;
    }
  }

  Future<void> _confirmAbandon() async {
    final isReview = widget.config.mode == QuizMode.review;
    final confirmed = await _showConfirmation(
      title: isReview ? '離開錯題複習？' : '放棄本次作答？',
      message: isReview ? '離開後，本次複習的作答進度不會保留。' : '這次作答不會計分，也不會記錄錯題。',
      cancelLabel: isReview ? '繼續複習' : '繼續作答',
      confirmLabel: isReview ? '離開複習' : '放棄作答',
    );
    if (!mounted || _navigated || confirmed != true) {
      return;
    }

    ref.read(_sessionProvider.notifier).refreshCountdown();
    if (ref.read(_sessionProvider).isSubmitting) return;

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(_sessionProvider, (prev, next) {
      final dialog = _confirmationDialog;
      if (next.isSubmitting && dialog != null && dialog.isActive) {
        Navigator.of(context).removeRoute(dialog);
      }

      if (prev != null && !prev.isCompleted && next.isCompleted) {
        _navigateToResults(next);
      }
    });

    final state = ref.watch(_sessionProvider);
    final controller = ref.read(_sessionProvider.notifier);

    return PopScope<Object?>(
      canPop: state.questions.isEmpty && !state.isSubmitting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          controller.cancel();
        } else if (!ref.read(_sessionProvider).isSubmitting) {
          _confirmAbandon();
        }
      },
      child: _buildContent(state, controller),
    );
  }

  Widget _buildContent(QuizState state, QuizController controller) {
    if (state.isSubmitting) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(semanticsLabel: '正在結算作答'),
        ),
      );
    }

    if (state.submissionFailed) {
      return Scaffold(
        appBar: AppBar(leading: const BackButton()),
        body: ErrorView(
          message: '無法儲存錯題紀錄，請重新交卷。',
          buttonLabel: '重新交卷',
          onRetry: controller.submit,
        ),
      );
    }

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
        leading: const BackButton(),
        title: Row(
          children: [
            SvgPicture.asset(AppConstants.iconPath, width: 32, height: 32),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                levelTitle,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: QuestionSwipeArea(
                onPrevious: controller.goToPrevious,
                onNext: controller.goToNext,
                child: Column(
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
                                  style: const TextStyle(
                                      fontSize: 16, height: 1.5),
                                ),
                                Expanded(
                                  child: Text(
                                    currentQuestion.options[index],
                                    style: const TextStyle(
                                        fontSize: 16, height: 1.3),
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
                  ],
                ),
              ),
            ),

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
          onPressed: () => _showSubmitDialog(state, controller),
          child: const Text(
            "結束作答",
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Future<void> _showSubmitDialog(
      QuizState state, QuizController controller) async {
    final unansweredCount =
        state.selectedAnswers.where((answer) => answer == null).length;
    final confirmed = await _showConfirmation(
      title: '確認交卷？',
      message: unansweredCount > 0 ? '還有 $unansweredCount 題未作答' : '已完成所有題目。',
      cancelLabel: '繼續作答',
      confirmLabel: '交卷',
    );
    if (mounted && !_navigated && confirmed == true) {
      await controller.submit();
    }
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
