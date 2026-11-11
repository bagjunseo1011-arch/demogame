import '../../core/dates.dart';
import '../../core/game_rules.dart';
import '../../core/quiz_result.dart';
import 'user_profile.dart';

/// What one quest paid out, kept on the quest so the result can be reopened.
class QuestReward {
  const QuestReward({
    required this.exp,
    required this.energy,
    required this.fromLevel,
    required this.toLevel,
    required this.statPoints,
    required this.bonus,
    required this.streak,
  });

  factory QuestReward.fromMap(Map<String, dynamic> m) => QuestReward(
    exp: m['exp'] as int,
    energy: m['energy'] as int,
    fromLevel: m['fromLevel'] as int,
    toLevel: m['toLevel'] as int,
    statPoints: m['statPoints'] as int,
    bonus: Stats.fromMap(Map<String, dynamic>.from(m['bonus'] as Map)),
    streak: m['streak'] as int,
  );

  final int exp, energy, fromLevel, toLevel, statPoints, streak;
  final Stats bonus;

  bool get leveledUp => toLevel > fromLevel;

  Map<String, dynamic> toMap() => {
    'exp': exp,
    'energy': energy,
    'fromLevel': fromLevel,
    'toLevel': toLevel,
    'statPoints': statPoints,
    'bonus': bonus.toMap(),
    'streak': streak,
  };
}

/// Pays one graded quest. Pure: the caller decides it runs only once.
({UserProfile profile, QuestReward reward}) grantQuestReward(
  UserProfile p, {
  required int score,
  required bool cleared,
  required Map<QuizCategory, int> correctBySubject,
  required String date,
}) {
  final gained = score * GameRules.expPerCorrect;
  var level = p.level;
  var exp = p.exp + gained;
  while (exp >= GameRules.expToLevelUp(level)) {
    exp -= GameRules.expToLevelUp(level);
    level++;
  }
  final points = (level - p.level) * GameRules.statPointsPerLevel;

  final energy = cleared
      ? (p.energy + GameRules.energyPerClear).clamp(0, GameRules.maxEnergy)
      : p.energy;

  final counts = Map.of(p.subjectCorrect);
  int subjectBonus(QuizCategory s) {
    final before = counts[s.name] ?? 0;
    final after = before + (correctBySubject[s] ?? 0);
    counts[s.name] = after;
    return after ~/ GameRules.correctPerBonus -
        before ~/ GameRules.correctPerBonus;
  }

  final last = p.lastClearDate;
  final gap = last == null
      ? null
      : daysUntil(parseDateKey(date), parseDateKey(last));
  // Only a clear on a later day moves the streak.
  final newDay = cleared && (gap == null || gap > 0);
  final streak = !newDay
      ? p.streak
      : gap == 1
      ? p.streak + 1
      : 1;
  final bonus = Stats(
    hp: subjectBonus(QuizCategory.vocab),
    atk: subjectBonus(QuizCategory.grammar),
    def: subjectBonus(QuizCategory.engineer),
    spd: newDay && streak % GameRules.streakPerSpd == 0 ? 1 : 0,
  );

  return (
    profile: p.copyWith(
      level: level,
      exp: exp,
      energy: energy,
      statPoints: p.statPoints + points,
      stats: p.stats + bonus,
      subjectCorrect: counts,
      streak: streak,
      lastClearDate: newDay ? date : null,
    ),
    reward: QuestReward(
      exp: gained,
      energy: energy - p.energy,
      fromLevel: p.level,
      toLevel: level,
      statPoints: points,
      bonus: bonus,
      streak: streak,
    ),
  );
}
