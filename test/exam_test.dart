import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/dates.dart';
import 'package:study_quest/features/exam/exam.dart';
import 'package:study_quest/features/exam/qnet_api.dart';

String response(List<Map<String, Object?>> items, {String code = '00'}) =>
    jsonEncode({
      'header': {'resultCode': code},
      'body': {'items': items},
    });

Map<String, Object?> round(int seq, String regStart) => {
  'implYy': '2026',
  'implSeq': seq,
  'docRegStartDt': regStart,
  'docExamStartDt': '20260807',
  'docExamEndDt': '20260901',
  'pracExamStartDt': '20261024',
  'pracExamEndDt': '20261113',
};

void main() {
  final today = dateOnly(2026, 11, 6);

  group('dates', () {
    test('koreanDateTime shows Seoul wall-clock time', () {
      expect(koreanDateTime(DateTime.utc(2026, 11, 6, 15, 5)), '11월 7일 00:05');
    });

    test('Seoul rolls over nine hours before UTC', () {
      expect(seoulToday(DateTime.utc(2026, 11, 6, 14, 59)), today);
      expect(seoulToday(DateTime.utc(2026, 11, 6, 15)), dateOnly(2026, 11, 7));
    });

    test('labels count down through the day and past it', () {
      expect(ddayLabel(daysUntil(dateOnly(2026, 11, 9), today)), 'D-3');
      expect(ddayLabel(daysUntil(today, today)), 'D-DAY');
      expect(ddayLabel(daysUntil(dateOnly(2026, 11, 4), today)), 'D+2');
    });

    test('a year boundary counts whole days', () {
      expect(daysUntil(dateOnly(2027, 1, 1), dateOnly(2026, 12, 31)), 1);
    });

    test('date keys round trip', () {
      expect(dateKey(dateOnly(2026, 3, 9)), '2026-03-09');
      expect(parseDateKey('2026-03-09'), dateOnly(2026, 3, 9));
    });
  });

  group('nextExam', () {
    Exam exam(String id, DateTime date) =>
        Exam(id: id, type: ExamType.toeic, date: date, targetLevel: 5);

    test('picks the soonest upcoming exam, including today', () {
      final picked = nextExam([
        exam('past', dateOnly(2026, 11, 5)),
        exam('later', dateOnly(2026, 12, 1)),
        exam('today', today),
      ], today);
      expect(picked?.id, 'today');
    });

    test('is null once every exam has passed', () {
      expect(nextExam([exam('past', dateOnly(2026, 1, 1))], today), isNull);
      expect(nextExam([], today), isNull);
    });
  });

  test('an exam survives a round trip through its document', () {
    final e = Exam(
      id: 'x',
      type: ExamType.engineer,
      date: dateOnly(2026, 12, 1),
      targetLevel: 7,
    );
    final back = Exam.fromMap('x', e.toMap());
    expect(back.type, ExamType.engineer);
    expect(back.date, e.date);
    expect(back.targetLevel, 7);
  });

  group('parseSchedules', () {
    test('merges a round repeated per registration window', () {
      final list = parseSchedules(
        response([round(3, '20260801'), round(3, '20260720')]),
        dateOnly(2026, 8, 1),
      );
      expect(list.map((s) => s.label), ['2026년 제3회 필기', '2026년 제3회 실기']);
    });

    test('keeps a sitting still running and drops finished ones', () {
      final list = parseSchedules(response([round(3, '20260801')]), today);
      expect(list.single.label, '2026년 제3회 실기');
      expect(list.single.start, dateOnly(2026, 10, 24));
      expect(list.single.end, dateOnly(2026, 11, 13));
    });

    test('sorts soonest first and skips blank dates', () {
      final list = parseSchedules(
        response([
          {
            'implYy': '2027',
            'implSeq': 2,
            'docExamStartDt': '20270601',
            'docExamEndDt': '20270610',
            'pracExamStartDt': '',
          },
          {
            'implYy': '2027',
            'implSeq': 1,
            'docExamStartDt': '20270201',
            'docExamEndDt': '20270210',
          },
        ]),
        today,
      );
      expect(list.map((s) => s.label), ['2027년 제1회 필기', '2027년 제2회 필기']);
    });

    test('an empty year is an empty list, a bad code is an error', () {
      expect(parseSchedules(response([]), today), isEmpty);
      expect(
        () => parseSchedules(response([], code: '30'), today),
        throwsA(isA<QnetException>()),
      );
    });
  });
}
