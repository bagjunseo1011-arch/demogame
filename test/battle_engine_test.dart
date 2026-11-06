import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/features/battle/battle_engine.dart';

/// Always rolls [value], so the random spread and dodge checks are fixed.
class FixedRandom implements Random {
  FixedRandom(this.value);
  final double value;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
}

const hero = Combatant(maxHp: 100, atk: 10, def: 5, spd: 5);
const enemy = Combatant(maxHp: 60, atk: 8, def: 2, spd: 3);

// 0.5 lands the spread exactly on 1.0 and fails any dodge below 50%.
BattleEngine engine({
  Combatant h = hero,
  Combatant e = enemy,
  int heavyEvery = 3,
  double roll = 0.5,
}) => BattleEngine(
  hero: h,
  enemy: e,
  enemyHeavyEvery: heavyEvery,
  random: FixedRandom(roll),
);

void main() {
  group('공식', () {
    test('데미지는 ATK × 배율 − DEF × 0.5에 난수를 곱해 반올림한다', () {
      expect(rollDamage(10, 2, 1, FixedRandom(0.5)), 9);
      expect(rollDamage(10, 2, 1.8, FixedRandom(0.5)), 17);
      expect(rollDamage(100, 0, 1, FixedRandom(0)), 90);
      expect(rollDamage(100, 0, 1, FixedRandom(0.999)), 110);
    });

    test('방어력이 아무리 높아도 최소 1이다', () {
      expect(rollDamage(1, 999, 1, FixedRandom(0)), 1);
    });

    test('회피는 민첩이 같거나 낮으면 0이고 30%가 상한이다', () {
      expect(dodgeChance(5, 5), 0);
      expect(dodgeChance(3, 5), 0);
      expect(dodgeChance(6, 5), closeTo(0.02, 1e-9));
      expect(dodgeChance(15, 5), closeTo(0.2, 1e-9));
      expect(dodgeChance(99, 5), closeTo(0.3, 1e-9));
    });
  });

  group('선공', () {
    test('민첩이 높은 플레이어가 먼저다', () {
      final b = engine();
      expect(b.start(), isEmpty);
      expect(b.phase, BattlePhase.playerTurn);
    });

    test('동률이면 플레이어가 먼저다', () {
      final b = engine(e: const Combatant(maxHp: 9, atk: 1, def: 1, spd: 5));
      expect(b.start(), isEmpty);
    });

    test('몬스터가 더 빠르면 먼저 공격한다', () {
      final b = engine(e: const Combatant(maxHp: 60, atk: 8, def: 2, spd: 6));
      final events = b.start();
      expect(events.single, isA<HitEvent>());
      expect((events.single as HitEvent).byHero, isFalse);
      expect(b.phase, BattlePhase.playerTurn);
    });

    test('두 번 시작할 수 없다', () {
      final b = engine()..start();
      expect(b.start, throwsStateError);
    });
  });

  group('플레이어 행동', () {
    test('공격하면 적 HP가 줄고 몬스터가 반격한다', () {
      final b = engine()..start();
      final events = b.act(BattleAction.attack);
      final hit = events[0] as HitEvent;
      expect(hit.byHero, isTrue);
      expect(hit.damage, 9);
      expect(b.enemyHp, 51);
      expect((events[1] as HitEvent).byHero, isFalse);
      expect(b.heroHp, 100 - 6);
      expect(b.turn, 1);
    });

    test('강공격 뒤 3턴은 쓸 수 없고 그다음에 다시 쓸 수 있다', () {
      final b = engine(e: const Combatant(maxHp: 999, atk: 1, def: 0, spd: 1))
        ..start();
      b.act(BattleAction.heavy);
      for (final left in [3, 2, 1]) {
        expect(b.heavyCooldown, left);
        expect(b.canUse(BattleAction.heavy), isFalse);
        expect(() => b.act(BattleAction.heavy), throwsStateError);
        b.act(BattleAction.attack);
      }
      expect(b.canUse(BattleAction.heavy), isTrue);
    });

    test('방어하면 이번 턴 피해가 반으로 줄고 다음 턴에는 풀린다', () {
      final b = engine(heavyEvery: 99)..start();
      final guarded = b.act(BattleAction.guard)[1] as HitEvent;
      expect(guarded.guarded, isTrue);
      expect(guarded.damage, 3);
      final next = b.act(BattleAction.attack)[1] as HitEvent;
      expect(next.guarded, isFalse);
      expect(next.damage, 6);
    });

    test('방어해도 최소 1은 받는다', () {
      final b = engine(h: const Combatant(maxHp: 100, atk: 1, def: 999, spd: 9))
        ..start();
      expect((b.act(BattleAction.guard)[1] as HitEvent).damage, 1);
    });

    test('포션은 최대 HP의 30%를 회복하고 최대치를 넘지 않는다', () {
      final b = engine(heavyEvery: 99)..start();
      b.heroHp = 50;
      final potion = b.act(BattleAction.potion)[0] as PotionEvent;
      expect(potion.healed, 30);
      expect(potion.hpAfter, 80);

      b.heroHp = 90;
      final capped = b.act(BattleAction.potion)[0] as PotionEvent;
      expect(capped.healed, 10);
    });

    test('포션은 전투당 2회뿐이다', () {
      final b = engine(heavyEvery: 99)..start();
      b.heroHp = 50;
      b.act(BattleAction.potion);
      b.heroHp = 50;
      b.act(BattleAction.potion);
      b.heroHp = 50;
      expect(b.potions, 0);
      expect(b.canUse(BattleAction.potion), isFalse);
    });

    test('HP가 가득하면 포션을 쓸 수 없다', () {
      final b = engine()..start();
      expect(b.canUse(BattleAction.potion), isFalse);
    });
  });

  group('몬스터 패턴', () {
    test('세 번째 턴마다 1.5배 강공격을 한다', () {
      final b = engine(e: const Combatant(maxHp: 999, atk: 10, def: 0, spd: 1))
        ..start();
      final heavies = [
        for (var i = 0; i < 6; i++)
          (b.act(BattleAction.attack)[1] as HitEvent).heavy,
      ];
      expect(heavies, [false, false, true, false, false, true]);
    });

    test('강공격 피해는 일반 공격보다 크다', () {
      final b = engine(e: const Combatant(maxHp: 999, atk: 10, def: 0, spd: 1))
        ..start();
      final hits = [
        for (var i = 0; i < 3; i++) b.act(BattleAction.attack)[1] as HitEvent,
      ];
      expect(hits[0].damage, 8);
      expect(hits[2].damage, 13);
    });
  });

  group('회피', () {
    test('민첩이 충분히 높으면 몬스터 공격을 피한다', () {
      final b = engine(
        h: const Combatant(maxHp: 100, atk: 10, def: 5, spd: 30),
        roll: 0.1,
      )..start();
      final events = b.act(BattleAction.attack);
      expect(events[1], isA<DodgeEvent>());
      expect(b.heroHp, 100);
    });

    test('몬스터도 플레이어 공격을 피한다', () {
      final b = engine(
        e: const Combatant(maxHp: 60, atk: 8, def: 2, spd: 30),
        roll: 0.1,
      )..start();
      final events = b.act(BattleAction.attack);
      expect(events[0], isA<DodgeEvent>());
      expect(b.enemyHp, 60);
    });
  });

  group('승패', () {
    test('적을 쓰러뜨리면 반격 없이 바로 승리한다', () {
      final b = engine(e: const Combatant(maxHp: 5, atk: 8, def: 0, spd: 1))
        ..start();
      final events = b.act(BattleAction.attack);
      expect(events, hasLength(1));
      expect(b.phase, BattlePhase.win);
      expect(b.enemyHp, 0);
      expect(b.heroHp, 100);
    });

    test('내 HP가 0이 되면 패배하고 음수가 되지 않는다', () {
      final b = engine(e: const Combatant(maxHp: 999, atk: 999, def: 0, spd: 1))
        ..start();
      b.act(BattleAction.attack);
      expect(b.phase, BattlePhase.lose);
      expect(b.heroHp, 0);
    });

    test('끝난 전투에는 행동할 수 없다', () {
      final b = engine(e: const Combatant(maxHp: 5, atk: 8, def: 0, spd: 1))
        ..start();
      b.act(BattleAction.attack);
      expect(() => b.act(BattleAction.attack), throwsStateError);
    });
  });

  test('같은 시드의 전체 전투는 똑같이 흘러가고 동시 사망이 없다', () {
    List<int> run(int seed) {
      final b = BattleEngine(
        hero: hero,
        enemy: const Combatant(maxHp: 90, atk: 12, def: 3, spd: 8),
        enemyHeavyEvery: 3,
        random: Random(seed),
      )..start();
      while (!b.over) {
        b.act(
          b.canUse(BattleAction.heavy)
              ? BattleAction.heavy
              : BattleAction.attack,
        );
      }
      expect(b.heroHp == 0 && b.enemyHp == 0, isFalse);
      return [b.turn, b.heroHp, b.enemyHp];
    }

    for (var seed = 0; seed < 300; seed++) {
      expect(run(seed), run(seed));
    }
  });
}
