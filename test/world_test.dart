import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/game_rules.dart';
import 'package:study_quest/features/battle/battle_engine.dart';
import 'package:study_quest/features/battle/world.dart';

List<Map<String, dynamic>> seed(String name) =>
    (jsonDecode(File('seed/$name.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();

Map<String, Monster> monsters() => {
  for (final m in seed('monsters'))
    m['id'] as String: Monster.fromMap(m['id'] as String, m),
};

List<Stage> stages() => [
  for (final s in seed('stages')) Stage.fromMap(s['id'] as String, s),
];

/// A steady player: two battles and eight right answers a day, points spread.
Combatant heroAtStage(int index) {
  final day = index ~/ 2 + 1;
  var level = 1, exp = (day - 1) * 8 * GameRules.expPerCorrect;
  while (exp >= GameRules.expToLevelUp(level)) {
    exp -= GameRules.expToLevelUp(level);
    level++;
  }
  final points = (level - 1) * GameRules.statPointsPerLevel;
  final studied = (day - 1) * 8 ~/ GameRules.correctPerBonus;
  return Combatant(
    maxHp: GameRules.startHp + (points ~/ 4) + studied ~/ 2,
    atk: GameRules.startAtk + (points * 2 ~/ 4) + (studied + 1) ~/ 2,
    def: GameRules.startDef + (points ~/ 4),
    spd: GameRules.startSpd + (day - 1) ~/ GameRules.streakPerSpd,
  );
}

BattleAction play(BattleEngine b) {
  if (b.heroHp < b.hero.maxHp * 0.35 && b.canUse(BattleAction.potion)) {
    return BattleAction.potion;
  }
  return b.canUse(BattleAction.heavy)
      ? BattleAction.heavy
      : BattleAction.attack;
}

double winRate(Combatant hero, Monster m, {int runs = 3000}) {
  var wins = 0;
  for (var seed = 0; seed < runs; seed++) {
    final b = BattleEngine(
      hero: hero,
      enemy: m.stats,
      enemyHeavyEvery: m.heavyEvery,
      random: Random(seed),
    )..start();
    while (!b.over) {
      b.act(play(b));
    }
    if (b.phase == BattlePhase.win) wins++;
  }
  return wins / runs;
}

void main() {
  group('해금', () {
    const none = <String, StageProgress>{};
    const done = StageProgress(cleared: true, bestTurns: 4);

    test('첫 스테이지는 처음부터 열려 있다', () {
      final s = stages();
      expect(isUnlocked(s, none, s[0]), isTrue);
    });

    test('앞 스테이지를 깨야 다음이 열린다', () {
      final s = stages();
      expect(isUnlocked(s, none, s[1]), isFalse);
      expect(isUnlocked(s, {s[0].id: done}, s[1]), isTrue);
    });

    test('월드 보스를 깨야 다음 월드가 열린다', () {
      final s = stages();
      final firstOfW2 = s.firstWhere((x) => x.world == 2);
      expect(isUnlocked(s, {s[4].id: done}, firstOfW2), isFalse);
      expect(isUnlocked(s, {s[5].id: done}, firstOfW2), isTrue);
    });
  });

  group('시드 데이터', () {
    test('월드 3개에 스테이지 5개와 보스가 있다', () {
      final s = stages();
      expect(s, hasLength(18));
      for (final world in [1, 2, 3]) {
        final here = s.where((x) => x.world == world).toList();
        expect(here.map((x) => x.order), [1, 2, 3, 4, 5, 6]);
        expect(here.last.isBoss, isTrue);
        expect(here.first.isBoss, isFalse);
      }
    });

    test('모든 스테이지의 몬스터와 이미지가 실제로 있다', () {
      final m = monsters();
      for (final stage in stages()) {
        final monster = m[stage.monsterId];
        expect(monster, isNotNull, reason: stage.id);
        expect(File('assets/fx/${monster!.image}.png').existsSync(), isTrue);
        expect(monster.boss, stage.isBoss, reason: stage.id);
        expect(stage.energyCost, GameRules.entryEnergy);
      }
    });

    test('월드마다 배경 시트가 있다', () {
      for (final name in ['meadow', 'cave', 'ruins']) {
        expect(File('assets/fx/$name.png').existsSync(), isTrue);
      }
    });

    test('장비는 스테이지 3과 보스에서 나온다', () {
      for (final s in stages()) {
        expect(s.equipment != null, s.order == 3 || s.order == 6, reason: s.id);
      }
    });
  });

  test('꾸준히 공부한 플레이어 기준 승률이 목표 구간에 든다', () {
    final m = monsters();
    final s = stages();
    final rates = [
      for (final (i, stage) in s.indexed)
        winRate(heroAtStage(i), m[stage.monsterId]!),
    ];
    // ignore: avoid_print
    print(
      [
        for (final (i, stage) in s.indexed)
          '${stage.id} ${(rates[i] * 100).toStringAsFixed(0)}%',
      ].join('\n'),
    );
    expect(rates.first, greaterThan(0.95));
    for (final (i, stage) in s.indexed) {
      if (stage.isBoss) {
        expect(rates[i], inInclusiveRange(0.45, 0.85), reason: stage.id);
      } else {
        expect(rates[i], greaterThanOrEqualTo(0.7), reason: stage.id);
      }
    }
  });
}
