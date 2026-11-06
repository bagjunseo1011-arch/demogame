import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/game_rules.dart';
import '../auth/auth_providers.dart';
import '../character/growth.dart';
import '../character/user_profile.dart';
import '../exam/exam.dart';

export '../character/growth.dart' show Subject;

/// A questions/{qid} document.
class Question {
  const Question({
    required this.id,
    required this.exam,
    required this.subject,
    required this.text,
    required this.choices,
    required this.answer,
    required this.explanation,
  });

  factory Question.fromMap(String id, Map<String, dynamic> m) => Question(
    id: id,
    exam: ExamType.values.byName(m['exam'] as String),
    subject: Subject.values.byName(m['subject'] as String),
    text: m['question'] as String,
    choices: (m['choices'] as List).cast<String>(),
    answer: m['answer'] as int,
    explanation: m['explanation'] as String,
  );

  final String id;
  final ExamType exam;
  final Subject subject;
  final String text;
  final List<String> choices;
  final int answer;
  final String explanation;
}

/// A users/{uid}/wrongAnswers/{qid} document.
class WrongAnswer {
  const WrongAnswer({
    required this.id,
    required this.wrongCount,
    required this.lastWrongAt,
    this.lastPicked,
  });

  factory WrongAnswer.fromMap(String id, Map<String, dynamic> m) => WrongAnswer(
    id: id,
    wrongCount: m['wrongCount'] as int,
    lastWrongAt: (m['lastWrongAt'] as Timestamp).toDate().toUtc(),
    lastPicked: m['lastPicked'] as int?,
  );

  final String id;
  final int wrongCount;
  final DateTime lastWrongAt;

  /// The choice made on the last miss, for the AI explanation.
  final int? lastPicked;
}

typedef QuestSet = ({List<String> questionIds, List<String> reviewIds});

/// Today's set: the most-missed reviews, then fresh questions, then repeats.
QuestSet buildQuestSet({
  required Iterable<Question> pool,
  required Iterable<WrongAnswer> wrong,
  required Set<String> seen,
  required Random random,
}) {
  final ids = pool.map((q) => q.id).toSet();
  final candidates = wrong.where((w) => ids.contains(w.id)).toList()
    ..sort((a, b) {
      final byCount = b.wrongCount.compareTo(a.wrongCount);
      return byCount != 0 ? byCount : a.lastWrongAt.compareTo(b.lastWrongAt);
    });
  final reviewIds = [
    for (final w in candidates.take(GameRules.reviewPerQuest)) w.id,
  ];

  final rest = ids.difference(reviewIds.toSet()).toList()..shuffle(random);
  final ordered = [
    ...rest.where((id) => !seen.contains(id)),
    ...rest.where(seen.contains),
  ];
  final questionIds = [
    ...reviewIds,
    ...ordered.take(GameRules.questSize - reviewIds.length),
  ]..shuffle(random);
  return (questionIds: questionIds, reviewIds: reviewIds);
}

typedef QuestResult = ({
  int score,
  bool cleared,
  List<String> correct,
  List<String> wrong,
});

QuestResult gradeQuest(List<Question> questions, List<int?> answers) {
  final correct = <String>[];
  final wrong = <String>[];
  for (final (i, q) in questions.indexed) {
    (answers[i] == q.answer ? correct : wrong).add(q.id);
  }
  return (
    score: correct.length,
    cleared: correct.length >= GameRules.questClearScore,
    correct: correct,
    wrong: wrong,
  );
}

/// A users/{uid}/quests/{date} document. Answers are saved as they are picked,
/// so `score` being set is what marks a quest as submitted.
class Quest {
  const Quest({
    required this.date,
    required this.exam,
    required this.questionIds,
    required this.reviewIds,
    required this.answers,
    required this.score,
    required this.cleared,
    required this.reward,
  });

  factory Quest.fromMap(String date, Map<String, dynamic> m) => Quest(
    date: date,
    exam: ExamType.values.byName(m['exam'] as String),
    questionIds: (m['questionIds'] as List).cast<String>(),
    reviewIds: (m['reviewIds'] as List).cast<String>(),
    answers: (m['answers'] as List).cast<int?>(),
    score: m['score'] as int?,
    cleared: m['cleared'] as bool? ?? false,
    // Null on quests submitted before rewards existed.
    reward: m['reward'] == null
        ? null
        : QuestReward.fromMap(Map<String, dynamic>.from(m['reward'] as Map)),
  );

  static Map<String, dynamic> start(QuestSet set, ExamType exam) => {
    'exam': exam.name,
    'questionIds': set.questionIds,
    'reviewIds': set.reviewIds,
    'answers': List<int?>.filled(set.questionIds.length, null),
    'score': null,
    'cleared': false,
  };

