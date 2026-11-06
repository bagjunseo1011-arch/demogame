import '../../core/dates.dart';
import '../../core/game_rules.dart';

/// Hero looks; each id names the `hero_{id}_*` sheets in assets/fx.
const heroLooks = [
  (id: 'azure', label: '푸른 기사'),
  (id: 'ember', label: '붉은 기사'),
  (id: 'verdant', label: '초록 기사'),
];

/// In the order of [Stats.values].
const statLabels = ['체력', '공격력', '방어력', '민첩'];

class Stats {
  const Stats({
    required this.hp,
    required this.atk,
    required this.def,
    required this.spd,
  });

  factory Stats.fromMap(Map<String, dynamic> m) => Stats(
    hp: m['hp'] as int,
    atk: m['atk'] as int,
    def: m['def'] as int,
    spd: m['spd'] as int,
  );

  final int hp, atk, def, spd;

  List<int> get values => [hp, atk, def, spd];

  Stats operator +(Stats o) => Stats(
    hp: hp + o.hp,
    atk: atk + o.atk,
    def: def + o.def,
    spd: spd + o.spd,
  );

  Map<String, dynamic> toMap() => {
    'hp': hp,
    'atk': atk,
    'def': def,
    'spd': spd,
  };
}

/// The users/{uid} document.
class UserProfile {
  const UserProfile({
    required this.look,
    required this.level,
    required this.exp,
    required this.gold,
    required this.energy,
    required this.stats,
    required this.statPoints,
    required this.equipment,
    this.subjectCorrect = const {},
    this.streak = 0,
    this.lastClearDate,
  });

  factory UserProfile.newHero(String look) => UserProfile(
    look: look,
    level: GameRules.startLevel,
    exp: GameRules.startExp,
    gold: GameRules.startGold,
    energy: GameRules.startEnergy,
    stats: const Stats(
      hp: GameRules.startHp,
      atk: GameRules.startAtk,
      def: GameRules.startDef,
      spd: GameRules.startSpd,
    ),
    statPoints: GameRules.startStatPoints,
    equipment: const {},
  );

  factory UserProfile.fromMap(Map<String, dynamic> m) => UserProfile(
    look: m['look'] as String,
    level: m['level'] as int,
    exp: m['exp'] as int,
    gold: m['gold'] as int,
    energy: m['energy'] as int,
    stats: Stats.fromMap(Map<String, dynamic>.from(m['stats'] as Map)),
    statPoints: m['statPoints'] as int,
    equipment: Map<String, dynamic>.from(m['equipment'] as Map),
    // Heroes made before Phase 4 lack these three.
    subjectCorrect: Map<String, int>.from(
      m['subjectCorrect'] as Map? ?? const {},
    ),
    streak: m['streak'] as int? ?? 0,
    lastClearDate: m['lastClearDate'] as String?,
  );

  final String look;
  final int level, exp, gold, energy, statPoints;
  final Stats stats;
  final Map<String, dynamic> equipment;

  /// Correct answers so far, by `Subject.name`.
  final Map<String, int> subjectCorrect;
  final int streak;
  final String? lastClearDate;

  /// The streak as of [today]: a missed day has already broken it.
  int streakOn(DateTime today) {
    final last = lastClearDate;
    if (last == null) return 0;
    return daysUntil(today, parseDateKey(last)) > 1 ? 0 : streak;
  }

  UserProfile copyWith({
    int? level,
    int? exp,
    int? energy,
    int? statPoints,
    Stats? stats,
    Map<String, int>? subjectCorrect,
    int? streak,
    String? lastClearDate,
  }) => UserProfile(
    look: look,
    level: level ?? this.level,
    exp: exp ?? this.exp,
    gold: gold,
    energy: energy ?? this.energy,
    stats: stats ?? this.stats,
    statPoints: statPoints ?? this.statPoints,
    equipment: equipment,
    subjectCorrect: subjectCorrect ?? this.subjectCorrect,
    streak: streak ?? this.streak,
    lastClearDate: lastClearDate ?? this.lastClearDate,
  );

  Map<String, dynamic> toMap() => {
    'look': look,
    'level': level,
    'exp': exp,
    'gold': gold,
    'energy': energy,
    'stats': stats.toMap(),
    'statPoints': statPoints,
    'equipment': equipment,
    'subjectCorrect': subjectCorrect,
    'streak': streak,
    'lastClearDate': lastClearDate,
  };
}
