import '../character/user_profile.dart';

/// What a skill does besides its damage, when its question is answered right.
enum SkillEffect {
  none,

  /// Monster blows land at [Skill.amount] of their damage for [Skill.turns]
  /// monster turns.
  guard,

  /// The monster loses [Skill.amount] × the hero's attack at the start of
  /// each of its next [Skill.turns] turns. Only when the blow lands.
  bleed,

  /// The hero heals [Skill.amount] of their maximum HP.
  heal,
}

/// One skill. Its id is `{job}-{n}`, so a profile can name a job's first
/// skill without this table.
class Skill {
  const Skill(
    this.id,
    this.name, {
    required this.level,
    required this.power,
    required this.cooldown,
    required this.fx,
    this.hard = false,
    this.effect = SkillEffect.none,
    this.turns = 0,
    this.amount = 0,
  });

  final String id, name;

  /// The level a hero must reach before learning it.
  final int level;

  /// Damage multiplier, as an attack is 1.0.
  final double power;

  /// Player turns it stays unusable after being used.
  final int cooldown;

  /// A difficulty-3 question instead of difficulty 1 or 2.
  final bool hard;

  final SkillEffect effect;
  final int turns;
  final double amount;

  /// The effect sheet, `fx_{fx}` in assets/fx.
  final String fx;

  String get job => id.split('-').first;

  Set<int> get difficulties => hard ? const {3} : const {1, 2};

  /// One line for the skill list.
  String get summary {
    final parts = [
      '피해 ×${power.toStringAsFixed(1)}',
      '쿨타임 $cooldown턴',
      if (hard) '어려운 문제',
    ];
    final effectText = switch (effect) {
      SkillEffect.none => null,
      SkillEffect.guard => '받는 피해 ${((1 - amount) * 100).round()}% 감소 $turns턴',
      SkillEffect.bleed => '출혈 $turns턴 (공격력의 ${(amount * 100).round()}%)',
      SkillEffect.heal => 'HP ${(amount * 100).round()}% 회복',
    };
    return [...parts, ?effectText].join(' · ');
  }
}

/// Every skill, six per job in the order they are learned.
// Numbers are tuned with test/balance.dart; see docs/CHANGE_v4.md.
const allSkills = [
  Skill(
    'knight-1',
    '강타',
    level: 1,
    power: 1.3,
    cooldown: 2,
    fx: 'heavy-cleave',
  ),
  Skill(
    'knight-2',
    '방패 올리기',
    level: 2,
    power: 0.8,
    cooldown: 3,
    fx: 'shield-block',
    effect: SkillEffect.guard,
    turns: 2,
    amount: 0.6,
  ),
  Skill(
    'knight-3',
    '회전 베기',
    level: 4,
    power: 1.6,
    cooldown: 3,
    fx: 'spin-slash',
    hard: true,
  ),
  Skill(
    'knight-4',
    '출혈 베기',
    level: 6,
    power: 1.1,
    cooldown: 4,
    fx: 'blood-slash',
    effect: SkillEffect.bleed,
    turns: 3,
    amount: 0.4,
  ),
  Skill(
    'knight-5',
    '대지 가르기',
    level: 8,
    power: 2.0,
    cooldown: 4,
    fx: 'quake',
    hard: true,
  ),
  Skill(
    'knight-6',
    '수호의 일격',
    level: 11,
    power: 1.8,
    cooldown: 5,
    fx: 'thrust',
    hard: true,
    effect: SkillEffect.heal,
    amount: 0.15,
  ),
  Skill('mage-1', '화염구', level: 1, power: 1.3, cooldown: 2, fx: 'fire-blast'),
  Skill(
    'mage-2',
    '마나 방벽',
    level: 2,
    power: 0.8,
    cooldown: 3,
    fx: 'mana-shield',
    effect: SkillEffect.guard,
    turns: 2,
    amount: 0.6,
  ),
  Skill(
    'mage-3',
    '번개',
    level: 4,
    power: 1.6,
    cooldown: 3,
    fx: 'thunder-bolt',
    hard: true,
  ),
  Skill(
    'mage-4',
    '화상',
    level: 6,
    power: 1.1,
    cooldown: 4,
    fx: 'fire-ring',
    effect: SkillEffect.bleed,
    turns: 3,
    amount: 0.4,
  ),
  Skill(
    'mage-5',
    '치유의 빛',
    level: 8,
    power: 1.0,
    cooldown: 5,
    fx: 'smite',
    effect: SkillEffect.heal,
    amount: 0.25,
  ),
  Skill(
    'mage-6',
    '유성',
    level: 11,
    power: 2.2,
    cooldown: 5,
    fx: 'meteor',
    hard: true,
  ),
  Skill(
    'archer-1',
    '조준 사격',
    level: 1,
    power: 1.3,
    cooldown: 2,
    fx: 'aimed-shot',
  ),
  Skill(
    'archer-2',
    '회피 자세',
    level: 2,
    power: 0.8,
    cooldown: 3,
    fx: 'heavy-landing',
    effect: SkillEffect.guard,
    turns: 2,
    amount: 0.6,
  ),
  Skill(
    'archer-3',
    '관통 화살',
    level: 4,
    power: 1.6,
    cooldown: 3,
    fx: 'bow-power',
    hard: true,
  ),
  Skill(
    'archer-4',
    '독화살',
    level: 6,
    power: 1.1,
    cooldown: 4,
    fx: 'poison-arrow',
    effect: SkillEffect.bleed,
    turns: 3,
    amount: 0.4,
  ),
  Skill(
    'archer-5',
    '연사',
    level: 8,
    power: 1.9,
    cooldown: 4,
    fx: 'arrow-volley',
    hard: true,
  ),
  Skill(
    'archer-6',
    '바람의 화살',
    level: 11,
    power: 1.8,
    cooldown: 5,
    fx: 'wind-arrow',
    hard: true,
    effect: SkillEffect.heal,
    amount: 0.15,
  ),
];

final _byId = {for (final s in allSkills) s.id: s};

Skill? skillById(String id) => _byId[id];

List<Skill> skillsOf(String job) => [
  for (final s in allSkills)
    if (s.job == job) s,
];

/// The hero's skills in learning order. Ids of another job or unknown ids,
/// say from an edited document, are left out.
List<Skill> learnedSkills(UserProfile p) => [
  for (final s in skillsOf(p.job.id))
    if (p.skills.contains(s.id)) s,
];

/// Skills the hero could learn right now.
List<Skill> learnable(UserProfile p) => p.skillPoints <= 0
    ? const []
    : [
        for (final s in skillsOf(p.job.id))
          if (p.level >= s.level && !p.skills.contains(s.id)) s,
      ];

/// Spends a skill point on [id].
UserProfile learnSkill(UserProfile p, String id) {
  final skill = skillById(id);
  if (skill == null || !learnable(p).contains(skill)) {
    throw ArgumentError('배울 수 없는 기술입니다.');
  }
  return p.copyWith(skills: [...p.skills, id], skillPoints: p.skillPoints - 1);
}
