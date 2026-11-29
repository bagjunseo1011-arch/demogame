import 'dart:math';

import '../../core/quiz_result.dart';
import '../exam/exam.dart';

/// A questions/{qid} document.
class Question {
  const Question({
    required this.id,
    required this.examType,
    required this.category,
    required this.difficulty,
    required this.text,
    required this.choices,
    required this.answer,
    required this.explanation,
    required this.source,
  });

  /// Reads v2 documents, and the v1 ones (`exam`, `subject`, no difficulty)
  /// still in a project that has not been reseeded.
  factory Question.fromMap(String id, Map<String, dynamic> m) => Question(
    id: id,
    examType: ExamType.values.byName((m['examType'] ?? m['exam']) as String),
    category: QuizCategory.values.byName(
      (m['category'] ?? m['subject']) as String,
    ),
    difficulty: m['difficulty'] as int? ?? 2,
    text: m['question'] as String,
    choices: (m['choices'] as List).cast<String>(),
    answer: m['answer'] as int,
    explanation: m['explanation'] as String,
    source: m['source'] as String? ?? '자체 제작',
  );

  final String id;
  final ExamType examType;
  final QuizCategory category;
  final int difficulty;
  final String text;
  final List<String> choices;
  final int answer;
  final String explanation;
  final String source;

  QuizResult grade(int picked, {bool explained = false}) => QuizResult(
    qid: id,
    correct: picked == answer,
    category: category,
    difficulty: difficulty,
    explained: explained,
  );
}

/// The order a missed question's choices are shown in when it is asked
/// again: choice i on screen is `choices[order[i]]`. The right answer never
/// stays where it was, so a remembered position does not help.
List<int> reviewOrder(Question q, Random random) {
  final order = [for (var i = 0; i < q.choices.length; i++) i];
  if (order.length < 2) return order;
  do {
    order.shuffle(random);
  } while (order.indexOf(q.answer) == q.answer);
  return order;
}

/// A users/{uid}/wrongAnswers/{qid} document.
class WrongAnswer {
  const WrongAnswer({
    required this.id,
    required this.wrongCount,
    required this.lastWrongAt,
    this.lastPicked,
    this.resolved = false,
  });

  /// [lastWrongAt] is a Firestore Timestamp in the app, a DateTime in tests.
  factory WrongAnswer.fromMap(String id, Map<String, dynamic> m) {
    final at = m['lastWrongAt'];
    return WrongAnswer(
      id: id,
      wrongCount: m['wrongCount'] as int,
      lastWrongAt: (at is DateTime ? at : (at as dynamic).toDate() as DateTime)
          .toUtc(),
      lastPicked: m['lastPicked'] as int?,
      // Notes from before v2 had no flag: they are still to be reviewed.
      resolved: m['resolved'] as bool? ?? false,
    );
  }

  final String id;
  final int wrongCount;
  final DateTime lastWrongAt;

  /// The choice made on the last miss, for the AI explanation.
  final int? lastPicked;

  /// Answered right since; kept in the note but no longer asked first.
  final bool resolved;
}

/// The next question for an attack. Unresolved misses at the wanted
/// [difficulties] come first, most missed and then oldest; then a fresh one
/// at those difficulties; then anything not yet [used] in this battle; and
/// once everything is used, anything at all. Null only for an empty [pool].
Question? pickQuestion({
  required Iterable<Question> pool,
  required Iterable<WrongAnswer> wrong,
  required Set<String> used,
  required Set<int> difficulties,
  required Random random,
}) {
  final all = pool.toList();
  if (all.isEmpty) return null;
  final byId = {for (final q in all) q.id: q};
  bool fits(Question q) => difficulties.contains(q.difficulty);

  final reviews =
      wrong
          .where((w) => !w.resolved && !used.contains(w.id))
          .where((w) => byId[w.id] != null && fits(byId[w.id]!))
          .toList()
        ..sort((a, b) {
          final byCount = b.wrongCount.compareTo(a.wrongCount);
          return byCount != 0
              ? byCount
              : a.lastWrongAt.compareTo(b.lastWrongAt);
        });
  if (reviews.isNotEmpty) return byId[reviews.first.id];

  Question? any(Iterable<Question> from) {
    final list = from.toList();
    return list.isEmpty ? null : list[random.nextInt(list.length)];
  }

  final unused = all.where((q) => !used.contains(q.id));
  return any(unused.where(fits)) ?? any(unused) ?? any(all);
}
