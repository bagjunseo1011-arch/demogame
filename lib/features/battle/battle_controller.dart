import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/quiz_result.dart';
import 'battle_engine.dart';
import 'skills.dart';
import '../stage/world.dart';

typedef BattleSetup = ({
  Stage stage,
  Monster monster,
  Combatant hero,
  List<Skill> skills,
});

/// What the screen shows. It trails the engine, which has already finished
/// the turn by the time its animations play.
class BattleState {
  const BattleState({
    required this.heroHp,
    required this.enemyHp,
    required this.turn,
    required this.log,
  });

  final int heroHp, enemyHp, turn;
  final List<String> log;

  BattleState copyWith({int? heroHp, int? enemyHp, int? turn, String? line}) =>
      BattleState(
        heroHp: heroHp ?? this.heroHp,
        enemyHp: enemyHp ?? this.enemyHp,
        turn: turn ?? this.turn,
        log: line == null ? log : [...log, line],
      );
}

class BattleController extends Notifier<BattleState> {
  BattleController(this.setup);
  final BattleSetup setup;
  late BattleEngine engine;

  @override
  BattleState build() {
    engine = BattleEngine(
      hero: setup.hero,
      enemy: setup.monster.stats,
      enemyHeavyEvery: setup.monster.heavyEvery,
      random: Random(),
      skills: setup.skills,
    );
    return BattleState(
      heroHp: setup.hero.maxHp,
      enemyHp: setup.monster.stats.maxHp,
      turn: 0,
      log: ['${setup.monster.name}이(가) 나타났다!'],
    );
  }

  List<BattleEvent> start() => engine.start();

  List<BattleEvent> act(
    BattleAction action, {
    QuizResult? quiz,
    Skill? skill,
  }) => engine.act(action, quiz: quiz, skill: skill);

  /// Moves one played-back event onto the screen.
  void show(BattleEvent event) {
    final name = setup.monster.name;
    state = switch (event) {
      HitEvent(byHero: true) => state.copyWith(
        enemyHp: event.hpAfter,
        turn: engine.turn,
        line: '${event.skill?.name ?? '공격'}! $name에게 ${event.damage} 피해',
      ),
      HitEvent() => state.copyWith(
        heroHp: event.hpAfter,
        turn: engine.turn,
        line:
            '$name의 ${event.heavy ? '강공격' : '공격'}! '
            '${event.damage} 피해${event.guarded ? ' (방어)' : ''}',
      ),
      DodgeEvent(byHero: true) => state.copyWith(
        turn: engine.turn,
        line: '$name이(가) 공격을 피했다!',
      ),
      DodgeEvent() => state.copyWith(
        turn: engine.turn,
        line: '$name의 공격을 피했다!',
      ),
      MissEvent() => state.copyWith(
        turn: engine.turn,
        line: '오답! ${event.skill?.name ?? '공격'}이(가) 빗나갔다.',
      ),
      BuffEvent(skill: final s) => state.copyWith(
        turn: engine.turn,
        line: s.effect == SkillEffect.guard
            ? '받는 피해가 줄었다 (${s.turns}턴)'
            : '$name에게 출혈! (${s.turns}턴)',
      ),
      HealEvent() => state.copyWith(
        heroHp: event.hpAfter,
        turn: engine.turn,
        line: 'HP ${event.healed} 회복',
      ),
      BleedEvent() => state.copyWith(
        enemyHp: event.hpAfter,
        turn: engine.turn,
        line: '$name이(가) 출혈로 ${event.damage} 피해',
      ),
      GuardEvent() => state.copyWith(turn: engine.turn, line: '방어 자세를 취했다.'),
      PotionEvent() => state.copyWith(
        heroHp: event.hpAfter,
        turn: engine.turn,
        line: '포션으로 HP ${event.healed} 회복',
      ),
    };
  }
}

final battleProvider = NotifierProvider.autoDispose
    .family<BattleController, BattleState, BattleSetup>(BattleController.new);
