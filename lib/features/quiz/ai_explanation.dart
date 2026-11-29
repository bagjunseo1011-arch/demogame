import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/theme.dart';
import '../auth/auth_providers.dart';
import 'question.dart';
import 'question_views.dart';

/// Tried in order until one starts answering. 3.5 answered sooner in testing.
const _models = ['gemini-3.5-flash', 'gemini-3.8-flash'];

/// The longest wait for the next piece of text before giving up on a model.
const _quiet = Duration(seconds: 20);

/// A Gemini API key of your own, from --dart-define-from-file=dart_defines.json.
/// With it the app calls Gemini directly; without it, through Firebase AI Logic.
// ponytail: the key ships inside the APK and can be pulled out of it. Fine
// for a personal test build with a daily quota on the key; move the call to a
// server before anyone else gets the app.
const _geminiKey = String.fromEnvironment('GEMINI_API_KEY');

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

/// The answer text in one server-sent event line of streamGenerateContent,
/// or null for lines that carry none (blank lines, thoughts, metadata).
String? geminiChunkText(String line) {
  if (!line.startsWith('data:')) return null;
  final data = jsonDecode(line.substring(5)) as Map<String, dynamic>;
  final candidates = data['candidates'] as List?;
  if (candidates == null || candidates.isEmpty) return null;
  final content = (candidates.first as Map)['content'] as Map?;
  final text = [
    for (final p in (content?['parts'] as List?) ?? const [])
      if (p is Map && p['thought'] != true && p['text'] is String)
        p['text'] as String,
  ].join();
  return text.isEmpty ? null : text;
}

Stream<String> _viaKey(String model, String prompt) async* {
  final client = http.Client();
  try {
    final request =
        http.Request(
            'POST',
            Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/'
              '$model:streamGenerateContent?alt=sse',
            ),
          )
          ..headers.addAll({
            'content-type': 'application/json',
            'x-goog-api-key': _geminiKey,
          })
          ..body = jsonEncode({
            'contents': [
              {
                'role': 'user',
                'parts': [
                  {'text': prompt},
                ],
              },
            ],
          });
    final response = await client.send(request);
    if (response.statusCode != 200) {
      final body = await response.stream.bytesToString();
      throw http.ClientException('gemini ${response.statusCode}: $body');
    }
    yield* response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .map(geminiChunkText)
        .where((t) => t != null)
        .cast<String>();
  } finally {
    client.close();
  }
}

Stream<String> _viaFirebase(String model, String prompt) =>
    FirebaseAI.googleAI()
        .generativeModel(model: model)
        .generateContentStream([Content.text(prompt)])
        .map((r) => r.text ?? '')
        .where((t) => t.isNotEmpty);

/// The explanation as it is written. A model that has not started within
/// [_quiet] is dropped for the next one; once text has arrived there is no
/// switching, so a later failure ends the stream with an error.
Stream<String> _streamExplanation(Question q, int? picked) async* {
  final prompt = explanationPrompt(q, picked);
  Object? failure;
  for (final name in _models) {
    var started = false;
    try {
      final chunks = _geminiKey.isEmpty
          ? _viaFirebase(name, prompt)
          : _viaKey(name, prompt);
      await for (final chunk in chunks.timeout(_quiet)) {
        started = true;
        yield chunk;
      }
      if (started) return;
      failure = StateError('empty answer');
    } catch (e) {
      if (started) rethrow;
      failure = e;
      debugPrint('ai explanation ($name) failed: $e');
    }
  }
  throw failure!;
}

/// Keeps an AI explanation the learner flagged as wrong under
/// users/{uid}/reports, where the existing rules already let them write.
/// Whoever checks the bank reads them with a collection-group query.
Future<void> reportExplanation(Question q, int? picked, String text) =>
    userDoc(FirebaseAuth.instance.currentUser!.uid).collection('reports').add({
      'qid': q.id,
      'picked': picked,
      'text': text,
      'at': FieldValue.serverTimestamp(),
    });

/// A button for a tailored explanation that fills in as it is written. A
/// failure only shows a note here: the basic explanation stays above it.
class AiExplanation extends StatefulWidget {
  const AiExplanation({super.key, required this.question, this.picked});
  final Question question;
  final int? picked;

  @override
  State<AiExplanation> createState() => _AiExplanationState();
}

class _AiExplanationState extends State<AiExplanation> {
  bool _loading = false, _failed = false;
  bool _reporting = false, _reported = false;
  String _text = '';
  StreamSubscription<String>? _sub;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _ask() {
    setState(() {
      _loading = true;
      _failed = false;
      _text = '';
    });
    _sub = _streamExplanation(widget.question, widget.picked).listen(
      (chunk) {
        if (mounted) setState(() => _text += chunk);
      },
      onError: (Object _) {
        if (mounted) {
          setState(() {
            _loading = false;
            _failed = true;
          });
        }
      },
      onDone: () {
        if (mounted) setState(() => _loading = false);
      },
    );
  }

  Future<void> _report() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _reporting = true);
    try {
      await reportExplanation(widget.question, widget.picked, _text.trim());
      if (mounted) setState(() => _reported = true);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('신고를 보내지 못했습니다. 다시 시도해 주세요.')),
      );
    } finally {
      if (mounted) setState(() => _reporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const failNote = Text(
      'AI 해설을 불러오지 못했습니다. 위의 기본 해설을 확인해 주세요.',
      style: TextStyle(color: pixelRed),
    );
    if (_text.isNotEmpty) {
      final answer = choiceLetter(widget.question.answer);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AI 맞춤 해설 · 정답 $answer 기준',
            style: const TextStyle(color: pixelGold),
          ),
          const SizedBox(height: 4),
          Text(_text.trim(), style: readingText),
          if (_loading) const Text('...', style: TextStyle(color: pixelDim)),
          if (_failed) ...[const SizedBox(height: 4), failNote],
          if (!_loading)
            _reported
                ? const Text(
                    '신고했습니다. 기본 해설과 정답을 기준으로 봐 주세요.',
                    style: TextStyle(color: pixelDim),
                  )
                : TextButton.icon(
                    onPressed: _reporting ? null : _report,
                    icon: const Icon(Icons.flag_outlined, size: 18),
                    label: const Text('해설이 이상해요'),
                  ),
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
        if (_failed) ...[const SizedBox(height: 4), failNote],
      ],
    );
  }
}
