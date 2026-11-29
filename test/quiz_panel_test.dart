import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/quiz_result.dart';
import 'package:study_quest/features/exam/exam.dart';
import 'package:study_quest/features/quiz/question.dart';
import 'package:study_quest/features/quiz/question_bank.dart';
import 'package:study_quest/features/quiz/quiz_panel.dart';
import 'package:study_quest/features/wrong_note/wrong_notes.dart';

const question = Question(
  id: 'q1',
  examType: ExamType.toeic,
  category: QuizCategory.grammar,
  difficulty: 1,
  text: '문제',
  choices: ['apple', 'banana', 'cherry', 'durian'],
  answer: 0,
  explanation: '사과가 정답인 이유',
  source: '자체 제작',
);

/// Shows the panel with [question] as the only one in the bank and returns
/// what it reports: the result and the picked index.
Future<List<(QuizResult, int)>> show(
  WidgetTester tester, {
  List<WrongAnswer> wrong = const [],
}) async {
  final sent = <(QuizResult, int)>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        questionBankProvider.overrideWith((ref) async => {'q1': question}),
        wrongAnswersProvider.overrideWith((ref) => Stream.value(wrong)),
        examsProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: QuizPanel(
              difficulties: const {1, 2},
              label: '공격',
              used: const {},
              onAnswered: (r, picked) => sent.add((r, picked)),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return sent;
}

bool enabled(WidgetTester tester, String label) =>
    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, label))
        .onPressed !=
    null;

void main() {
  testWidgets('정답 뒤 다음을 누르면 해설 보너스 없이 넘어간다', (tester) async {
    final sent = await show(tester);
    await tester.tap(find.text('A. apple'));
    await tester.pump();
    expect(find.text('정답!'), findsOneWidget);
    await tester.tap(find.text('다음'));
    expect(sent.single.$1.correct, isTrue);
    expect(sent.single.$1.explained, isFalse);
  });

  testWidgets('정답 뒤 해설을 열면 2초 뒤에 넘어갈 수 있고 보너스가 붙는다', (tester) async {
    final sent = await show(tester);
    await tester.tap(find.text('A. apple'));
    await tester.pump();
    await tester.tap(find.text('해설 보기 +5 EXP'));
    await tester.pump();
    expect(find.text('사과가 정답인 이유'), findsOneWidget);
    expect(enabled(tester, '다음'), isFalse);
    await tester.pump(explanationHold);
    expect(enabled(tester, '다음'), isTrue);
    await tester.tap(find.text('다음'));
    expect(sent.single.$1.explained, isTrue);
  });

  testWidgets('다시 나온 오답은 보기 순서가 바뀌고, 고른 답은 원래 번호로 알린다', (tester) async {
    final sent = await show(
      tester,
      wrong: [
        WrongAnswer(
          id: 'q1',
          wrongCount: 1,
          lastWrongAt: DateTime.utc(2026, 11, 1),
        ),
      ],
    );
    expect(find.textContaining('복습 (보기 순서 바뀜)'), findsOneWidget);
    expect(find.text('A. apple'), findsNothing);
    await tester.tap(find.textContaining('banana'));
    await tester.pumpAndSettle();
    await tester.pump(explanationHold);
    await tester.tap(find.text('다음'));
    expect(sent.single.$1.correct, isFalse);
    expect(sent.single.$2, 1);
  });
}
