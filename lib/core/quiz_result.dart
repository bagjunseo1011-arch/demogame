/// A question's category: which exam and part of it a question tests.
enum QuizCategory {
  grammar('토익 문법'),
  vocab('토익 어휘'),
  engineer('정보처리기사');

  const QuizCategory(this.label);
  final String label;
}

/// What the quiz hands the battle: the one link between study and game.
class QuizResult {
  const QuizResult({
    required this.qid,
    required this.correct,
    required this.category,
    required this.difficulty,
    this.explained = false,
  });

  final String qid;
  final bool correct;
  final QuizCategory category;

  /// 1 to 3; hard skills ask 3.
  final int difficulty;

  /// The explanation was opened after a right answer, which pays a bonus.
  final bool explained;

  Map<String, dynamic> toMap() => {
    'qid': qid,
    'correct': correct,
    'category': category.name,
    'difficulty': difficulty,
    if (explained) 'explained': true,
  };
}

/// Right answers out of those asked, per category, from the `answers` kept
/// on battle documents. Entries without a known category are skipped.
Map<QuizCategory, ({int right, int asked})> tallyAnswers(
  Iterable<Map<String, dynamic>> answers,
) {
  final byName = QuizCategory.values.asNameMap();
  final out = <QuizCategory, ({int right, int asked})>{};
  for (final a in answers) {
    final c = byName[a['category']];
    if (c == null) continue;
    final t = out[c] ?? (right: 0, asked: 0);
    out[c] = (
      right: t.right + (a['correct'] == true ? 1 : 0),
      asked: t.asked + 1,
    );
  }
  return out;
}
