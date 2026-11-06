import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/game_rules.dart';
import 'package:study_quest/features/exam/exam.dart';
import 'package:study_quest/features/quest/quest.dart';

Question q(String id, {ExamType exam = ExamType.toeic, int answer = 0}) =>
    Question(
      id: id,
      exam: exam,
      subject: exam == ExamType.toeic ? Subject.grammar : Subject.engineer,
      text: id,
      choices: const ['a', 'b', 'c', 'd'],
      answer: answer,
      explanation: '',
    );

WrongAnswer wrong(String id, int count, [int day = 1]) => WrongAnswer(
  id: id,
  wrongCount: count,
  lastWrongAt: DateTime.utc(2026, 11, day),
);

List<Question> pool(int n) => [for (var i = 0; i < n; i++) q('q$i')];

void main() {
  group('buildQuestSet', () {
    QuestSet build(
      List<Question> pool, {
      List<WrongAnswer> wrong = const [],
      Set<String> seen = const {},
      int seed = 1,
    }) => buildQuestSet(
      pool: pool,
      wrong: wrong,
      seen: seen,
      random: Random(seed),
    );

    test('deals ten different questions from the pool', () {
      final ids = build(pool(50)).questionIds;
      expect(ids, hasLength(GameRules.questSize));
      expect(ids.toSet(), hasLength(GameRules.questSize));
      expect(pool(50).map((e) => e.id), containsAll(ids));
    });

    test('takes at most three reviews, most-missed first', () {
      final set = build(
        pool(50),
        wrong: [wrong('q1', 1), wrong('q2', 4), wrong('q3', 2), wrong('q4', 3)],
      );
      expect(set.reviewIds, ['q2', 'q4', 'q3']);
      expect(set.questionIds, containsAll(set.reviewIds));
      expect(set.questionIds, hasLength(GameRules.questSize));
    });

    test('breaks a wrongCount tie by the oldest miss', () {
      final set = build(
        pool(50),
        wrong: [
          wrong('q1', 2, 5),
          wrong('q2', 2, 3),
          wrong('q3', 2, 9),
          wrong('q4', 2, 1),
        ],
      );
      expect(set.reviewIds, ['q4', 'q2', 'q1']);
    });

    test('never reviews a question from another exam', () {
      final set = build(pool(50), wrong: [wrong('eng-1', 9)]);
      expect(set.reviewIds, isEmpty);
      expect(set.questionIds, isNot(contains('eng-1')));
    });

    test('prefers questions not seen yet', () {
      final seen = {for (var i = 0; i < 40; i++) 'q$i'};
      final ids = build(pool(50), seen: seen).questionIds;
      expect(ids.where(seen.contains), isEmpty);
    });

    test('repeats seen questions once the fresh ones run out', () {
      final seen = {for (var i = 0; i < 45; i++) 'q$i'};
      final ids = build(pool(50), seen: seen).questionIds;
      expect(ids, hasLength(GameRules.questSize));
      expect(ids.where((id) => !seen.contains(id)), hasLength(5));
    });

    test('a pool under ten deals all of it', () {
      expect(build(pool(4)).questionIds, hasLength(4));
    });

    test('the order changes between seeds', () {
      expect(
        build(pool(50), seed: 1).questionIds,
        isNot(build(pool(50), seed: 2).questionIds),
      );
    });
  });

  group('gradeQuest', () {
    final questions = [for (var i = 0; i < 10; i++) q('q$i', answer: 1)];

    test('counts right answers and sorts ids', () {
      final answers = <int?>[1, 1, 1, 1, 1, 1, 0, 2, 3, 0];
      final r = gradeQuest(questions, answers);
      expect(r.score, 6);
      expect(r.correct, ['q0', 'q1', 'q2', 'q3', 'q4', 'q5']);
      expect(r.wrong, ['q6', 'q7', 'q8', 'q9']);
    });

    test('clears at six, not at five', () {
      final six = <int?>[1, 1, 1, 1, 1, 1, 0, 0, 0, 0];
      final five = <int?>[1, 1, 1, 1, 1, 0, 0, 0, 0, 0];
      expect(gradeQuest(questions, six).cleared, isTrue);
      expect(gradeQuest(questions, five).cleared, isFalse);
    });

    test('an unanswered question is wrong', () {
      final r = gradeQuest(questions.take(2).toList(), [1, null]);
      expect(r.score, 1);
      expect(r.wrong, ['q1']);
    });
  });

  group('Quest', () {
    test('a draft has no score and keeps its blanks', () {
      final quest = Quest.fromMap('2026-11-06', {
        'exam': 'toeic',
        'questionIds': ['a', 'b'],
        'reviewIds': ['b'],
        'answers': [2, null],
      });
      expect(quest.submitted, isFalse);
      expect(quest.answers, [2, null]);
      expect(quest.answeredCount, 1);
    });

    test('a new quest starts blank and round-trips', () {
      final map = Quest.start(const (
        questionIds: ['a', 'b'],
        reviewIds: ['b'],
      ), ExamType.engineer);
      expect(map['score'], isNull);
      expect(map['cleared'], isFalse);
      final quest = Quest.fromMap('d', map);
      expect(quest.exam, ExamType.engineer);
      expect(quest.answers, [null, null]);
    });

    test('questionsFrom keeps set order and spots a missing question', () {
      final quest = Quest.fromMap('d', {
        'exam': 'toeic',
        'questionIds': ['b', 'a'],
        'reviewIds': <String>[],
        'answers': [null, null],
      });
      final bank = {'a': q('a'), 'b': q('b')};
      expect(quest.questionsFrom(bank)!.map((e) => e.id), ['b', 'a']);
      expect(quest.questionsFrom({'a': q('a')}), isNull);
    });
  });

  test('WrongAnswer reads the Firestore timestamp', () {
    final w = WrongAnswer.fromMap('q', {
      'wrongCount': 2,
      'lastWrongAt': Timestamp.fromDate(DateTime.utc(2026, 11, 6)),
    });
    expect(w.wrongCount, 2);
    expect(w.lastWrongAt, DateTime.utc(2026, 11, 6));
  });

  test('the seed file is a valid 50 + 50 bank', () {
    final raw = jsonDecode(File('seed/questions.json').readAsStringSync());
    final list = (raw as List).cast<Map<String, dynamic>>();
    final bank = [for (final m in list) Question.fromMap(m['id'] as String, m)];

    expect(bank.map((e) => e.id).toSet(), hasLength(100));
    expect(bank.map((e) => e.text).toSet(), hasLength(100));
    expect(bank.where((e) => e.exam == ExamType.toeic), hasLength(50));
    expect(bank.where((e) => e.exam == ExamType.engineer), hasLength(50));
    expect(bank.where((e) => e.subject == Subject.grammar), hasLength(25));
    expect(bank.where((e) => e.subject == Subject.vocab), hasLength(25));
    for (final e in bank) {
      expect(e.choices, hasLength(4), reason: e.id);
      expect(e.choices.toSet(), hasLength(4), reason: e.id);
      expect(e.answer, inInclusiveRange(0, 3), reason: e.id);
      expect(e.explanation, isNotEmpty, reason: e.id);
    }
  });
}
