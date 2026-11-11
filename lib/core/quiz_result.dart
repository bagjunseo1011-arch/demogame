/// A question's category, and the stat its correct answers feed.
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
  });

  final String qid;
  final bool correct;
  final QuizCategory category;

  /// 1 to 3; 3 is what a heavy attack asks.
  final int difficulty;

  Map<String, dynamic> toMap() => {
    'qid': qid,
    'correct': correct,
    'category': category.name,
    'difficulty': difficulty,
  };
}
