import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/game_rules.dart';
import 'package:study_quest/features/battle/battle_engine.dart';
import 'package:study_quest/features/battle/world.dart';
import 'package:study_quest/features/character/user_profile.dart';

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

/// A steady player: two battles and eight right answers a day, points spread,
/// wearing the best gear the stages before have dropped.
// The v1 economy the current monster table was tuned for. v2-3 replaces this
// with the quiz-accuracy simulation and retunes the monsters.
const _v1CorrectPerBonus = 5, _v1StreakPerSpd = 3;

Combatant heroAtStage(int index, HeroJob job) {
  final day = index ~/ 2 + 1;
  var level = 1, exp = (day - 1) * 8 * GameRules.expPerCorrect;
  while (exp >= GameRules.expToLevelUp(level)) {
    exp -= GameRules.expToLevelUp(level);
    level++;
  }
  final points = (level - 1) * GameRules.statPointsPerLevel;
  final studied = (day - 1) * 8 ~/ _v1CorrectPerBonus;
  final atkGear = index > 14
      ? 6
      : index > 8
      ? 4
      : index > 2
      ? 2
      : 0;
  final defGear = index > 11
      ? 4
      : index > 5
      ? 2
      : 0;
  return Combatant(
    maxHp: job.stats.hp + (points ~/ 4) + studied ~/ 2,
    atk: job.stats.atk + (points * 2 ~/ 4) + (studied + 1) ~/ 2 + atkGear,
    def: job.stats.def + (points ~/ 4) + defGear,
    spd: job.stats.spd + (day - 1) ~/ _v1StreakPerSpd,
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

  test('D-day 스테이지는 월드 밖에 있고 특별 장비를 준다', () {
    final s = seed('stages')
        .firstWhere((x) => x['id'] == GameRules.ddayStageId);
    final stage = Stage.fromMap(GameRules.ddayStageId, s);
    expect(stage.world, 0);
    expect(stage.equipment?.slot, 'weapon');
    expect(monsters()[stage.monsterId]?.boss, isTrue);
    expect(
      File('assets/fx/${monsters()[stage.monsterId]!.image}.png').existsSync(),
      isTrue,
    );
  });

  for (final job in heroJobs) {
    test('꾸준히 공부한 ${job.label} 기준 승률이 목표 구간에 든다', () {
      final m = monsters();
      final s = stages();
      final rates = [
        for (final (i, stage) in s.indexed)
          winRate(heroAtStage(i, job), m[stage.monsterId]!),
      ];
      // ignore: avoid_print
      print(
        '${job.label}: '
        '${[for (final r in rates) (r * 100).round()].join(' ')}',
      );
      expect(rates.first, greaterThan(0.9));
      for (final (i, stage) in s.indexed) {
        if (stage.isBoss) {
          expect(rates[i], inInclusiveRange(0.4, 0.9), reason: stage.id);
        } else {
          expect(rates[i], greaterThanOrEqualTo(0.65), reason: stage.id);
        }
      }
    });
  }

  test('직업마다 효과 시트, 사운드, 남녀 스프라이트가 모두 있다', () {
    for (final job in heroJobs) {
      for (final sheet in [job.attackSheet, job.heavySheet]) {
        expect(File('assets/fx/fx_$sheet.png').existsSync(), isTrue);
      }
      expect(File('assets/sfx/${job.attackSound}.wav').existsSync(), isTrue);
    }
    for (final look in heroLooks) {
      expect(File('assets/heroes/${look.id}.png').existsSync(), isTrue);
      for (final anim in [
        'idle',
        'attack',
        'heavy',
        'guard',
        'hurt',
        'heal',
        'death',
      ]) {
        expect(
          File('assets/fx/hero_${look.id}_$anim.json').existsSync(),
          isTrue,
          reason: '${look.id} $anim',
        );
      }
    }
    for (final name in ['shield-block', 'heal', 'level-up']) {
      expect(File('assets/fx/fx_$name.png').existsSync(), isTrue);
    }
  });

  test('직업은 look에서 읽고 예전 캐릭터도 그림을 찾는다', () {
    expect(jobOf('mage_f').label, '마법사');
    expect(jobOf('archer_m').attackSound, 'arrow');
    expect(jobOf('knight_f').melee, isTrue);
    expect(UserProfile.newHero('mage_f').stats.atk, 12);
    expect(UserProfile.newHero('archer_m').job.id, 'archer');
    for (final old in ['azure', 'ember', 'verdant']) {
      expect(jobOf(old).id, 'knight');
      expect(spriteOf(old), 'knight_m');
    }
    expect(spriteOf('mage'), 'mage_m');
    expect(spriteOf('archer'), 'archer_m');
  });
}
