import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/game_rules.dart';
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
/// attack, 1–2 otherwise; [used] ids are not asked again this battle. A missed
/// question asked again shows its choices in a new order, but [onAnswered]
/// still gets the index into the question's own choices.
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
  final _random = Random();
  Question? _question;

  /// Screen order of the choices for a missed question asked again.
  List<int>? _order;

  /// The choice made, as an index into the question's own choices.
  int? _picked;
  bool _explained = false;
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
    final q = pickQuestion(
      // No exam yet, or none of its questions: ask from the whole bank.
      pool: mine.isEmpty ? bank.values : mine,
      wrong: wrong,
      used: widget.used,
      difficulties: widget.difficulties,
      random: _random,
    );
    if (q != null && wrong.any((w) => w.id == q.id && !w.resolved)) {
      _order = reviewOrder(q, _random);
    }
    return q;
  }

  /// Opens [_canGoOn] once the explanation has been up for a while.
  void _holdExplanation() {
    _hold?.cancel();
    _hold = Timer(explanationHold, () {
      if (mounted) setState(() => _canGoOn = true);
    });
  }

  void _answer(int i) {
    final right = i == _question!.answer;
    setState(() {
      _picked = i;
      _canGoOn = right;
    });
    // A wrong answer holds its explanation; a right one may open it.
    if (!right) _holdExplanation();
  }

  void _explain() {
    setState(() {
      _explained = true;
      _canGoOn = false;
    });
    _holdExplanation();
  }

  void _done() {
    if (_sent) return;
    _sent = true;
    widget.onAnswered(
      _question!.grade(_picked!, explained: _explained),
      _picked!,
    );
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
    final order = _order ?? [for (var i = 0; i < q.choices.length; i++) i];
    const bonus = GameRules.expPerExplanation;
    final next = FilledButton(
      onPressed: _canGoOn ? _done : null,
      child: const Text('다음'),
    );
    final panel = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${widget.label} · ${q.category.label} · 난이도 ${q.difficulty}'
          '${_order != null ? ' · 복습 (보기 순서 바뀜)' : ''}',
          style: const TextStyle(color: pixelDim, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(q.text, style: readingText),
        const SizedBox(height: 8),
        for (final (i, at) in order.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: _Choice(
              text: '${choiceLetter(i)}. ${q.choices[at]}',
              state: picked == null
                  ? null
                  : at == q.answer
                  ? ('정답', pixelGreen)
                  : at == picked
                  ? ('내 답', pixelRed)
                  : null,
              onPressed: picked == null ? () => _answer(at) : null,
            ),
          ),
        if (picked != null) ...[
          const SizedBox(height: 8),
          if (!right || _explained)
            PixelPanel(
              border: right ? pixelGreen : pixelRed,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    right
                        ? '정답! · 해설 확인 EXP +$bonus'
                        : '오답 · 정답 ${choiceLetter(order.indexOf(q.answer))}',
                    style: TextStyle(color: right ? pixelGreen : pixelRed),
                  ),
                  const SizedBox(height: 4),
                  Text(q.explanation, style: const TextStyle(color: pixelDim)),
                ],
              ),
            )
          else
            const Text('정답!', style: TextStyle(color: pixelGreen)),
          const SizedBox(height: 4),
          if (right && !_explained)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _explain,
                    child: const Text('해설 보기 +$bonus EXP'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: next),
              ],
            )
          else
            next,
        ],
      ],
    );
    // A wrong answer shakes the panel once. Always the same wrapper, so the
    // choices are not rebuilt from scratch when it starts.
    final shake =
        picked != null && !right && !MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: shake ? 1 : 0),
      duration: const Duration(milliseconds: 360),
      builder: (_, t, child) => Transform.translate(
        offset: Offset(6 * sin(t * pi * 6) * (1 - t), 0),
        child: child,
      ),
      child: panel,
    );
  }
}

/// One answer: plain until answered, then outlined and tagged as the right
/// answer (green) or the learner's own wrong one (red).
class _Choice extends StatelessWidget {
  const _Choice({required this.text, this.state, this.onPressed});
  final String text;
  final (String, Color)? state;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final (tag, color) = state ?? ('', pixelDim);
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        // Answered buttons are disabled, so the colour goes there.
        disabledForegroundColor: color,
        backgroundBuilder: state == null
            ? null
            : (context, states, child) => DecoratedBox(
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  border: Border.all(color: color, width: 2),
                ),
                child: child,
              ),
      ),
      onPressed: onPressed,
      child: Row(
        children: [
          Expanded(child: Text(text)),
          if (tag.isNotEmpty) Text(tag, style: TextStyle(color: color)),
        ],
      ),
    );
  }
}
