import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/dates.dart';
import '../../core/quiz_result.dart';
import '../../core/theme.dart';
import '../auth/auth_providers.dart';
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
        Text('학습', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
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
        const SizedBox(height: 8),
        const _WrongNoteCard(),
        const SizedBox(height: 8),
        const _AccuracyCard(),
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
    return PixelPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('오답 노트', style: Theme.of(context).textTheme.titleLarge),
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
    );
  }
}

/// Every answer given in battle so far, tallied per category.
// ponytail: reads every battle document; keep running totals on the user
// document if battles pile up into the thousands.
final _tallyProvider =
    StreamProvider<Map<QuizCategory, ({int right, int asked})>>((ref) {
      final uid = ref.watch(authProvider).value?.uid;
      if (uid == null) return Stream.value(const {});
      return userDoc(uid)
          .collection('battles')
          .snapshots()
          .map(
            (s) => tallyAnswers([
              for (final d in s.docs)
                for (final a in d.data()['answers'] as List? ?? const [])
                  Map<String, dynamic>.from(a as Map),
            ]),
          );
    });

/// Fewest answers in a category before it can be called the weak one.
const _weakAfter = 5;

/// How often each category is answered right, the weakest one marked.
class _AccuracyCard extends ConsumerWidget {
  const _AccuracyCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tally = ref.watch(_tallyProvider);
    final rows = [
      for (final c in QuizCategory.values)
        if (tally.value?[c] case final t? when t.asked > 0) (c, t),
    ];
    double rate(({int right, int asked}) t) => t.right / t.asked;
    final ranked = [
      for (final (c, t) in rows)
        if (t.asked >= _weakAfter) (c, rate(t)),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    // Weak only next to another category, and only if it trails it.
    final weak = ranked.length >= 2 && ranked[0].$2 < ranked[1].$2
        ? ranked[0].$1
        : null;
    return PixelPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('과목별 정답률', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          if (tally.isLoading && rows.isEmpty)
            const Text('불러오는 중...', style: TextStyle(color: pixelDim))
          else if (tally.hasError)
            const Text('기록을 불러오지 못했습니다.', style: TextStyle(color: pixelDim))
          else if (rows.isEmpty)
            const Text(
              '전투에서 문제를 풀면 과목별 정답률이 여기에 나옵니다.',
              style: TextStyle(color: pixelDim),
            ),
          for (final (c, t) in rows) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text(c.label)),
                if (c == weak) ...[
                  const Text('취약', style: TextStyle(color: pixelRed)),
                  const SizedBox(width: 8),
                ],
                Text(
                  '${(rate(t) * 100).round()}% '
                  '· ${t.right}/${t.asked}',
                  style: const TextStyle(color: pixelDim),
                ),
              ],
            ),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: rate(t),
              minHeight: 8,
              color: c == weak ? pixelRed : pixelGreen,
              backgroundColor: pixelLine,
              semanticsLabel: '${c.label} 정답률',
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyExamCard extends StatelessWidget {
  const _EmptyExamCard();

  @override
  Widget build(BuildContext context) =>
      const PixelPanel(child: Text('준비 중인 시험을 등록해 주세요.'));
}

/// The exam's countdown: a big raised D-day that turns red and blinks in
/// the last week, and how far the hero is from the exam's target level.
class _ExamCard extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final level = ref.watch(profileProvider).value?.level ?? 1;
    final days = daysUntil(exam.date, today);
    final soon = days <= 7;
    final dday = Text(
      ddayLabel(days),
      style: TextStyle(
        fontSize: 48,
        color: soon ? pixelRed : pixelGold,
        shadows: const [
          Shadow(color: Color(0xFF6A4A10), offset: Offset(2, 2)),
          Shadow(color: Color(0xFF07060B), offset: Offset(4, 4)),
        ],
      ),
    );
    return PixelPanel(
      border: soon ? pixelRed : pixelGold,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(exam.type.label)),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: pixelDim),
                onPressed: () => _confirmDelete(context),
                child: const Text('시험 삭제'),
              ),
            ],
          ),
          soon && !MediaQuery.disableAnimationsOf(context)
              ? _Blink(child: dday)
              : dday,
          const SizedBox(height: 8),
          Text(
            '${koreanDate(exam.date)} · 목표 Lv.${exam.targetLevel}',
            style: const TextStyle(color: pixelDim),
          ),
          const SizedBox(height: 12),
          Text(
            level >= exam.targetLevel ? '목표 레벨 달성' : '목표 레벨까지 Lv.$level',
            style: const TextStyle(color: pixelDim),
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: (level / exam.targetLevel).clamp(0.0, 1.0),
            minHeight: 8,
            color: pixelGold,
            backgroundColor: pixelLine,
            semanticsLabel: '목표 레벨까지',
          ),
        ],
      ),
    );
  }
}

/// Fades its child in and out, for a countdown that is nearly up.
class _Blink extends StatefulWidget {
  const _Blink({required this.child});
  final Widget child;

  @override
  State<_Blink> createState() => _BlinkState();
}

class _BlinkState extends State<_Blink> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.35,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _c, child: widget.child);
}
