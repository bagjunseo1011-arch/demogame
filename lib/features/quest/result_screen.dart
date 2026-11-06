import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/game_rules.dart';
import '../../core/theme.dart';
import 'quest.dart';
import 'question_views.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.date});
  final String date;

  @override
  Widget build(BuildContext context) => QuestLoader(
    date: date,
    builder: (quest, questions) => Scaffold(
      appBar: AppBar(title: const Text('퀘스트 결과')),
      body: ListView(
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
    ),
  );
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
          ],
        ),
      ),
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
          ],
        ),
      ),
    );
  }
}
