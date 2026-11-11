import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../auth/auth_providers.dart';
import 'quest.dart';
import 'question_views.dart';

const _model = 'gemini-3.8-flash';
const _timeout = Duration(seconds: 20);

/// What Gemini is told about one missed question.
String explanationPrompt(Question q, int? picked) {
  final choices = [
    for (final (i, c) in q.choices.indexed) '${choiceLetter(i)}. $c',
  ].join('\n');
  final answer = '${choiceLetter(q.answer)}. ${q.choices[q.answer]}';
  final mine = picked == null
      ? '기록 없음'
      : '${choiceLetter(picked)}. ${q.choices[picked]}';
  return '''
당신은 ${q.category.label} 시험을 준비하는 학습자의 튜터입니다.
학습자가 틀린 문제를 한국어로 설명해 주세요.
학습자가 왜 그 답을 골랐을지 짚고, 정답인 이유와 비슷한 문제에서 쓸 요령을 다섯 문장 이내로 쓰세요.
마크다운 없이 평문으로 쓰세요.

문제: ${q.text}
보기:
$choices
정답: $answer
학습자의 답: $mine
기본 해설: ${q.explanation}
''';
}

Future<String> _fetchExplanation(Question q, int? picked) async {
  final model = FirebaseAI.googleAI().generativeModel(model: _model);
  final response = await model
      .generateContent([Content.text(explanationPrompt(q, picked))])
      .timeout(_timeout);
  final text = response.text?.trim();
  if (text == null || text.isEmpty) throw StateError('empty answer');
  return text;
}

/// A subscriber's button for a tailored explanation. A failure only shows a
/// note here: the basic explanation stays on screen above it.
class AiExplanation extends ConsumerStatefulWidget {
  const AiExplanation({super.key, required this.question, this.picked});
  final Question question;
  final int? picked;

  @override
  ConsumerState<AiExplanation> createState() => _AiExplanationState();
}

class _AiExplanationState extends ConsumerState<AiExplanation> {
  bool _loading = false, _failed = false;
  String? _text;

  Future<void> _ask() async {
    if (!(ref.read(profileProvider).value?.isPremium ?? false)) {
      await context.push('/subscribe');
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final text = await _fetchExplanation(widget.question, widget.picked);
      if (mounted) setState(() => _text = text);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = _text;
    if (text != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('AI 맞춤 해설', style: TextStyle(color: pixelGold)),
          const SizedBox(height: 4),
          Text(text, style: readingText),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: _loading ? null : _ask,
          child: Text(_loading ? '해설을 만드는 중...' : 'AI 맞춤 해설'),
        ),
        if (_failed) ...[
          const SizedBox(height: 4),
          const Text(
            'AI 해설을 불러오지 못했습니다. 위의 기본 해설을 확인해 주세요.',
            style: TextStyle(color: pixelRed),
          ),
        ],
      ],
    );
  }
}
