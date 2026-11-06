import '../../core/game_rules.dart';

/// Hero looks; each id names the `hero_{id}_*` sheets in assets/fx.
const heroLooks = [
  (id: 'azure', label: '푸른 기사'),
  (id: 'ember', label: '붉은 기사'),
  (id: 'verdant', label: '초록 기사'),
];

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
  );

  final String look;
  final int level, exp, gold, energy, statPoints;
  final Stats stats;
  final Map<String, dynamic> equipment;

  Map<String, dynamic> toMap() => {
    'look': look,
    'level': level,
    'exp': exp,
    'gold': gold,
    'energy': energy,
    'stats': stats.toMap(),
    'statPoints': statPoints,
    'equipment': equipment,
  };
}
