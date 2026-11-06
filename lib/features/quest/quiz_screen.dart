import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import 'quest.dart';
import 'question_views.dart';

class QuizScreen extends StatelessWidget {
  const QuizScreen({super.key, required this.date});
  final String date;

  @override
  Widget build(BuildContext context) => QuestLoader(
    date: date,
    builder: (quest, questions) => _Quiz(quest, questions),
  );
}

class _Quiz extends StatefulWidget {
  const _Quiz(this.quest, this.questions);
  final Quest quest;
  final List<Question> questions;

  @override
  State<_Quiz> createState() => _QuizState();
}

class _QuizState extends State<_Quiz> {
  late final _answers = [...widget.quest.answers];
  late int _index = _answers.contains(null)
      ? _answers.indexOf(null)
      : _answers.length - 1;
  var _busy = false;

  void _pick(int choice) {
    setState(() => _answers[_index] = choice);
    saveDraft(widget.quest.date, _answers);
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await submitQuest(widget.quest, widget.questions, _answers);
      if (mounted) {
        context.pushReplacement('/quest/result/${widget.quest.date}?fresh=1');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('제출하지 못했습니다. 연결을 확인하고 다시 시도해 주세요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final question = widget.questions[_index];
    final last = _index == widget.questions.length - 1;
    final picked = _answers[_index];
    return Scaffold(
      appBar: AppBar(
        title: Text('오늘의 퀘스트 ${_index + 1}/${widget.questions.length}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          QuestionHeader(
            question,
            review: widget.quest.reviewIds.contains(question.id),
          ),
          const SizedBox(height: 12),
          Text(question.text, style: readingText),
          const SizedBox(height: 16),
          for (final (i, choice) in question.choices.indexed) ...[
            _ChoiceButton(
              text: '${choiceLetter(i)}. $choice',
              selected: picked == i,
              onPressed: _busy ? null : () => _pick(i),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (_index > 0) ...[
                OutlinedButton(
                  onPressed: _busy ? null : () => setState(() => _index--),
                  child: const Text('이전'),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: FilledButton(
                  onPressed: picked == null || _busy
                      ? null
                      : last
                      ? _submit
                      : () => setState(() => _index++),
                  child: Text(last ? (_busy ? '제출 중...' : '제출') : '다음'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.text,
    required this.selected,
    required this.onPressed,
  });
  final String text;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    inMutuallyExclusiveGroup: true,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.all(12),
        foregroundColor: selected ? pixelGold : pixelText,
        side: BorderSide(color: selected ? pixelGold : pixelLine, width: 2),
      ),
      onPressed: onPressed,
      child: Text(text, style: readingText),
    ),
  );
}
