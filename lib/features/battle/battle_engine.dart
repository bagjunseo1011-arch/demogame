import 'dart:math';

import '../../core/game_rules.dart';
import '../../core/quiz_result.dart';
import '../growth/growth.dart';
import 'skills.dart';

enum BattlePhase { ready, playerTurn, enemyTurn, win, lose }

enum BattleAction { attack, skill, guard, potion }

class Combatant {
  const Combatant({
    required this.maxHp,
    required this.atk,
    required this.def,
    required this.spd,
  });
  final int maxHp, atk, def, spd;
}

/// What happened, in order. The screen plays these back; the engine has
/// already finished by then, so it never waits on an animation.
sealed class BattleEvent {
  const BattleEvent();
}

class HitEvent extends BattleEvent {
  const HitEvent({
    required this.byHero,
    required this.damage,
    required this.hpAfter,
    required this.guarded,
    this.heavy = false,
    this.skill,
  });
  final bool byHero, guarded;

  /// The monster's heavy blow; heroes have skills instead.
  final bool heavy;

  /// The hero's skill, null for a plain attack.
  final Skill? skill;
  final int damage, hpAfter;
}

class DodgeEvent extends BattleEvent {
  const DodgeEvent({required this.byHero, this.heavy = false, this.skill});

  /// Whether the hero was the attacker, so the monster is the one who dodged.
  final bool byHero;
  final bool heavy;
  final Skill? skill;
}

/// A wrong answer: the hero's attack or skill does nothing.
class MissEvent extends BattleEvent {
  const MissEvent({this.skill});
  final Skill? skill;
}

/// A skill's guard or bleed took hold.
class BuffEvent extends BattleEvent {
  const BuffEvent({required this.skill});
  final Skill skill;
}

/// A skill healed the hero.
class HealEvent extends BattleEvent {
  const HealEvent({required this.healed, required this.hpAfter});
  final int healed, hpAfter;
}

/// The monster bled at the start of its turn.
class BleedEvent extends BattleEvent {
  const BleedEvent({required this.damage, required this.hpAfter});
  final int damage, hpAfter;
}

class GuardEvent extends BattleEvent {
  const GuardEvent();
}

class PotionEvent extends BattleEvent {
  const PotionEvent({required this.healed, required this.hpAfter});
  final int healed, hpAfter;
}

/// Damage for an attacker on a defender, before any guard.
int rollDamage(int atk, int def, double multiplier, Random random) {
  final base = max(1.0, atk * multiplier - def * GameRules.defenseFactor);
  final spread =
      GameRules.damageMin +
      random.nextDouble() * (GameRules.damageMax - GameRules.damageMin);
  return max(1, (base * spread).round());
}

/// Chance the defender slips an attack.
double dodgeChance(int defenderSpd, int attackerSpd) =>
    ((defenderSpd - attackerSpd) * GameRules.dodgePerSpd).clamp(
      0.0,
      GameRules.maxDodge,
    );

/// The whole battle. Pure and synchronous, so a seed replays it exactly.
class BattleEngine {
  BattleEngine({
    required this.hero,
    required this.enemy,
    required this.enemyHeavyEvery,
    required this.random,
    this.skills = const [],
  }) : heroHp = hero.maxHp,
       enemyHp = enemy.maxHp;

  final Combatant hero, enemy;

  /// The monster's pattern: every this many of its turns is a heavy attack.
  final int enemyHeavyEvery;
  final Random random;

  /// The skills the hero has learned.
  final List<Skill> skills;

  BattlePhase phase = BattlePhase.ready;
  int heroHp, enemyHp;

  /// Player actions taken so far.
  int turn = 0;

  int potions = GameRules.potionsPerBattle;

  /// Every quiz answered so far, in order.
  final answers = <BattleAnswer>[];

  /// Question ids already asked, so none comes twice in one battle.
  Set<String> get asked => {for (final a in answers) a.quiz.qid};

  final _cooldowns = <String, int>{};
  int _enemyTurns = 0;
  bool _guarding = false;
  int _guardTurns = 0;
  double _guardFactor = 1;
  int _bleedTurns = 0;
  int _bleedDamage = 0;

  bool get over => phase == BattlePhase.win || phase == BattlePhase.lose;

  /// Player turns until [skill] can be used again.
  int cooldownOf(Skill skill) => _cooldowns[skill.id] ?? 0;

  bool canUseSkill(Skill skill) =>
      skills.any((s) => s.id == skill.id) && cooldownOf(skill) == 0;

  bool canUse(BattleAction action) => switch (action) {
    BattleAction.skill => skills.any(canUseSkill),
    BattleAction.potion => potions > 0 && heroHp < hero.maxHp,
    _ => true,
  };

  /// Decides who goes first. Ties go to the hero.
  List<BattleEvent> start() {
    if (phase != BattlePhase.ready) throw StateError('already started');
    if (hero.spd >= enemy.spd) {
      phase = BattlePhase.playerTurn;
      return const [];
    }
    return _enemyTurn();
  }

