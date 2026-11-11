import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import 'quest.dart';

String choiceLetter(int index) => 'ABCD'[index];

/// Loads a quest and its questions, covering the waiting and failure states.
class QuestLoader extends ConsumerWidget {
  const QuestLoader({super.key, required this.date, required this.builder});
  final String date;
  final Widget Function(Quest quest, List<Question> questions) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quest = ref.watch(questProvider(date));
    final bank = ref.watch(questionBankProvider);
    if (quest.isLoading || bank.isLoading) {
      return const _Message('불러오는 중...');
    }
    final questions = bank.hasValue
        ? quest.value?.questionsFrom(bank.requireValue)
        : null;
    if (questions == null) {
      return _Message(
        '퀘스트를 불러오지 못했습니다.',
        onRetry: () {
          ref.invalidate(questProvider(date));
          ref.invalidate(questionBankProvider);
        },
      );
    }
    return builder(quest.requireValue!, questions);
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.onRetry});
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ],
      ),
    ),
  );
}

/// Subject line above a question, marking reviews from the wrong-answer note.
class QuestionHeader extends StatelessWidget {
  const QuestionHeader(this.question, {super.key, this.review = false});
  final Question question;
  final bool review;

  @override
  Widget build(BuildContext context) => Text(
    review ? '${question.category.label} · 복습' : question.category.label,
    style: TextStyle(color: review ? pixelGold : pixelDim),
  );
}

/// A question with its answer and explanation. [picked] marks the learner's
/// own answer, in words as well as color.
class QuestionReview extends StatelessWidget {
  const QuestionReview(this.question, {super.key, this.picked});
  final Question question;
  final int? picked;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, choice) in question.choices.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '${choiceLetter(i)}. $choice${_tag(i)}',
            style: readingText.copyWith(color: _color(i)),
          ),
        ),
      const SizedBox(height: 4),
      Text(question.explanation, style: readingText),
    ],
  );

  String _tag(int i) => switch ((i == question.answer, i == picked)) {
    (true, true) => '  (정답, 내 답)',
    (true, false) => '  (정답)',
    (false, true) => '  (내 답)',
    _ => '',
  };

  Color _color(int i) => i == question.answer
      ? pixelGold
      : i == picked
      ? pixelRed
      : pixelDim;
}
