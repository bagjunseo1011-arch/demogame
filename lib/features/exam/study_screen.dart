import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/dates.dart';
import '../../core/theme.dart';
import '../wrong_note/wrong_notes.dart';
import 'exam.dart';

/// The study tab: the exam countdown, the wrong-answer note and exam sign-up.
class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({super.key});

  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen> {
  // An app left open overnight must show the new day when it comes back.
  late final _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exams = ref.watch(examsProvider);
    final today = seoulToday();
    final upcoming = [
      for (final e in exams.value ?? const <Exam>[])
        if (daysUntil(e.date, today) >= 0) e,
    ]..sort((a, b) => a.date.compareTo(b.date));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ...exams.when(
          loading: () => const [Text('불러오는 중...')],
          error: (_, _) => [
            const Text('시험 정보를 불러오지 못했습니다.'),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => ref.invalidate(examsProvider),
              child: const Text('다시 시도'),
            ),
          ],
          data: (_) => upcoming.isEmpty
              ? const [_EmptyExamCard()]
              : [
                  for (final e in upcoming) ...[
                    _ExamCard(e, today),
                    const SizedBox(height: 8),
                  ],
                ],
        ),
        const SizedBox(height: 4),
        const _WrongNoteCard(),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => context.push('/exam/new'),
          child: const Text('시험 등록'),
        ),
      ],
    );
  }
}

class _WrongNoteCard extends ConsumerWidget {
  const _WrongNoteCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wrong = ref.watch(wrongAnswersProvider).value;
    final waiting = wrong?.where((w) => !w.resolved).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('오답 노트'),
            const SizedBox(height: 8),
            Text(switch (waiting) {
              null => '불러오는 중...',
              0 => '복습할 문제가 없습니다. 전투에서 틀린 문제가 여기에 모입니다.',
              _ => '복습 대기 $waiting문제 · 다음 전투에서 먼저 나옵니다.',
            }, style: const TextStyle(color: pixelDim)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.push('/study/wrong'),
              child: const Text('오답 노트 보기'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyExamCard extends StatelessWidget {
  const _EmptyExamCard();

  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Text('준비 중인 시험을 등록해 주세요.'),
    ),
  );
}

class _ExamCard extends StatelessWidget {
  const _ExamCard(this.exam, this.today);
  final Exam exam;
  final DateTime today;

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: const RoundedRectangleBorder(),
        content: Text('${exam.type.label} 시험을 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (ok ?? false) await deleteExam(exam.id);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  Text(exam.type.label),
                  const SizedBox(height: 8),
                  Text(
                    ddayLabel(daysUntil(exam.date, today)),
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(color: pixelGold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${koreanDate(exam.date)} · 목표 Lv.${exam.targetLevel}',
                    style: const TextStyle(color: pixelDim),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: '시험 삭제',
              icon: const Icon(Icons.delete_outline, color: pixelDim),
              onPressed: () => _confirmDelete(context),
            ),
          ],
        ),
      ),
    );
  }
}