  /// Attacks and skills need the [quiz] answered for them; a wrong one does
  /// nothing. A skill also needs which [skill].
  List<BattleEvent> act(BattleAction action, {QuizResult? quiz, Skill? skill}) {
    final asksQuiz =
        action == BattleAction.attack || action == BattleAction.skill;
    if (asksQuiz && quiz == null) throw ArgumentError.notNull('quiz');
    if (action == BattleAction.skill && skill == null) {
      throw ArgumentError.notNull('skill');
    }
    final usable = action == BattleAction.skill
        ? canUseSkill(skill!)
        : canUse(action);
    if (phase != BattlePhase.playerTurn || !usable) {
      throw StateError('$action is not available in $phase');
    }
    turn++;
    for (final id in _cooldowns.keys.toList()) {
      if (_cooldowns[id]! > 0) _cooldowns[id] = _cooldowns[id]! - 1;
    }
    final used = action == BattleAction.skill ? skill : null;
    if (used != null) _cooldowns[used.id] = used.cooldown;
    if (asksQuiz) answers.add((quiz: quiz!, skillId: used?.id));

    final events = switch (action) {
      BattleAction.attack ||
      BattleAction.skill => _heroAttack(used, correct: quiz!.correct),
      BattleAction.guard => [_guard()],
      BattleAction.potion => [_potion()],
    };
    if (enemyHp == 0) {
      phase = BattlePhase.win;
      return events;
    }
    return [...events, ..._enemyTurn()];
  }

  List<BattleEvent> _heroAttack(Skill? skill, {required bool correct}) {
    if (!correct) return [MissEvent(skill: skill)];
    final events = <BattleEvent>[];
    var landed = false;
    if (random.nextDouble() < dodgeChance(enemy.spd, hero.spd)) {
      events.add(DodgeEvent(byHero: true, skill: skill));
    } else {
      final damage = rollDamage(hero.atk, enemy.def, skill?.power ?? 1, random);
      enemyHp = max(0, enemyHp - damage);
      landed = true;
      events.add(
        HitEvent(
          byHero: true,
          skill: skill,
          damage: damage,
          hpAfter: enemyHp,
          guarded: false,
        ),
      );
    }
    if (skill == null || enemyHp == 0) return events;
    switch (skill.effect) {
      case SkillEffect.none:
        break;
      case SkillEffect.guard:
        _guardTurns = skill.turns;
        _guardFactor = skill.amount;
        events.add(BuffEvent(skill: skill));
      case SkillEffect.bleed when landed:
        _bleedTurns = skill.turns;
        _bleedDamage = max(1, (hero.atk * skill.amount).round());
        events.add(BuffEvent(skill: skill));
      case SkillEffect.bleed:
        break;
      case SkillEffect.heal:
        final healed = min(
          (hero.maxHp * skill.amount).round(),
          hero.maxHp - heroHp,
        );
        if (healed > 0) {
          heroHp += healed;
          events.add(HealEvent(healed: healed, hpAfter: heroHp));
        }
    }
    return events;
  }

  BattleEvent _guard() {
    _guarding = true;
    return const GuardEvent();
  }

  BattleEvent _potion() {
    potions--;
    final healed = min(
      (hero.maxHp * GameRules.potionHeal).round(),
      hero.maxHp - heroHp,
    );
    heroHp += healed;
    return PotionEvent(healed: healed, hpAfter: heroHp);
  }

  List<BattleEvent> _enemyTurn() {
    phase = BattlePhase.enemyTurn;
    final events = <BattleEvent>[];
    if (_bleedTurns > 0) {
      _bleedTurns--;
      enemyHp = max(0, enemyHp - _bleedDamage);
      events.add(BleedEvent(damage: _bleedDamage, hpAfter: enemyHp));
      if (enemyHp == 0) {
        phase = BattlePhase.win;
        return events;
      }
    }
    _enemyTurns++;
    final heavy = _enemyTurns % enemyHeavyEvery == 0;
    // The guard action lasts this turn; a guard skill lasts its turns.
    final factor = min(
      _guarding ? GameRules.guardFactor : 1.0,
      _guardTurns > 0 ? _guardFactor : 1.0,
    );
    _guarding = false;
    if (_guardTurns > 0) _guardTurns--;
    if (random.nextDouble() < dodgeChance(hero.spd, enemy.spd)) {
      events.add(DodgeEvent(byHero: false, heavy: heavy));
    } else {
      final rolled = rollDamage(
        enemy.atk,
        hero.def,
        heavy ? GameRules.enemyHeavyMultiplier : 1,
        random,
      );
      final damage = factor < 1 ? max(1, (rolled * factor).round()) : rolled;
      heroHp = max(0, heroHp - damage);
      events.add(
        HitEvent(
          byHero: false,
          heavy: heavy,
          damage: damage,
          hpAfter: heroHp,
          guarded: factor < 1,
        ),
      );
    }
    phase = heroHp == 0 ? BattlePhase.lose : BattlePhase.playerTurn;
    return events;
  }
}
