import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/dates.dart';
import '../../core/theme.dart';
import '../quiz/ai_explanation.dart';
import '../quiz/question.dart';
import '../quiz/question_bank.dart';
import '../quiz/question_views.dart';
import 'wrong_notes.dart';

class WrongNotesScreen extends ConsumerWidget {
  const WrongNotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wrong = ref.watch(wrongAnswersProvider);
    final bank = ref.watch(questionBankProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('오답 노트')),
      body: switch ((wrong, bank)) {
        (AsyncData(value: final list), AsyncData(value: final questions)) =>
          // Still to review first; solved ones stay below as a record.
          _Notes([
            for (final solved in [false, true])
              for (final w in list)
                if (w.resolved == solved)
                  if (questions[w.id] case final q?) (w, q),
          ]),
        (AsyncError(), _) || (_, AsyncError()) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('오답 노트를 불러오지 못했습니다.'),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () {
                  ref.invalidate(wrongAnswersProvider);
                  ref.invalidate(questionBankProvider);
                },
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
        _ => const Center(child: Text('불러오는 중...')),
      },
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes(this.notes);
  final List<(WrongAnswer, Question)> notes;

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            '오답이 없습니다. 전투에서 틀린 문제가 여기에 모입니다.',
            style: TextStyle(color: pixelDim),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: notes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final (wrong, question) = notes[i];
        // The list is live: state must stay with its question when it reorders.
        return _NoteTile(wrong, question, key: ValueKey(question.id));
      },
    );
  }
}

/// One wrong answer. Opened, it stands up from the page with its review.
class _NoteTile extends StatefulWidget {
  const _NoteTile(this.wrong, this.question, {super.key});
  final WrongAnswer wrong;
  final Question question;

  @override
  State<_NoteTile> createState() => _NoteTileState();
}

class _NoteTileState extends State<_NoteTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final wrong = widget.wrong;
    final question = widget.question;
    return PixelPanel(
      border: _open ? pixelGold : pixelLine,
      padding: EdgeInsets.zero,
      shadow: _open,
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          onExpansionChanged: (open) => setState(() => _open = open),
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: pixelGold,
          collapsedIconColor: pixelDim,
          title: Text(
            question.text,
            maxLines: _open ? null : 2,
            overflow: _open ? null : TextOverflow.ellipsis,
            style: readingText,
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${wrong.resolved ? '해결됨' : '복습 대기'} · '
              '${question.category.label} · 오답 ${wrong.wrongCount}회 · '
              '${koreanDateTime(wrong.lastWrongAt)}',
              style: TextStyle(color: wrong.resolved ? pixelDim : pixelGold),
            ),
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            QuestionReview(question, picked: wrong.lastPicked),
            const SizedBox(height: 12),
            AiExplanation(question: question, picked: wrong.lastPicked),
          ],
        ),
      ),
    );
  }
}
