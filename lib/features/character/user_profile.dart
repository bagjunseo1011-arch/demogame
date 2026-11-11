import '../../core/dates.dart';
import '../../core/game_rules.dart';

/// A playable class. Its effects are `fx_{sheet}` in assets/fx.
class HeroJob {
  const HeroJob({
    required this.id,
    required this.label,
    required this.stats,
    required this.attackSheet,
    required this.heavySheet,
    required this.attackSound,
    required this.melee,
  });

  final String id, label, attackSheet, heavySheet, attackSound;
  final Stats stats;

  /// Melee heroes step into the blow; the others stand and shoot.
  final bool melee;
}

const heroJobs = [
  HeroJob(
    id: 'knight',
    label: '기사',
    stats: Stats(
      hp: GameRules.startHp,
      atk: GameRules.startAtk,
      def: GameRules.startDef,
      spd: GameRules.startSpd,
    ),
    attackSheet: 'sword-slash',
    heavySheet: 'heavy-cleave',
    attackSound: 'slash',
    melee: true,
  ),
  HeroJob(
    id: 'mage',
    label: '마법사',
    stats: Stats(hp: 98, atk: 12, def: 4, spd: 5),
    attackSheet: 'fire-bolt',
    heavySheet: 'thunder-bolt',
    attackSound: 'magic',
    melee: false,
  ),
  HeroJob(
    id: 'archer',
    label: '궁수',
    stats: Stats(hp: 95, atk: 10, def: 4, spd: 6),
    attackSheet: 'bow-shot',
    heavySheet: 'bow-power',
    attackSound: 'arrow',
    melee: false,
  ),
];

/// What can be picked: every class as a man and a woman, stored as `look`.
const heroLooks = [
  (id: 'knight_m', label: '기사 남'),
  (id: 'knight_f', label: '기사 여'),
  (id: 'mage_m', label: '마법사 남'),
  (id: 'mage_f', label: '마법사 여'),
  (id: 'archer_m', label: '궁수 남'),
  (id: 'archer_f', label: '궁수 여'),
];

/// The file in assets/heroes for a stored look. Heroes from before these
/// sprites are `azure`, `ember`, `verdant`, `mage` or `archer`.
String spriteOf(String look) => switch (look) {
  'azure' || 'ember' || 'verdant' => 'knight_m',
  'mage' => 'mage_m',
  'archer' => 'archer_m',
  _ => look,
};

/// The class for a stored look.
HeroJob jobOf(String look) {
  final id = spriteOf(look).split('_').first;
  return heroJobs.firstWhere((j) => j.id == id, orElse: () => heroJobs.first);
}

/// In the order of [Stats.values].
const statLabels = ['체력', '공격력', '방어력', '민첩'];

class Stats {
  const Stats({
    required this.hp,
    required this.atk,
    required this.def,
    required this.spd,
  });

  static const zero = Stats(hp: 0, atk: 0, def: 0, spd: 0);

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

/// A piece of gear, as stored in stage rewards and `equipment.owned`.
class Equipment {
  const Equipment(this.data);
  final Map<String, dynamic> data;

  String get id => data['id'] as String;
  String get name => data['name'] as String;

  /// `weapon` or `armor`.
  String get slot => data['slot'] as String;

  Stats get bonus => Stats(
    hp: data['hp'] as int? ?? 0,
    atk: data['atk'] as int? ?? 0,
    def: data['def'] as int? ?? 0,
    spd: data['spd'] as int? ?? 0,
  );
}

const equipmentSlots = {'weapon': '무기', 'armor': '방어구'};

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
    this.titles = const [],
    this.isPremium = false,
    this.soundOn = true,
    this.name = '',
    this.onboarded = true,
  });

  /// A new hero still has to register an exam before reaching the tabs.
  factory UserProfile.newHero(String look, {String name = ''}) => UserProfile(
    look: look,
    name: name,
    onboarded: false,
    level: GameRules.startLevel,
    exp: GameRules.startExp,
    gold: GameRules.startGold,
    energy: GameRules.startEnergy,
    stats: jobOf(look).stats,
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
    // Heroes made before Phase 4 lack these, and before Phase 6 the last two.
    subjectCorrect: Map<String, int>.from(
      m['subjectCorrect'] as Map? ?? const {},
    ),
    streak: m['streak'] as int? ?? 0,
    lastClearDate: m['lastClearDate'] as String?,
    titles: List<String>.from(m['titles'] as List? ?? const []),
    isPremium: m['isPremium'] as bool? ?? false,
    soundOn: m['soundOn'] as bool? ?? true,
    // Heroes from before v2 have no name and skipped onboarding.
    name: m['name'] as String? ?? '',
    onboarded: m['onboarded'] as bool? ?? true,
  );

  final String look;
  final int level, exp, gold, energy, statPoints;
  final Stats stats;
  final Map<String, dynamic> equipment;

  /// Correct answers so far, by `Subject.name`.
  final Map<String, int> subjectCorrect;
  final int streak;
  final String? lastClearDate;
  final List<String> titles;

  /// Set by the subscribe screen: there is no real payment behind it.
  final bool isPremium;
  final bool soundOn;
  final String name;

  /// False until a new hero has registered an exam.
  final bool onboarded;

  HeroJob get job => jobOf(look);
  String get sprite => spriteOf(look);

  /// Gear won so far, by id.
  Map<String, Equipment> get owned => {
    for (final e in Map<String, dynamic>.from(
      equipment['owned'] as Map? ?? const {},
    ).entries)
      e.key: Equipment(Map<String, dynamic>.from(e.value as Map)),
  };

  /// What is worn in a slot, or null when it is empty.
  Equipment? equipped(String slot) => owned[equipment[slot]];

  Stats get gearBonus => equipmentSlots.keys
      .map(equipped)
      .nonNulls
      .fold(Stats.zero, (sum, e) => sum + e.bonus);

  /// What the hero fights with.
  Stats get battleStats => stats + gearBonus;

  /// The streak as of [today]: a missed day has already broken it.
  int streakOn(DateTime today) {
    final last = lastClearDate;
    if (last == null) return 0;
    return daysUntil(today, parseDateKey(last)) > 1 ? 0 : streak;
  }

  UserProfile copyWith({
    int? level,
    int? exp,
    int? gold,
    bool? onboarded,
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
    gold: gold ?? this.gold,
    energy: energy ?? this.energy,
    stats: stats ?? this.stats,
    statPoints: statPoints ?? this.statPoints,
    equipment: equipment,
    subjectCorrect: subjectCorrect ?? this.subjectCorrect,
    streak: streak ?? this.streak,
    lastClearDate: lastClearDate ?? this.lastClearDate,
    titles: titles,
    isPremium: isPremium,
    soundOn: soundOn,
    name: name,
    onboarded: onboarded ?? this.onboarded,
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
    'titles': titles,
    'isPremium': isPremium,
    'soundOn': soundOn,
    'name': name,
    'onboarded': onboarded,
  };
}
