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
    questionRepository,
    imageRepository,
    wrongAnswerRepository,
    now: ref.read(quizNowProvider),
  );
});

final quizNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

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

final wrongAnswerCountProvider = FutureProvider.autoDispose.family<int, String>(
  (ref, level) => ref.watch(wrongAnswerRepositoryProvider).countForLevel(level),
);

class QuizState {
  final List<Question> questions;
  final Map<String, String> imagePaths;
  final int currentIndex;
  final List<int?> selectedAnswers;
  final int remainingTime;
  final bool isCompleted;
  final bool isSubmitting;
  final bool submissionFailed;
  final bool isLoading;
  final String? error;

  const QuizState({
    this.questions = const [],
    this.imagePaths = const {},
    this.currentIndex = 0,
    this.selectedAnswers = const [],
    this.remainingTime = AppConstants.quizDuration,
    this.isCompleted = false,
    this.isSubmitting = false,
    this.submissionFailed = false,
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
    bool? isSubmitting,
    bool? submissionFailed,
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
      isSubmitting: isSubmitting ?? this.isSubmitting,
      submissionFailed: submissionFailed ?? this.submissionFailed,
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
  final DateTime Function() _now;
  Timer? _timer;
  DateTime? _deadline;
  Object? _loadRequest;

  /// Stores the level from the most recent [load] call, needed by
  /// [submit] to know which level's wrong-answer table to update.
  String _currentLevel = '';

  QuizController(
    this.questionRepository,
    this.imageRepository,
    this.wrongAnswerRepository, {
    DateTime Function() now = DateTime.now,
  })  : _now = now,
        super(const QuizState());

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

      if (config.isTimed) {
        _deadline = _now().add(Duration(seconds: loadedState.remainingTime));
        _timer = Timer.periodic(
          const Duration(seconds: 1),
          (_) => refreshCountdown(),
        );
      }
      state = loadedState;
    } catch (e) {
      if (_loadRequest != request) return;

      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Stops the countdown and discards any pending load result.
  void cancel() {
    _loadRequest = null;
    _stopCountdown();
  }

  void _stopCountdown() {
    _deadline = null;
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

  /// Daily practice: sample up to five wrong questions and fill from the bank.
  Future<QuizState> _loadDaily(QuizConfig config) async {
    final level = config.level;
    final ids = await wrongAnswerRepository.getRandomWrongQuestionIds(
      level,
      limit: 5,
    );
    final wrongQuestions = await _fetchQuestionsInOrder(level, ids);
    final bankQuestions = await questionRepository.fetchRandomQuestions(
      level,
      limit: AppConstants.dailyPracticeQuestionCount - wrongQuestions.length,
      excludedIds:
          wrongQuestions.map((question) => question.questionId).toList(),
    );
    final questions = [...wrongQuestions, ...bankQuestions]..shuffle();
    if (questions.isEmpty) throw Exception('題庫沒有可用的題目');

    return _buildPracticeState(level, questions);
  }

  /// Wrong-answer review: load questions from wrong-answer records.
  Future<QuizState> _loadReview(QuizConfig config) async {
    final records =
        await wrongAnswerRepository.getTopWrongQuestions(config.level);
    final questions = await _fetchQuestionsInOrder(
      config.level,
      records.map((record) => record.questionId).toList(),
    );
    if (questions.isEmpty) {
      throw Exception('沒有錯題紀錄，請先進行一般考試');
    }
    return _buildPracticeState(config.level, questions);
  }

  Future<List<Question>> _fetchQuestionsInOrder(
      String level, List<int> ids) async {
    final fetched = await questionRepository.fetchQuestionsByIds(level, ids);
    final questionsById = {
      for (final question in fetched) question.questionId: question
    };
    return ids.map((id) => questionsById[id]).whereType<Question>().toList();
  }

  Future<QuizState> _buildPracticeState(
      String level, List<Question> questions) async {
    final imagePaths = await imageRepository.fetchImages(level);

    return QuizState(
      questions: questions,
      imagePaths: imagePaths,
      selectedAnswers: List<int?>.filled(questions.length, null),
      remainingTime: 0,
    );
  }

  int? get _remainingSeconds {
    final deadline = _deadline;
    if (deadline == null) return null;

    final remaining = deadline.difference(_now()).inMicroseconds;
    if (remaining <= 0) return 0;

    const second = Duration.microsecondsPerSecond;
    return (remaining + second - 1) ~/ second;
  }

  void refreshCountdown() {
    final remaining = _remainingSeconds;
    if (remaining == null) return;
    if (remaining == 0) {
      unawaited(submit());
    } else if (remaining != state.remainingTime) {
      state = state.copyWith(remainingTime: remaining);
    }
  }

  void selectAnswer(int index) {
    refreshCountdown();
    if (state.isCompleted || state.isSubmitting || state.submissionFailed) {
      return;
    }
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

  Future<void> submit() async {
    final request = _loadRequest;
    if (request == null ||
        state.isLoading ||
        state.error != null ||
        state.isSubmitting ||
        state.isCompleted) {
      return;
    }

    final remaining = _remainingSeconds ?? state.remainingTime;
    _stopCountdown();
    final level = _currentLevel;
    final submission = state.copyWith(
      remainingTime: remaining,
      isSubmitting: true,
      submissionFailed: false,
    );
    state = submission;

    final wrongAnswers = <({int questionId, String category})>[];
    for (final (index, question) in submission.questions.indexed) {
      final selected = submission.selectedAnswers[index];
      if (selected != null && selected != question.answerIndex) {
        wrongAnswers.add(
          (questionId: question.questionId, category: question.type),
        );
      }
    }

    try {
      await wrongAnswerRepository.incrementAll(level, wrongAnswers);
    } catch (_) {
      if (_loadRequest == request) {
        state =
            submission.copyWith(isSubmitting: false, submissionFailed: true);
      }
      return;
    }

    if (_loadRequest == request) {
      state = submission.copyWith(isSubmitting: false, isCompleted: true);
    }
  }

  @override
  void dispose() {
    cancel();
    super.dispose();
  }
}
