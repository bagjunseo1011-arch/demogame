import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/quiz_result.dart';
import '../../core/theme.dart';
import '../exam/exam.dart';
import '../wrong_note/wrong_notes.dart';
import 'question.dart';
import 'question_bank.dart';
import 'question_views.dart';

/// How long a wrong answer's explanation stays before the battle goes on.
const explanationHold = Duration(seconds: 2);

/// Asks one question for an attack, then reports it. Difficulty 3 for a heavy
/// attack, 1–2 otherwise; [used] ids are not asked again this battle.
class QuizPanel extends ConsumerStatefulWidget {
  const QuizPanel({
    super.key,
    required this.difficulties,
    required this.label,
    required this.used,
    required this.onAnswered,
  });

  /// Which difficulties may be asked: {3} for a hard skill.
  final Set<int> difficulties;

  /// What the question is for, shown above it: an attack or a skill's name.
  final String label;
  final Set<String> used;
  final void Function(QuizResult result, int picked) onAnswered;

  @override
  ConsumerState<QuizPanel> createState() => _QuizPanelState();
}

class _QuizPanelState extends ConsumerState<QuizPanel> {
  Question? _question;
  int? _picked;
  bool _canGoOn = false;
  bool _sent = false;
  Timer? _hold;

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  Question? _pick() {
    final bank = ref.watch(questionBankProvider).value;
    final wrong = ref.watch(wrongAnswersProvider).value;
    final exams = ref.watch(examsProvider).value;
    if (bank == null || wrong == null || exams == null) return null;
    final types = {for (final e in exams) e.type};
    final mine = [
      for (final q in bank.values)
        if (types.contains(q.examType)) q,
    ];
    return pickQuestion(
      // No exam yet, or none of its questions: ask from the whole bank.
      pool: mine.isEmpty ? bank.values : mine,
      wrong: wrong,
      used: widget.used,
      difficulties: widget.difficulties,
      random: Random(),
    );
  }

  void _answer(int i) {
    final q = _question!;
    setState(() => _picked = i);
    // A right answer goes straight on; a wrong one holds its explanation.
    _hold = Timer(
      i == q.answer ? const Duration(milliseconds: 700) : explanationHold,
      () {
        if (!mounted) return;
        if (i == q.answer) return _done();
        setState(() => _canGoOn = true);
      },
    );
  }

  void _done() {
    if (_sent) return;
    _sent = true;
    widget.onAnswered(_question!.grade(_picked!), _picked!);
  }

  @override
  Widget build(BuildContext context) {
    final q = _question ??= _pick();
    if (q == null) {
      // An empty bank has nothing to ask: offer the same retry as an error.
      final bank = ref.watch(questionBankProvider);
      final failed =
          bank.hasError ||
          bank.value?.isEmpty == true ||
          ref.watch(wrongAnswersProvider).hasError ||
          ref.watch(examsProvider).hasError;
      return Padding(
        padding: const EdgeInsets.all(16),
        child: failed
            ? OutlinedButton(
                onPressed: () {
                  ref.invalidate(questionBankProvider);
                  ref.invalidate(wrongAnswersProvider);
                  ref.invalidate(examsProvider);
                },
                child: const Text('문제를 불러오지 못했습니다. 다시 시도'),
              )
            : const Text('문제를 불러오는 중...', textAlign: TextAlign.center),
      );
    }
    final picked = _picked;
    final right = picked != null && picked == q.answer;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${widget.label} · ${q.category.label} · 난이도 ${q.difficulty}',
          style: const TextStyle(color: pixelDim, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(q.text),
        const SizedBox(height: 8),
        for (final (i, choice) in q.choices.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                // Answered buttons are disabled, so the colour goes there.
                disabledForegroundColor: i == q.answer
                    ? pixelGreen
                    : i == picked
                    ? pixelRed
                    : pixelDim,
                side: picked != null && (i == q.answer || i == picked)
                    ? BorderSide(color: i == q.answer ? pixelGreen : pixelRed)
                    : null,
              ),
              onPressed: picked == null ? () => _answer(i) : null,
              child: Text('${choiceLetter(i)}. $choice'),
            ),
          ),
        if (picked != null) ...[
          const SizedBox(height: 4),
          Text(
            right ? '정답!' : '오답 · 정답 ${choiceLetter(q.answer)}',
            style: TextStyle(color: right ? pixelGreen : pixelRed),
          ),
          if (!right) ...[
            Text(q.explanation, style: const TextStyle(color: pixelDim)),
            const SizedBox(height: 4),
            FilledButton(
              onPressed: _canGoOn ? _done : null,
              child: const Text('다음'),
            ),
          ],
        ],
      ],
    );
  }
}