  final String date;
  final ExamType exam;
  final List<String> questionIds;
  final List<String> reviewIds;
  final List<int?> answers;
  final int? score;
  final bool cleared;
  final QuestReward? reward;

  bool get submitted => score != null;
  int get answeredCount => answers.nonNulls.length;

  /// The set's questions in order, or null if the bank no longer has one.
  List<Question>? questionsFrom(Map<String, Question> bank) {
    final found = [for (final id in questionIds) ?bank[id]];
    return found.length == questionIds.length ? found : null;
  }
}

/// Every question, read once a session: the bank is small and rarely changes.
final questionBankProvider = FutureProvider<Map<String, Question>>((ref) async {
  final docs = await FirebaseFirestore.instance.collection('questions').get();
  return {for (final d in docs.docs) d.id: Question.fromMap(d.id, d.data())};
});

CollectionReference<Map<String, dynamic>> _questsOf(String uid) =>
    userDoc(uid).collection('quests');

CollectionReference<Map<String, dynamic>> _wrongOf(String uid) =>
    userDoc(uid).collection('wrongAnswers');

String get _uid => FirebaseAuth.instance.currentUser!.uid;

/// The quest of one date, or null before it is started.
final questProvider = StreamProvider.family<Quest?, String>((ref, date) {
  final uid = ref.watch(authProvider).value?.uid;
  if (uid == null) return Stream.value(null);
  return _questsOf(uid)
      .doc(date)
      .snapshots()
      .map((s) => s.exists ? Quest.fromMap(date, s.data()!) : null);
});

final wrongAnswersProvider = StreamProvider<List<WrongAnswer>>((ref) {
  final uid = ref.watch(authProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return _wrongOf(uid)
      .orderBy('wrongCount', descending: true)
      .snapshots()
      .map(
        (s) => [for (final d in s.docs) WrongAnswer.fromMap(d.id, d.data())],
      );
});

/// Deals the set of [date] unless another device got there first.
Future<void> startQuest({
  required String date,
  required ExamType exam,
  required Map<String, Question> bank,
}) async {
  final quests = await _questsOf(_uid).get();
  final wrong = await _wrongOf(_uid).get();
  final set = buildQuestSet(
    pool: bank.values.where((q) => q.exam == exam),
    wrong: [for (final d in wrong.docs) WrongAnswer.fromMap(d.id, d.data())],
    seen: {
      for (final d in quests.docs)
        ...(d.data()['questionIds'] as List).cast<String>(),
    },
    random: Random(),
  );
  final doc = _questsOf(_uid).doc(date);
  await FirebaseFirestore.instance.runTransaction((tx) async {
    if ((await tx.get(doc)).exists) return;
    tx.set(doc, Quest.start(set, exam));
  });
}

/// Best effort: a lost draft only costs re-picking on the next visit.
void saveDraft(String date, List<int?> answers) =>
    _questsOf(_uid).doc(date).update({'answers': answers}).ignore();

/// Grades and pays once; the transaction keeps a second submit from counting
/// misses or rewards twice.
Future<void> submitQuest(
  Quest quest,
  List<Question> questions,
  List<int?> answers,
) {
  final result = gradeQuest(questions, answers);
  final picked = {for (final (i, q) in questions.indexed) q.id: answers[i]};
  final correct = result.correct.toSet();
  final bySubject = <Subject, int>{};
  for (final q in questions.where((q) => correct.contains(q.id))) {
    bySubject.update(q.subject, (n) => n + 1, ifAbsent: () => 1);
  }
  final doc = _questsOf(_uid).doc(quest.date);
  final user = userDoc(_uid);
  final wrong = _wrongOf(_uid);
  return FirebaseFirestore.instance.runTransaction((tx) async {
    if ((await tx.get(doc)).data()?['score'] != null) return;
    final granted = grantQuestReward(
      UserProfile.fromMap((await tx.get(user)).data()!),
      score: result.score,
      cleared: result.cleared,
      correctBySubject: bySubject,
      date: quest.date,
    );
    tx.update(user, granted.profile.toMap());
    tx.update(doc, {
      'answers': answers,
      'score': result.score,
      'cleared': result.cleared,
      'reward': granted.reward.toMap(),
    });
    for (final id in result.wrong) {
      tx.set(wrong.doc(id), {
        'wrongCount': FieldValue.increment(1),
        'lastWrongAt': FieldValue.serverTimestamp(),
        'lastPicked': picked[id],
      }, SetOptions(merge: true));
    }
    for (final id in result.correct) {
      tx.delete(wrong.doc(id));
    }
  });
}
