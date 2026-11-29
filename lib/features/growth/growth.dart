import 'dart:math';

import '../../core/dates.dart';
import '../../core/game_rules.dart';
import '../../core/quiz_result.dart';
import '../character/user_profile.dart';

/// One quiz answered in battle; [skillId] names the skill it was asked for,
/// null for a plain attack.
typedef BattleAnswer = ({QuizResult quiz, String? skillId});

/// What one battle paid out, kept on users/{uid}/battles/{battleId}.
class BattleReward {
  const BattleReward({
    required this.exp,
    required this.quizExp,
    required this.gold,
    required this.fromLevel,
    required this.toLevel,
    required this.statPoints,
    required this.skillPoints,
    required this.bonus,
    required this.streak,
    required this.correct,
    required this.asked,
  });

  factory BattleReward.fromMap(Map<String, dynamic> m) => BattleReward(
    exp: m['exp'] as int,
    quizExp: m['quizExp'] as int,
    gold: m['gold'] as int,
    fromLevel: m['fromLevel'] as int,
    toLevel: m['toLevel'] as int,
    statPoints: m['statPoints'] as int,
    // Battles saved before v4 paid no skill points.
    skillPoints: m['skillPoints'] as int? ?? 0,
    bonus: Stats.fromMap(Map<String, dynamic>.from(m['bonus'] as Map)),
    streak: m['streak'] as int,
    correct: m['correct'] as int,
    asked: m['asked'] as int,
  );

  /// All EXP paid, [quizExp] of it for right answers and explanations read.
  final int exp, quizExp, gold, fromLevel, toLevel, statPoints, streak;
  final int skillPoints;
  final int correct, asked;
  final Stats bonus;

  bool get leveledUp => toLevel > fromLevel;

  Map<String, dynamic> toMap() => {
    'exp': exp,
    'quizExp': quizExp,
    'gold': gold,
    'fromLevel': fromLevel,
    'toLevel': toLevel,
    'statPoints': statPoints,
    'skillPoints': skillPoints,
    'bonus': bonus.toMap(),
    'streak': streak,
    'correct': correct,
    'asked': asked,
  };
}

/// Pays one finished battle. Right answers pay even in a loss; the stage's
/// EXP and gold, and the day's attendance, only come with a win. Pure: the
/// caller makes sure it runs once per battle.
({UserProfile profile, BattleReward reward}) grantBattleReward(
  UserProfile p, {
  required List<BattleAnswer> answers,
  required bool won,
  required int stageExp,
  required int stageGold,
  required String date,
}) {
  final right = answers.where((a) => a.quiz.correct).toList();
  final quizExp = right.fold(
    0,
    (sum, a) =>
        sum +
        (a.skillId == null ? GameRules.expPerCorrect : GameRules.expPerSkill) +
        (a.quiz.explained ? GameRules.expPerExplanation : 0),
  );
  final gained = quizExp + (won ? stageExp : 0);
  var level = p.level;
  var exp = p.exp + gained;
  while (exp >= GameRules.expToLevelUp(level)) {
    exp -= GameRules.expToLevelUp(level);
    level++;
  }
  final points = (level - p.level) * GameRules.statPointsPerLevel;
  // No more points than there are skills left to learn.
  final skillPoints = min(
    (level - p.level) * GameRules.skillPointsPerLevel,
    max(0, GameRules.skillsPerJob - p.skills.length - p.skillPoints),
  );

  final last = p.lastClearDate;
  final gap = last == null
      ? null
      : daysUntil(parseDateKey(date), parseDateKey(last));
  // Only a win on a later day counts as attendance.
  final newDay = won && (gap == null || gap > 0);
  final streak = !newDay
      ? p.streak
      : gap == 1
      ? p.streak + 1
      : 1;
  // Stats grow only from level-up points and attendance, whatever the subject.
  final bonus = Stats(
    hp: 0,
    atk: 0,
    def: 0,
    spd: newDay && streak % GameRules.streakPerSpd == 0 ? 1 : 0,
  );
  final gold = won ? stageGold : 0;

  return (
    profile: p.copyWith(
      level: level,
      exp: exp,
      gold: p.gold + gold,
      statPoints: p.statPoints + points,
      skillPoints: p.skillPoints + skillPoints,
      stats: p.stats + bonus,
      streak: streak,
      lastClearDate: newDay ? date : null,
    ),
    reward: BattleReward(
      exp: gained,
      quizExp: quizExp,
      gold: gold,
      fromLevel: p.level,
      toLevel: level,
      statPoints: points,
      skillPoints: skillPoints,
      bonus: bonus,
      streak: streak,
      correct: right.length,
      asked: answers.length,
    ),
  );
}

/// What [points] spent on each stat add to it.
Stats statGain(Stats points) {
  final w = GameRules.statPointGain;
  return Stats(
    hp: points.hp * w[0],
    atk: points.atk * w[1],
    def: points.def * w[2],
    spd: points.spd * w[3],
  );
}

/// Spends stat points; [points] holds how many go to each stat.
UserProfile allocateStats(UserProfile p, Stats points) {
  final total = points.values.fold(0, (a, b) => a + b);
  if (points.values.any((n) => n < 0) || total > p.statPoints) {
    throw ArgumentError('스탯 포인트가 부족합니다.');
  }
  return p.copyWith(
    stats: p.stats + statGain(points),
    statPoints: p.statPoints - total,
  );
}
