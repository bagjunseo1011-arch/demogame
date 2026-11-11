import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/dates.dart';
import '../../core/game_rules.dart';
import '../../core/theme.dart';
import '../exam/exam.dart';
import 'quest.dart';

class QuestScreen extends ConsumerStatefulWidget {
  const QuestScreen({super.key});

  @override
  ConsumerState<QuestScreen> createState() => _QuestScreenState();
}

class _QuestScreenState extends ConsumerState<QuestScreen> {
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
    final next = nextExam(exams.value ?? const [], today);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        exams.when(
          loading: () => const Text('불러오는 중...'),
          error: (_, _) => Column(
            children: [
              const Text('시험 정보를 불러오지 못했습니다.'),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => ref.invalidate(examsProvider),
                child: const Text('다시 시도'),
              ),
            ],
          ),
          data: (_) =>
              next == null ? const _EmptyExamCard() : _ExamCard(next, today),
        ),
        const SizedBox(height: 12),
        _TodayQuestCard(date: dateKey(today), exam: next?.type),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => context.push('/quest/wrong'),
          child: const Text('오답 노트'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => context.push('/exam/new'),
          child: const Text('시험 등록'),
        ),
      ],
    );
  }
}

class _TodayQuestCard extends ConsumerStatefulWidget {
  const _TodayQuestCard({required this.date, required this.exam});
  final String date;
  final ExamType? exam;

  @override
  ConsumerState<_TodayQuestCard> createState() => _TodayQuestCardState();
}

class _TodayQuestCardState extends ConsumerState<_TodayQuestCard> {
  var _busy = false;

  Future<void> _start(ExamType exam) async {
    setState(() => _busy = true);
    try {
      final bank = await ref.read(questionBankProvider.future);
      // Reading offline before the first sync gives an empty bank, not an error.
      if (!bank.values.any((q) => q.examType == exam)) {
        ref.invalidate(questionBankProvider);
        throw StateError('no questions');
      }
      await startQuest(date: widget.date, exam: exam, bank: bank);
      if (mounted) context.push('/quest/play/${widget.date}');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('문제를 불러오지 못했습니다. 연결을 확인하고 다시 시도해 주세요.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final quest = ref.watch(questProvider(widget.date));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: quest.when(
            loading: () => const [Text('불러오는 중...')],
            error: (_, _) => [
              const Text('오늘의 퀘스트를 불러오지 못했습니다.'),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => ref.invalidate(questProvider(widget.date)),
                child: const Text('다시 시도'),
              ),
            ],
            data: (quest) => switch (quest) {
              null => _notStarted(),
              Quest(submitted: false) => _inProgress(quest),
              _ => _finished(quest),
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _notStarted() {
    final exam = widget.exam;
    if (exam == null) {
      return const [
        Text('오늘의 퀘스트'),
        SizedBox(height: 8),
        Text('시험을 등록하면 퀘스트가 열립니다.', style: TextStyle(color: pixelDim)),
      ];
    }
    return [
      const Text('오늘의 퀘스트'),
      const SizedBox(height: 8),
      Text(
        '${exam.label} ${GameRules.questSize}문제 · 시간 제한 없음',
        style: const TextStyle(color: pixelDim),
      ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _busy ? null : () => _start(exam),
        child: Text(_busy ? '준비 중...' : '퀘스트 시작'),
      ),
    ];
  }

  List<Widget> _inProgress(Quest quest) => [
    const Text('오늘의 퀘스트'),
    const SizedBox(height: 8),
    Text(
      '${quest.exam.label} ${quest.answeredCount}/${quest.answers.length} 풀이 중',
      style: const TextStyle(color: pixelDim),
    ),
    const SizedBox(height: 12),
    FilledButton(
      onPressed: () => context.push('/quest/play/${quest.date}'),
      child: const Text('이어서 풀기'),
    ),
  ];

  List<Widget> _finished(Quest quest) => [
    const Text('오늘의 퀘스트 완료'),
    const SizedBox(height: 8),
    Text(
      '${quest.score} / ${quest.answers.length}'
      '${quest.cleared ? ' · 클리어' : ''} · 내일 새 퀘스트가 열립니다.',
      style: const TextStyle(color: pixelDim),
    ),
    const SizedBox(height: 12),
    OutlinedButton(
      onPressed: () => context.push('/quest/result/${quest.date}'),
      child: const Text('결과 보기'),
    ),
  ];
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
