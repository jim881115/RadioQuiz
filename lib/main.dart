import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/ui_constants.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/question_repository.dart';
import 'data/repositories/image_repository.dart';
import 'data/repositories/wrong_answer_repository.dart';
import 'features/quiz/screens/home_screen.dart';
import 'features/quiz/screens/level_mode_screen.dart';
import 'features/quiz/screens/quiz_screen.dart';
import 'features/quiz/screens/results_screen.dart';
import 'features/quiz/models/quiz_config.dart';
import 'features/quiz/viewmodels/quiz_viewmodel.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 初始化資料庫
  final questionRepository = QuestionRepository();
  await questionRepository.initDatabase();

  // 初始化圖片資料
  final imageRepository = ImageRepository();

  // 初始化錯題資料表
  final wrongAnswerRepository =
      WrongAnswerRepository(questionRepository.database!);
  await wrongAnswerRepository.initTable();

  runApp(ProviderScope(
    overrides: [
      questionRepositoryProvider.overrideWithValue(questionRepository),
      imageRepositoryProvider.overrideWithValue(imageRepository),
      wrongAnswerRepositoryProvider.overrideWithValue(wrongAnswerRepository),
    ],
    child: const QuizApp(),
  ));
}

class QuizApp extends StatelessWidget {
  const QuizApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 初始化 UIConstants
    UIConstants().init(context);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Radio Quiz',
      theme: AppTheme.light,
      initialRoute: '/',
      routes: {
        '/': (context) => const HomeScreen(),
        '/level-mode': (context) {
          final level = ModalRoute.of(context)!.settings.arguments as String;
          return LevelModeScreen(level: level);
        },
        '/quiz': (context) {
          final config =
              ModalRoute.of(context)!.settings.arguments as QuizConfig;
          return QuizScreen(config: config);
        },
        '/results': (context) {
          final result = ModalRoute.of(context)!.settings.arguments as ({
            QuizConfig config,
            QuizState state
          });
          return ResultsScreen(config: result.config, quizState: result.state);
        },
      },
    );
  }
}
