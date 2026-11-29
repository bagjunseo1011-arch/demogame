import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/quiz_result.dart';
import 'package:study_quest/features/exam/exam.dart';
import 'package:study_quest/features/quiz/question.dart';

Question q(
  String id, {
  int difficulty = 1,
  ExamType exam = ExamType.toeic,
  QuizCategory category = QuizCategory.grammar,
}) => Question(
  id: id,
  examType: exam,
  category: category,
  difficulty: difficulty,
  text: id,
  choices: const ['a', 'b', 'c', 'd'],
  answer: 0,
  explanation: '',
  source: '자체 제작',
);

WrongAnswer miss(String id, int count, {int day = 1, bool resolved = false}) =>
    WrongAnswer(
      id: id,
      wrongCount: count,
      lastWrongAt: DateTime.utc(2026, 11, day),
      resolved: resolved,
    );

Question? pick(
  List<Question> pool, {
  List<WrongAnswer> wrong = const [],
  Set<String> used = const {},
  Set<int> difficulties = const {1, 2},
  int seed = 1,
}) => pickQuestion(
  pool: pool,
  wrong: wrong,
  used: used,
  difficulties: difficulties,
  random: Random(seed),
);

void main() {
  group('문제 문서', () {
    test('v2 필드를 읽는다', () {
      final question = Question.fromMap('voc-001', {
        'examType': 'toeic',
        'category': 'vocab',
        'difficulty': 3,
        'question': 'Q',
        'choices': ['a', 'b', 'c', 'd'],
        'answer': 2,
        'explanation': 'E',
        'source': '자체 제작',
      });
      expect(question.examType, ExamType.toeic);
      expect(question.category, QuizCategory.vocab);
      expect(question.difficulty, 3);
      expect(question.source, '자체 제작');
    });

    test('실제 프로젝트에 남은 v1 문서도 읽는다', () {
      final question = Question.fromMap('eng-001', {
        'exam': 'engineer',
        'subject': 'engineer',
        'question': 'Q',
        'choices': ['a', 'b', 'c', 'd'],
        'answer': 0,
        'explanation': 'E',
      });
      expect(question.examType, ExamType.engineer);
      expect(question.category, QuizCategory.engineer);
      expect(question.difficulty, 2);
      expect(question.source, '자체 제작');
    });

    test('퀴즈 결과로 바꿀 때 과목과 난이도를 넘긴다', () {
      final result = q(
        'x',
        difficulty: 3,
        category: QuizCategory.vocab,
      ).grade(0);
      expect(result.qid, 'x');
      expect(result.correct, isTrue);
      expect(result.category, QuizCategory.vocab);
      expect(result.difficulty, 3);
      expect(q('x').grade(2).correct, isFalse);
    });

    test('오답 문서의 resolved가 없으면 미해결로 본다', () {
      final w = WrongAnswer.fromMap('q', {
        'wrongCount': 1,
        'lastWrongAt': DateTime.utc(2026, 11, 6),
      });
      expect(w.resolved, isFalse);
    });
  });

  group('복습 보기 순서', () {
    test('다시 나온 오답은 정답 위치가 바뀌고 보기는 하나도 빠지지 않는다', () {
      for (var answer = 0; answer < 4; answer++) {
        final question = Question.fromMap('q', {
          'examType': 'toeic',
          'category': 'grammar',
          'question': 'Q',
          'choices': ['a', 'b', 'c', 'd'],
          'answer': answer,
          'explanation': 'E',
        });
        for (var seed = 0; seed < 50; seed++) {
          final order = reviewOrder(question, Random(seed));
          expect(order.toSet(), {0, 1, 2, 3});
          expect(order.indexOf(answer), isNot(answer));
        }
      }
    });
  });

  group('과목별 정답률', () {
    test('전투 기록의 답을 과목마다 맞힌 수와 푼 수로 센다', () {
      final t = tallyAnswers([
        {'category': 'grammar', 'correct': true},
        {'category': 'grammar', 'correct': false},
        {'category': 'engineer', 'correct': true},
        {'category': 'subject-from-v1', 'correct': true},
        {'correct': true},
      ]);
      expect(t[QuizCategory.grammar], (right: 1, asked: 2));
      expect(t[QuizCategory.engineer], (right: 1, asked: 1));
      expect(t.containsKey(QuizCategory.vocab), isFalse);
      expect(t.length, 2);
    });
  });

  group('출제', () {
    final mixed = [
      for (var i = 0; i < 6; i++) q('easy$i', difficulty: 1 + i % 2),
      for (var i = 0; i < 3; i++) q('hard$i', difficulty: 3),
    ];

    test('미해결 오답 중 많이 틀린 문제를 먼저 낸다', () {
      final picked = pick(
        mixed,
        wrong: [miss('easy1', 1), miss('easy3', 3), miss('easy5', 2)],
      );
      expect(picked!.id, 'easy3');
    });

    test('틀린 횟수가 같으면 오래된 오답을 먼저 낸다', () {
      final picked = pick(
        mixed,
        wrong: [miss('easy1', 2, day: 9), miss('easy4', 2, day: 3)],
      );
      expect(picked!.id, 'easy4');
    });

    test('해결한 오답은 우선 출제하지 않는다', () {
      for (var seed = 0; seed < 20; seed++) {
        final picked = pick(
          mixed,
          wrong: [miss('easy0', 9, resolved: true)],
          used: const {'easy1', 'easy2', 'easy3', 'easy4', 'easy5'},
          seed: seed,
        );
        expect(picked!.id, 'easy0');
      }
      final fresh = {
        for (var seed = 0; seed < 30; seed++)
          pick(
            mixed,
            wrong: [miss('easy0', 9, resolved: true)],
            seed: seed,
          )!.id,
      };
      expect(fresh.length, greaterThan(1));
    });

    test('요청한 난이도만 낸다', () {
      for (var seed = 0; seed < 30; seed++) {
        expect(pick(mixed, difficulties: {3}, seed: seed)!.difficulty, 3);
        expect(pick(mixed, seed: seed)!.difficulty, lessThan(3));
      }
    });

    test('난이도에 맞는 오답이 없으면 다른 난이도 오답보다 새 문제를 낸다', () {
      final picked = pick(mixed, wrong: [miss('easy0', 5)], difficulties: {3});
      expect(picked!.difficulty, 3);
    });

    test('한 전투에서 낸 문제는 다시 내지 않는다', () {
      final used = <String>{};
      for (var i = 0; i < 6; i++) {
        final picked = pick(mixed, used: used, seed: i)!;
        expect(used.contains(picked.id), isFalse);
        used.add(picked.id);
      }
    });

    test('그 난이도를 다 쓰면 다른 난이도에서, 다 쓰면 다시 처음부터 낸다', () {
      final hardUsed = {'hard0', 'hard1', 'hard2'};
      expect(pick(mixed, used: hardUsed, difficulties: {3}), isNotNull);
      expect(
        pick(mixed, used: hardUsed, difficulties: {3})!.difficulty,
        lessThan(3),
      );
      final all = {for (final m in mixed) m.id};
      expect(pick(mixed, used: all), isNotNull);
    });

    test('문제가 없으면 null이다', () {
      expect(pick(const []), isNull);
    });

    test('같은 시드면 같은 문제를 낸다', () {
      expect(pick(mixed, seed: 7)!.id, pick(mixed, seed: 7)!.id);
    });
  });

  group('시드 문제은행', () {
    final raw = jsonDecode(File('seed/questions.json').readAsStringSync());
    final list = (raw as List).cast<Map<String, dynamic>>();
    final bank = [for (final m in list) Question.fromMap(m['id'] as String, m)];

    test('토익 50 · 정보처리기사 50, v2 필드를 모두 가진다', () {
      expect(bank.map((e) => e.id).toSet(), hasLength(100));
      expect(bank.map((e) => e.text).toSet(), hasLength(100));
      expect(bank.where((e) => e.examType == ExamType.toeic), hasLength(50));
      expect(bank.where((e) => e.examType == ExamType.engineer), hasLength(50));
      expect(
        bank.where((e) => e.category == QuizCategory.grammar),
        hasLength(25),
      );
      expect(
        bank.where((e) => e.category == QuizCategory.vocab),
        hasLength(25),
      );
      for (final m in list) {
        for (final key in ['examType', 'category', 'difficulty', 'source']) {
          expect(m.containsKey(key), isTrue, reason: '${m['id']} $key');
        }
        expect(m.containsKey('exam'), isFalse, reason: '${m['id']}');
        expect(m.containsKey('subject'), isFalse, reason: '${m['id']}');
      }
    });

    test('보기 4개, 정답 범위, 해설과 출처가 있다', () {
      for (final e in bank) {
        expect(e.choices, hasLength(4), reason: e.id);
        expect(e.choices.toSet(), hasLength(4), reason: e.id);
        expect(e.answer, inInclusiveRange(0, 3), reason: e.id);
        expect(e.explanation, isNotEmpty, reason: e.id);
        expect(e.difficulty, inInclusiveRange(1, 3), reason: e.id);
        expect(e.source, isNotEmpty, reason: e.id);
      }
    });

    test('시험마다 강공격용 난이도 3과 공격용 1~2가 15문제 이상이다', () {
      for (final exam in ExamType.values) {
        final mine = bank.where((e) => e.examType == exam);
        expect(
          mine.where((e) => e.difficulty == 3).length,
          greaterThanOrEqualTo(15),
          reason: exam.name,
        );
        expect(
          mine.where((e) => e.difficulty < 3).length,
          greaterThanOrEqualTo(15),
          reason: exam.name,
        );
      }
    });
  });
}
