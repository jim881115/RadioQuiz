import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:radioquiz/core/constants/app_constants.dart';
import 'package:radioquiz/core/theme/app_theme.dart';
import 'package:radioquiz/features/quiz/models/quiz_config.dart';
import 'package:radioquiz/features/quiz/viewmodels/quiz_viewmodel.dart';

enum _SettingsAction { clearWrongAnswers }

/// Screen that shows the selected level's details and lets the user pick
/// a [QuizMode] before starting the quiz.
///
/// Expected route argument: `String` level (e.g. `'level1'`).
class LevelModeScreen extends ConsumerStatefulWidget {
  final String level;

  const LevelModeScreen({super.key, required this.level});

  @override
  ConsumerState<LevelModeScreen> createState() => _LevelModeScreenState();
}

class _LevelModeScreenState extends ConsumerState<LevelModeScreen> {
  bool _handlingClear = false;

  @override
  Widget build(BuildContext context) {
    final level = widget.level;
    final int totalQuestions = AppConstants.questionDistribution[level]?.values
            .fold<int>(0, (a, b) => a + b) ??
        0;
    final int passScore =
        AppConstants.quizPassingScore[level] ?? totalQuestions;
    final String levelLabel = 'Level ${level.replaceAll(RegExp(r'[a-z]'), '')}';
    final wrongAnswerCount = ref.watch(wrongAnswerCountProvider(level));
    final count = wrongAnswerCount.asData?.value ?? 0;
    final hasWrongAnswers = !wrongAnswerCount.isLoading && count > 0;
    final canReview = !_handlingClear && hasWrongAnswers;
    final unavailableReason = wrongAnswerCount.when(
      skipLoadingOnRefresh: false,
      data: (_) => '尚無錯題紀錄，請先進行一般考試',
      loading: () => '正在讀取錯題紀錄…',
      error: (_, __) => '無法讀取錯題紀錄',
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(levelLabel),
        actions: [
          PopupMenuButton<_SettingsAction>(
            icon: const Icon(Icons.menu),
            tooltip: '設定',
            enabled: !_handlingClear,
            onSelected: (_) => _confirmClearWrongAnswers(levelLabel),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _SettingsAction.clearWrongAnswers,
                child: Text('清除錯題紀錄'),
              ),
            ],
          ),
        ],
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
                onTap: _handlingClear ? null : () => _startQuiz(QuizMode.exam),
              ),
              const SizedBox(height: 12),
              _ModeCard(
                icon: Icons.calendar_today,
                label: '每日一練',
                subtitle: '${AppConstants.dailyPracticeQuestionCount} 題 / 不計時',
                color: AppTheme.correctGreen,
                onTap: _handlingClear ? null : () => _startQuiz(QuizMode.daily),
              ),
              const SizedBox(height: 12),
              _ModeCard(
                icon: Icons.replay,
                label: '錯題複習',
                subtitle: hasWrongAnswers ? '不計時' : unavailableReason,
                color: AppTheme.wrongRed,
                onTap: canReview ? () => _startQuiz(QuizMode.review) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startQuiz(QuizMode mode) async {
    final level = widget.level;
    await Navigator.pushNamed(
      context,
      '/quiz',
      arguments: QuizConfig(
        level: level,
        mode: mode,
        isTimed: mode == QuizMode.exam,
      ),
    );
    if (mounted) ref.invalidate(wrongAnswerCountProvider(level));
  }

  Future<void> _confirmClearWrongAnswers(String levelLabel) async {
    if (_handlingClear) return;
    setState(() => _handlingClear = true);
    final level = widget.level;
    final repository = ref.read(wrongAnswerRepositoryProvider);
    try {
      final count = await repository.countForLevel(level);
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('清除錯題紀錄？'),
          content: Text('$levelLabel 有 $count 筆錯題紀錄。清除後無法復原。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: count == 0 ? null : () => Navigator.pop(context, true),
              child: const Text('清除'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;

      await repository.resetLevel(level);
      if (!mounted) return;
      ref.invalidate(wrongAnswerCountProvider(level));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已清除 $levelLabel 的錯題紀錄')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('無法清除錯題紀錄，請稍後再試')),
      );
    } finally {
      if (mounted) setState(() => _handlingClear = false);
    }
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
  final VoidCallback? onTap;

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
        enabled: onTap != null,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          radius: 22,
          child: Icon(icon, color: color, size: 24),
        ),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
