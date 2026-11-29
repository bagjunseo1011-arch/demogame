import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'question.dart';

String choiceLetter(int index) => 'ABCD'[index];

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
      Text('해설: ${question.explanation}', style: readingText),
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
