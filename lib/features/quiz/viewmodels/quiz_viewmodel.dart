import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:radioquiz/core/constants/app_constants.dart';
import 'package:radioquiz/data/models/question.dart';
import 'package:radioquiz/data/repositories/question_repository.dart';
import 'package:radioquiz/data/repositories/image_repository.dart';
import 'package:radioquiz/data/repositories/wrong_answer_repository.dart';
import 'package:radioquiz/features/quiz/models/quiz_config.dart';

final quizControllerProvider = StateNotifierProvider.autoDispose
    .family<QuizController, QuizState, Object>((ref, _) {
  final questionRepository = ref.read(questionRepositoryProvider);
  final imageRepository = ref.read(imageRepositoryProvider);
  final wrongAnswerRepository = ref.read(wrongAnswerRepositoryProvider);
  return QuizController(
      questionRepository, imageRepository, wrongAnswerRepository);
});

final questionRepositoryProvider = Provider<QuestionRepository>((ref) {
  return QuestionRepository();
});

final imageRepositoryProvider = Provider<ImageRepository>((ref) {
  return ImageRepository();
});

final wrongAnswerRepositoryProvider = Provider<WrongAnswerRepository>((ref) {
  throw UnimplementedError(
      'wrongAnswerRepository must be overridden in main()');
});

class QuizState {
  final List<Question> questions;
  final Map<String, String> imagePaths;
  final int currentIndex;
  final List<int?> selectedAnswers;
  final int remainingTime;
  final bool isCompleted;
  final bool isLoading;
  final String? error;

  const QuizState({
    this.questions = const [],
    this.imagePaths = const {},
    this.currentIndex = 0,
    this.selectedAnswers = const [],
    this.remainingTime = AppConstants.quizDuration,
    this.isCompleted = false,
    this.isLoading = false,
    this.error,
  });

  QuizState copyWith({
    List<Question>? questions,
    Map<String, String>? imagePaths,
    int? currentIndex,
    List<int?>? selectedAnswers,
    int? remainingTime,
    bool? isCompleted,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return QuizState(
      questions: questions ?? this.questions,
      imagePaths: imagePaths ?? this.imagePaths,
      currentIndex: currentIndex ?? this.currentIndex,
      selectedAnswers: selectedAnswers ?? this.selectedAnswers,
      remainingTime: remainingTime ?? this.remainingTime,
      isCompleted: isCompleted ?? this.isCompleted,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : error ?? this.error,
    );
  }

  bool get hasUnanswered => selectedAnswers.any((a) => a == null);

  int get totalQuestions => questions.length;

  Question get currentQuestion => questions[currentIndex];
}

class QuizController extends StateNotifier<QuizState> {
  final QuestionRepository questionRepository;
  final ImageRepository imageRepository;
  final WrongAnswerRepository wrongAnswerRepository;
  Timer? _timer;
  Object? _loadRequest;

  /// Stores the level from the most recent [load] call, needed by
  /// [_recordWrongAnswers] to know which level's wrong-answer table to update.
  String _currentLevel = '';

  QuizController(
      this.questionRepository, this.imageRepository, this.wrongAnswerRepository)
      : super(const QuizState());

  /// Maps each [QuizMode] to its question-loading strategy.
  late final Map<QuizMode, Future<QuizState> Function(QuizConfig)> _loaders = {
    QuizMode.exam: _loadExam,
    QuizMode.daily: _loadDaily,
    QuizMode.review: _loadReview,
  };

  /// Loads questions for the given [config] using the appropriate loader.
  Future<void> load(QuizConfig config) async {
    cancel();
    final request = Object();
    _loadRequest = request;
    _currentLevel = config.level;
    state = const QuizState(isLoading: true);

    try {
      final loader = _loaders[config.mode]!;
      final loadedState = await loader(config);
      if (_loadRequest != request) return;

      state = loadedState;
      if (config.isTimed) _startTimer();
    } catch (e) {
      if (_loadRequest != request) return;

      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Stops the countdown and discards any pending load result.
  void cancel() {
    _loadRequest = null;
    _timer?.cancel();
    _timer = null;
  }

  /// Standard timed exam: random questions per category.
  Future<QuizState> _loadExam(QuizConfig config) async {
    final questions = await questionRepository.fetchQuestions(config.level);
    final imagePaths = await imageRepository.fetchImages(config.level);

    return QuizState(
      questions: questions,
      imagePaths: imagePaths,
      selectedAnswers: List<int?>.filled(questions.length, null),
    );
  }

  /// Daily practice: random 10 questions, no timer.
  Future<QuizState> _loadDaily(QuizConfig config) async {
    final questions = await questionRepository.fetchQuestions(config.level);
    final dailyQuestions = questions.take(10).toList();
    final imagePaths = await imageRepository.fetchImages(config.level);

    return QuizState(
      questions: dailyQuestions,
      imagePaths: imagePaths,
      selectedAnswers: List<int?>.filled(dailyQuestions.length, null),
      remainingTime: 0,
    );
  }

  /// Wrong-answer review: load questions from wrong-answer records.
  Future<QuizState> _loadReview(QuizConfig config) async {
    final records =
        await wrongAnswerRepository.getTopWrongQuestions(config.level);
    final ids = records.map((r) => r.questionId).toList();
    if (ids.isEmpty) {
      throw Exception('沒有錯題可複習');
    }
    final questions =
        await questionRepository.fetchQuestionsByIds(config.level, ids);
    final imagePaths = await imageRepository.fetchImages(config.level);

    return QuizState(
      questions: questions,
      imagePaths: imagePaths,
      selectedAnswers: List<int?>.filled(questions.length, null),
      remainingTime: 0,
    );
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.remainingTime > 1) {
        state = state.copyWith(remainingTime: state.remainingTime - 1);
      } else {
        // timeout
        _timer?.cancel();
        state = state.copyWith(remainingTime: 0, isCompleted: true);
      }
    });
  }

  void selectAnswer(int index) {
    if (state.isCompleted) return;
    final updated = [...state.selectedAnswers];
    updated[state.currentIndex] = index;
    state = state.copyWith(selectedAnswers: updated);
  }

  void goToQuestion(int index) {
    if (index >= 0 && index < state.totalQuestions) {
      state = state.copyWith(currentIndex: index);
    }
  }

  void goToNext() => goToQuestion(state.currentIndex + 1);

  void goToPrevious() => goToQuestion(state.currentIndex - 1);

  void submit() {
    _timer?.cancel();
    _recordWrongAnswers();
    state = state.copyWith(isCompleted: true);
  }

  /// Persists each wrong answer to [wrongAnswerRepository].
  void _recordWrongAnswers() {
    for (int i = 0; i < state.questions.length; i++) {
      final int? selected = state.selectedAnswers[i];
      if (selected != null && selected != state.questions[i].answerIndex) {
        wrongAnswerRepository.increment(
          _currentLevel,
          state.questions[i].questionId,
          state.questions[i].type,
        );
      }
    }
  }

  @override
  void dispose() {
    cancel();
    super.dispose();
  }
}
