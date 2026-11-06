import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/dates.dart';
import '../auth/auth_providers.dart';

enum ExamType {
  toeic('토익'),
  engineer('정보처리기사');

  const ExamType(this.label);
  final String label;
}

/// The users/{uid}/exams/{examId} document.
class Exam {
  const Exam({
    required this.id,
    required this.type,
    required this.date,
    required this.targetLevel,
  });

  factory Exam.fromMap(String id, Map<String, dynamic> m) => Exam(
    id: id,
    type: ExamType.values.byName(m['examType'] as String),
    date: parseDateKey(m['examDate'] as String),
    targetLevel: m['targetLevel'] as int,
  );

  final String id;
  final ExamType type;
  final DateTime date;
  final int targetLevel;

  Map<String, dynamic> toMap() => {
    'examType': type.name,
    'examDate': dateKey(date),
    'targetLevel': targetLevel,
  };
}

/// The soonest exam still ahead, or null when none is.
Exam? nextExam(Iterable<Exam> exams, DateTime today) {
  Exam? best;
  for (final e in exams) {
    if (daysUntil(e.date, today) < 0) continue;
    if (best == null || e.date.isBefore(best.date)) best = e;
  }
  return best;
}

/// The exam whose D-day boss is out today: the one that falls tomorrow.
Exam? ddayExam(Iterable<Exam> exams, DateTime today) {
  for (final e in exams) {
    if (daysUntil(e.date, today) == 1) return e;
  }
  return null;
}

CollectionReference<Map<String, dynamic>> _examsOf(String uid) =>
    userDoc(uid).collection('exams');

final examsProvider = StreamProvider<List<Exam>>((ref) {
  final uid = ref.watch(authProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return _examsOf(uid)
      .snapshots()
      .map((s) => [for (final d in s.docs) Exam.fromMap(d.id, d.data())]);
});

Future<void> addExam(Exam exam) =>
    _examsOf(FirebaseAuth.instance.currentUser!.uid).add(exam.toMap());

Future<void> deleteExam(String id) =>
    _examsOf(FirebaseAuth.instance.currentUser!.uid).doc(id).delete();
