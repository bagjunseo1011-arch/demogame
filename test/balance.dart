import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:study_quest/core/game_rules.dart';
import 'package:study_quest/core/quiz_result.dart';
import 'package:study_quest/features/battle/battle_engine.dart';
import 'package:study_quest/features/battle/world.dart';
import 'package:study_quest/features/character/user_profile.dart';
import 'package:study_quest/features/growth/growth.dart';

List<Map<String, dynamic>> seed(String name) =>
    (jsonDecode(File('seed/$name.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();

Map<String, Monster> monsters() => {
  for (final m in seed('monsters'))
    m['id'] as String: Monster.fromMap(m['id'] as String, m),
};

List<Stage> stages() => [
  for (final s in seed('stages'))
    if (s['id'] != GameRules.ddayStageId) Stage.fromMap(s['id'] as String, s),
];

const _categories = QuizCategory.values;

/// Plays a battle the way a sensible player would: a potion when low, the
/// heavy attack whenever it is ready. Right answers come at [accuracy], and
/// 10 points less on the hard heavy-attack questions.
BattleEngine fight(Combatant hero, Monster m, double accuracy, Random random) {
  final b = BattleEngine(
    hero: hero,
    enemy: m.stats,
    enemyHeavyEvery: m.heavyEvery,
    random: random,
  )..start();
  while (!b.over) {
    if (b.heroHp < hero.maxHp * 0.35 && b.canUse(BattleAction.potion)) {
      b.act(BattleAction.potion);
      continue;
    }
    final heavy = b.canUse(BattleAction.heavy);
    final odds = heavy ? accuracy - 0.1 : accuracy;
    b.act(
      heavy ? BattleAction.heavy : BattleAction.attack,
      quiz: QuizResult(
        qid: '${b.turn}',
        correct: random.nextDouble() < odds,
        category: _categories[b.turn % _categories.length],
        difficulty: heavy ? 3 : 1,
      ),
    );
  }
  return b;
}

Combatant combatant(UserProfile p) {
  final s = p.battleStats;
  return Combatant(maxHp: s.hp, atk: s.atk, def: s.def, spd: s.spd);
}

/// The hero meeting each stage for the first time: a player who answers at
/// [accuracy], retries a stage until it falls, fights two battles a day,
/// spends points on attack, health and defence in turn and wears the newest
/// gear. Rewards go through the real settlement.
List<Combatant> progression(
  HeroJob job,
  double accuracy, {
  List<Stage>? stageList,
  Map<String, Monster>? monsterMap,
  int seed = 1,
}) {
  final all = stageList ?? stages();
  final m = monsterMap ?? monsters();
  final random = Random(seed);
  var p = UserProfile.newHero('${job.id}_m');
  var battles = 0, spent = 0;
  final met = <Combatant>[];
  for (final stage in all) {
    met.add(combatant(p));
    for (var tries = 0; tries < 30; tries++) {
      final b = fight(combatant(p), m[stage.monsterId]!, accuracy, random);
      final won = b.phase == BattlePhase.win;
      final day = DateTime.utc(2026, 11, 1).add(Duration(days: battles ~/ 2));
      battles++;
      final plan = planSettlement(
        p,
        stage: stage,
        won: won,
        turns: b.turn,
        answers: b.answers,
        date:
            '${day.year}-${day.month.toString().padLeft(2, '0')}-'
            '${day.day.toString().padLeft(2, '0')}',
      );
      p = UserProfile.fromMap({...p.toMap(), ...plan.user});
      if (stage.equipment case final item? when won) {
        p = UserProfile.fromMap({
          ...p.toMap(),
          'equipment': {...p.equipment, item.slot: item.id},
        });
      }
      while (p.statPoints > 0) {
        final i = spent++ % 3;
        p = allocateStats(
          p,
          Stats(
            hp: i == 1 ? 1 : 0,
            atk: i == 0 ? 1 : 0,
            def: i == 2 ? 1 : 0,
            spd: 0,
          ),
        );
      }
      if (won) break;
    }
  }
  return met;
}

double winRate(Combatant hero, Monster m, double accuracy, {int runs = 2000}) {
  var wins = 0;
  for (var s = 0; s < runs; s++) {
    if (fight(hero, m, accuracy, Random(s)).phase == BattlePhase.win) wins++;
  }
  return wins / runs;
}

/// Win rates by stage for one job at one accuracy, averaged over [players]
/// progressions so one lucky or unlucky run does not decide it.
List<double> stageRates(
  HeroJob job,
  double accuracy, {
  List<Stage>? stageList,
  Map<String, Monster>? monsterMap,
  int runs = 2000,
  int players = 5,
}) {
  final all = stageList ?? stages();
  final m = monsterMap ?? monsters();
  final sums = List.filled(all.length, 0.0);
  for (var p = 1; p <= players; p++) {
    final heroes = progression(
      job,
      accuracy,
      stageList: all,
      monsterMap: m,
      seed: p,
    );
    for (final (i, s) in all.indexed) {
      sums[i] += winRate(
        heroes[i],
        m[s.monsterId]!,
        accuracy,
        runs: runs ~/ players,
      );
    }
  }
  return [for (final x in sums) x / players];
}
