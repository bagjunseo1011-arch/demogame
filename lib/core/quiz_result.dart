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
  });

  final String qid;
  final bool correct;
  final QuizCategory category;

  /// 1 to 3; hard skills ask 3.
  final int difficulty;

  Map<String, dynamic> toMap() => {
    'qid': qid,
    'correct': correct,
    'category': category.name,
    'difficulty': difficulty,
  };
}
