import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/game_rules.dart';
import '../../core/sound.dart';
import '../../core/theme.dart';
import '../../fx/pixel_fx.dart';
import '../auth/auth_providers.dart';
import '../character/growth.dart';
import '../character/hero_sprite.dart';
import '../character/user_profile.dart';
import 'ai_explanation.dart';
import 'quest.dart';
import 'question_views.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.date, this.fresh = false});
  final String date;

  /// Just submitted, as opposed to reopened: plays the celebration.
  final bool fresh;

  @override
  Widget build(BuildContext context) => QuestLoader(
    date: date,
    builder: (quest, questions) => Scaffold(
      appBar: AppBar(title: const Text('퀘스트 결과')),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _ScoreCard(quest, questions.length),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.push('/quest/wrong'),
                child: const Text('오답 노트'),
              ),
              for (final (i, question) in questions.indexed) ...[
                const SizedBox(height: 12),
                _AnswerCard(
                  number: i + 1,
                  question: question,
                  picked: quest.answers[i],
                  review: quest.reviewIds.contains(question.id),
                ),
              ],
            ],
          ),
          if (fresh) Positioned.fill(child: _Celebration(quest)),
        ],
      ),
    ),
  );
}

/// Plays over the result, then gets out of the way. Taps pass through it.
class _Celebration extends ConsumerStatefulWidget {
  const _Celebration(this.quest);
  final Quest quest;

  @override
  ConsumerState<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends ConsumerState<_Celebration> {
  int _step = 0;
  int? _played;

  @override
  Widget build(BuildContext context) {
    final quest = widget.quest;
    final reward = quest.reward;
    final sprite = ref.watch(profileProvider).value?.sprite;
    if (reward == null ||
        sprite == null ||
        MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }
    final steps = [
      if (quest.cleared)
        (name: 'quest-complete', w: 204, h: 92, origin: const Offset(102, 46)),
      if (reward.leveledUp)
        (name: 'fx_level-up', w: 176, h: 138, origin: const Offset(88, 114)),
    ];
    if (_step >= steps.length) return const SizedBox.shrink();
    final step = steps[_step];
    if (_played != _step) {
      _played = _step;
      Sound.play(step.w == 204 ? 'clear' : 'levelup');
    }
    return IgnorePointer(
      child: ColoredBox(
        color: const Color(0xB3000000),
        child: LayoutBuilder(
          builder: (context, box) {
            final scale = artScale(context, box.maxWidth, step.w);
            return Center(
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  if (step.h == 138)
                    Padding(
                      padding: EdgeInsets.only(bottom: 24 * scale),
                      child: HeroSprite(sprite, height: 54 * scale),
                    ),
                  PixelFx(
                    key: ValueKey(step.name),
                    name: step.name,
                    artWidth: step.w,
                    artHeight: step.h,
                    origin: step.origin,
                    scale: scale,
                    onDone: () => setState(() => _step++),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard(this.quest, this.total);
  final Quest quest;
  final int total;

  @override
  Widget build(BuildContext context) {
    final score = quest.score;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              // The local snapshot can trail the submit by a moment.
              score == null ? '채점 중...' : '$score / $total',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: pixelGold),
            ),
            const SizedBox(height: 8),
            Text(
              quest.cleared
                  ? '퀘스트 클리어!'
                  : '정답 ${GameRules.questClearScore}개 이상이면 클리어입니다.',
            ),
            if (quest.reward case final reward?) ...[
              const SizedBox(height: 12),
              _RewardList(reward, cleared: quest.cleared),
            ],
          ],
        ),
      ),
    );
  }
}

class _RewardList extends StatelessWidget {
  const _RewardList(this.reward, {required this.cleared});
  final QuestReward reward;
  final bool cleared;

  @override
  Widget build(BuildContext context) {
    final lines = [
      'EXP +${reward.exp}',
      if (cleared)
        reward.energy > 0 ? '전투 에너지 +${reward.energy}' : '전투 에너지가 가득 찼습니다.',
      if (reward.leveledUp) ...[
        'Lv.${reward.fromLevel} → Lv.${reward.toLevel}',
        '스탯 포인트 +${reward.statPoints}',
      ],
      for (final (i, label) in statLabels.indexed)
        if (reward.bonus.values[i] > 0) '$label +${reward.bonus.values[i]}',
      if (cleared) '연속 출석 ${reward.streak}일',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final line in lines) Text(line)],
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.number,
    required this.question,
    required this.picked,
    required this.review,
  });
  final int number;
  final Question question;
  final int? picked;
  final bool review;

  @override
  Widget build(BuildContext context) {
    final right = picked == question.answer;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$number번 ${right ? '정답' : '오답'}',
              style: TextStyle(color: right ? pixelGold : pixelRed),
            ),
            const SizedBox(height: 4),
            QuestionHeader(question, review: review),
            const SizedBox(height: 8),
            Text(question.text, style: readingText),
            const SizedBox(height: 12),
            QuestionReview(question, picked: picked),
            if (!right) ...[
              const SizedBox(height: 12),
              AiExplanation(question: question, picked: picked),
            ],
          ],
        ),
      ),
    );
  }
}
