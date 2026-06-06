import 'package:flutter/material.dart';
import 'package:radioquiz/core/constants/app_constants.dart';
import 'package:radioquiz/core/theme/app_theme.dart';
import 'package:radioquiz/features/quiz/models/quiz_config.dart';

/// Screen that shows the selected level's details and lets the user pick
/// a [QuizMode] before starting the quiz.
///
/// Expected route argument: `String` level (e.g. `'level1'`).
class LevelModeScreen extends StatelessWidget {
  final String level;

  const LevelModeScreen({super.key, required this.level});

  @override
  Widget build(BuildContext context) {
    final int totalQuestions = AppConstants.questionDistribution[level]?.values
            .fold<int>(0, (a, b) => a + b) ??
        0;
    final int passScore =
        AppConstants.quizPassingScore[level] ?? totalQuestions;
    final String levelLabel = 'Level ${level.replaceAll(RegExp(r'[a-z]'), '')}';

    return Scaffold(
      appBar: AppBar(
        title: Text(levelLabel),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Level summary card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$levelLabel 測驗',
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      _InfoRow(label: '總題數', value: '$totalQuestions 題'),
                      const SizedBox(height: 4),
                      _InfoRow(label: '合格標準', value: '$passScore 題'),
                      const SizedBox(height: 4),
                      _InfoRow(label: '測驗時間', value: '40 分鐘'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),

              const Text(
                '選擇練習模式',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),

              // Mode option cards
              _ModeCard(
                icon: Icons.edit_note,
                label: '一般考試',
                subtitle: '全部 $totalQuestions 題 / 計時 40 分鐘',
                color: AppTheme.selectedBlue,
                onTap: () => _startQuiz(context, QuizMode.exam, true),
              ),
              const SizedBox(height: 12),
              _ModeCard(
                icon: Icons.calendar_today,
                label: '每日一練',
                subtitle: '10 題 / 不計時',
                color: AppTheme.correctGreen,
                onTap: () => _startQuiz(context, QuizMode.daily, false),
              ),
              const SizedBox(height: 12),
              _ModeCard(
                icon: Icons.replay,
                label: '錯題複習',
                subtitle: '不計時',
                color: AppTheme.wrongRed,
                onTap: () => _startQuiz(context, QuizMode.review, false),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _startQuiz(BuildContext context, QuizMode mode, bool isTimed) {
    Navigator.pushNamed(
      context,
      '/quiz',
      arguments: QuizConfig(level: level, mode: mode, isTimed: isTimed),
    );
  }
}

/// A label-value row inside the summary card.
class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 16)),
        Text(value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

/// A tappable card representing a quiz mode option.
class _ModeCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ModeCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          radius: 22,
          child: Icon(icon, color: color, size: 24),
        ),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
