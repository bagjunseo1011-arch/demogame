import 'dart:math';

import '../../core/game_rules.dart';
import '../../core/quiz_result.dart';
import '../growth/growth.dart';

enum BattlePhase { ready, playerTurn, enemyTurn, win, lose }

enum BattleAction { attack, heavy, guard, potion }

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
    required this.heavy,
    required this.damage,
    required this.hpAfter,
    required this.guarded,
  });
  final bool byHero, heavy, guarded;
  final int damage, hpAfter;
}

class DodgeEvent extends BattleEvent {
  const DodgeEvent({required this.byHero, required this.heavy});

  /// Whether the hero was the attacker, so the monster is the one who dodged.
  final bool byHero;
  final bool heavy;
}

/// A wrong answer: the hero's attack does nothing.
class MissEvent extends BattleEvent {
  const MissEvent({required this.heavy});
  final bool heavy;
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
  }) : heroHp = hero.maxHp,
       enemyHp = enemy.maxHp;

  final Combatant hero, enemy;

  /// The monster's pattern: every this many of its turns is a heavy attack.
  final int enemyHeavyEvery;
  final Random random;

  BattlePhase phase = BattlePhase.ready;
  int heroHp, enemyHp;

  /// Player actions taken so far.
  int turn = 0;

  /// Turns until the heavy attack can be used again.
  int heavyCooldown = 0;
  int potions = GameRules.potionsPerBattle;

  /// Every quiz answered so far, in order.
  final answers = <BattleAnswer>[];

  /// Question ids already asked, so none comes twice in one battle.
  Set<String> get asked => {for (final a in answers) a.quiz.qid};

  int _enemyTurns = 0;
  bool _guarding = false;

  bool get over => phase == BattlePhase.win || phase == BattlePhase.lose;

  bool canUse(BattleAction action) => switch (action) {
    BattleAction.heavy => heavyCooldown == 0,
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

  /// Attacks need the [quiz] answered for them; a wrong one does no damage.
  List<BattleEvent> act(BattleAction action, {QuizResult? quiz}) {
    if (phase != BattlePhase.playerTurn || !canUse(action)) {
      throw StateError('$action is not available in $phase');
    }
    final attacking =
        action == BattleAction.attack || action == BattleAction.heavy;
    if (attacking && quiz == null) {
      throw ArgumentError.notNull('quiz');
    }
    turn++;
    if (action != BattleAction.heavy && heavyCooldown > 0) heavyCooldown--;
    if (attacking) {
      answers.add((quiz: quiz!, heavy: action == BattleAction.heavy));
    }
    final events = switch (action) {
      BattleAction.attack => [
        _heroAttack(heavy: false, correct: quiz!.correct),
      ],
      BattleAction.heavy => [_heroAttack(heavy: true, correct: quiz!.correct)],
      BattleAction.guard => [_guard()],
      BattleAction.potion => [_potion()],
    };
    if (enemyHp == 0) {
      phase = BattlePhase.win;
      return events;
    }
    return [...events, ..._enemyTurn()];
  }

  BattleEvent _heroAttack({required bool heavy, required bool correct}) {
    if (heavy) heavyCooldown = GameRules.heavyCooldown;
    if (!correct) return MissEvent(heavy: heavy);
    if (random.nextDouble() < dodgeChance(enemy.spd, hero.spd)) {
      return DodgeEvent(byHero: true, heavy: heavy);
    }
    final damage = rollDamage(
      hero.atk,
      enemy.def,
      heavy ? GameRules.heavyMultiplier : 1,
      random,
    );
    enemyHp = max(0, enemyHp - damage);
    return HitEvent(
      byHero: true,
      heavy: heavy,
      damage: damage,
      hpAfter: enemyHp,
      guarded: false,
    );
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
    _enemyTurns++;
    final heavy = _enemyTurns % enemyHeavyEvery == 0;
    final guarded = _guarding;
    _guarding = false;
    final BattleEvent event;
    if (random.nextDouble() < dodgeChance(hero.spd, enemy.spd)) {
      event = DodgeEvent(byHero: false, heavy: heavy);
    } else {
      final rolled = rollDamage(
        enemy.atk,
        hero.def,
        heavy ? GameRules.enemyHeavyMultiplier : 1,
        random,
      );
      final damage = guarded
          ? max(1, (rolled * GameRules.guardFactor).round())
          : rolled;
      heroHp = max(0, heroHp - damage);
      event = HitEvent(
        byHero: false,
        heavy: heavy,
        damage: damage,
        hpAfter: heroHp,
        guarded: guarded,
      );
    }
    phase = heroHp == 0 ? BattlePhase.lose : BattlePhase.playerTurn;
    return [event];
  }
}
