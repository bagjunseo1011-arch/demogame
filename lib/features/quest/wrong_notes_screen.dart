import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/dates.dart';
import '../../core/theme.dart';
import 'ai_explanation.dart';
import 'quest.dart';
import 'question_views.dart';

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
          _Notes([
            for (final w in list)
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
            '오답이 없습니다. 퀘스트에서 틀린 문제가 여기에 모입니다.',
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
        return Card(
          // The list is live: state must stay with its question when it reorders.
          key: ValueKey(question.id),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: pixelGold,
            collapsedIconColor: pixelDim,
            title: Text(question.text, style: readingText),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${question.category.label} · 오답 ${wrong.wrongCount}회 · '
                '${koreanDateTime(wrong.lastWrongAt)}',
                style: const TextStyle(color: pixelDim),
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
        );
      },
    );
  }
}
