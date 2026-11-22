import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/quiz_result.dart';
import 'package:study_quest/features/battle/battle_engine.dart';
import 'package:study_quest/features/battle/skills.dart';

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

QuizResult answer({
  bool correct = true,
  String qid = 'q',
  int difficulty = 1,
}) => QuizResult(
  qid: qid,
  correct: correct,
  category: QuizCategory.grammar,
  difficulty: difficulty,
);

final right = answer();
final wrong = answer(correct: false);

const hero = Combatant(maxHp: 100, atk: 10, def: 5, spd: 5);
const enemy = Combatant(maxHp: 60, atk: 8, def: 2, spd: 3);

/// A monster that hits for 1 and never falls, for long fights.
const wall = Combatant(maxHp: 999, atk: 1, def: 0, spd: 1);

Skill sk(String id) => skillById(id)!;

/// What [hero] deals to [enemy] at a multiplier, with the spread fixed at 1.0.
int heroDamage(double power) => (hero.atk * power - enemy.def * 0.5).round();

/// The monster's plain blow on [hero] (8 − 2.5 → 6), cut by a guard [factor].
int guardedBlow(double factor) => (6 * factor).round().clamp(1, 6);

// 0.5 lands the spread exactly on 1.0 and fails any dodge below 50%.
BattleEngine engine({
  Combatant h = hero,
  Combatant e = enemy,
  int heavyEvery = 3,
  double roll = 0.5,
  List<String> skills = const ['knight-1'],
}) => BattleEngine(
  hero: h,
  enemy: e,
  enemyHeavyEvery: heavyEvery,
  random: FixedRandom(roll),
  skills: [for (final id in skills) sk(id)],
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
      final events = b.act(BattleAction.attack, quiz: right);
      final hit = events[0] as HitEvent;
      expect(hit.byHero, isTrue);
      expect(hit.damage, 9);
      expect(hit.skill, isNull);
      expect(b.enemyHp, 51);
      expect((events[1] as HitEvent).byHero, isFalse);
      expect(b.heroHp, 100 - 6);
      expect(b.turn, 1);
    });

    test('기술을 쓰면 그 기술의 쿨타임 동안 쓸 수 없고 그다음에 다시 쓸 수 있다', () {
      final b = engine(e: wall)..start();
      final strike = sk('knight-1');
      b.act(BattleAction.skill, quiz: right, skill: strike);
      for (final left in [2, 1]) {
        expect(b.cooldownOf(strike), left);
        expect(b.canUseSkill(strike), isFalse);
        expect(b.canUse(BattleAction.skill), isFalse);
        expect(
          () => b.act(BattleAction.skill, quiz: right, skill: strike),
          throwsStateError,
        );
        b.act(BattleAction.attack, quiz: right);
      }
      expect(b.canUseSkill(strike), isTrue);
    });

    test('다른 기술을 쓰는 동안에도 쿨타임은 줄어든다', () {
      final b = engine(e: wall, skills: ['knight-1', 'knight-3'])..start();
      b.act(BattleAction.skill, quiz: right, skill: sk('knight-3'));
      b.act(BattleAction.skill, quiz: right, skill: sk('knight-1'));
      expect(b.cooldownOf(sk('knight-3')), 2);
      expect(b.cooldownOf(sk('knight-1')), 2);
      expect(b.canUse(BattleAction.skill), isFalse);
    });

    test('배우지 않은 기술은 쓸 수 없다', () {
      final b = engine()..start();
      expect(b.canUseSkill(sk('knight-3')), isFalse);
      expect(
        () => b.act(BattleAction.skill, quiz: right, skill: sk('knight-3')),
        throwsStateError,
      );
      expect(engine(skills: const []).canUse(BattleAction.skill), isFalse);
    });

    test('방어하면 이번 턴 피해가 반으로 줄고 다음 턴에는 풀린다', () {
      final b = engine(heavyEvery: 99)..start();
      final guarded = b.act(BattleAction.guard)[1] as HitEvent;
      expect(guarded.guarded, isTrue);
      expect(guarded.damage, 3);
      final next = b.act(BattleAction.attack, quiz: right)[1] as HitEvent;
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

      final c = engine(heavyEvery: 99)..start();
      c.heroHp = 90;
      final capped = c.act(BattleAction.potion)[0] as PotionEvent;
      expect(capped.healed, 10);
    });

    test('포션은 전투당 1회뿐이다', () {
      final b = engine(heavyEvery: 99)..start();
      b.heroHp = 50;
      b.act(BattleAction.potion);
      b.heroHp = 50;
      expect(b.potions, 0);
      expect(b.canUse(BattleAction.potion), isFalse);
      expect(() => b.act(BattleAction.potion), throwsStateError);
    });

    test('HP가 가득하면 포션을 쓸 수 없다', () {
      final b = engine()..start();
      expect(b.canUse(BattleAction.potion), isFalse);
    });
  });

  group('퀴즈', () {
    test('공격과 기술은 퀴즈 결과가 있어야 하고, 기술은 무엇을 쓸지 정해야 한다', () {
      final b = engine()..start();
      expect(() => b.act(BattleAction.attack), throwsArgumentError);
      expect(
        () => b.act(BattleAction.skill, skill: sk('knight-1')),
        throwsArgumentError,
      );
      expect(() => b.act(BattleAction.skill, quiz: right), throwsArgumentError);
      expect(b.turn, 0);
    });

    test('기술 정답은 기술 배율만큼 피해를 준다', () {
      final b = engine()..start();
      final hit =
          b.act(BattleAction.skill, quiz: right, skill: sk('knight-1'))[0]
              as HitEvent;
      expect(hit.damage, heroDamage(sk('knight-1').power));
      expect(hit.skill?.id, 'knight-1');
    });

    test('오답이면 피해 0, 몬스터 턴으로 넘어간다', () {
      final b = engine()..start();
      final events = b.act(BattleAction.attack, quiz: wrong);
      final miss = events[0] as MissEvent;
      expect(miss.skill, isNull);
      expect(b.enemyHp, enemy.maxHp);
      expect((events[1] as HitEvent).byHero, isFalse);
      expect(b.phase, BattlePhase.playerTurn);
      expect(b.turn, 1);
    });

    test('기술 오답은 피해와 효과 없이 쿨타임만 시작된다', () {
      final b = engine(skills: ['knight-4'])..start();
      final bleed = sk('knight-4');
      final events = b.act(BattleAction.skill, quiz: wrong, skill: bleed);
      expect((events[0] as MissEvent).skill, bleed);
      expect(events.whereType<BuffEvent>(), isEmpty);
      expect(b.cooldownOf(bleed), bleed.cooldown);
      expect(b.enemyHp, enemy.maxHp);
      final next = b.act(BattleAction.attack, quiz: right);
      expect(next.whereType<BleedEvent>(), isEmpty);
    });

    test('푼 문제를 순서대로 기록하고 방어·포션은 기록하지 않는다', () {
      final b = engine(e: wall)..start();
      b.act(BattleAction.attack, quiz: answer(qid: 'a'));
      b.act(BattleAction.guard);
      b.act(
        BattleAction.skill,
        quiz: answer(qid: 'b', correct: false),
        skill: sk('knight-1'),
      );
      b.heroHp = 50;
      b.act(BattleAction.potion);
      expect([for (final a in b.answers) a.quiz.qid], ['a', 'b']);
      expect([for (final a in b.answers) a.skillId], [null, 'knight-1']);
      expect([for (final a in b.answers) a.quiz.correct], [true, false]);
    });

    test('같은 문제를 다시 내지 않도록 낸 문제 id를 알려준다', () {
      final b = engine(e: wall)..start();
      b.act(BattleAction.attack, quiz: answer(qid: 'a'));
      b.act(BattleAction.attack, quiz: answer(qid: 'b', correct: false));
      expect(b.asked, {'a', 'b'});
    });
  });

  group('기술 효과', () {
    test('방어 상승은 정해진 턴 동안 몬스터 공격 피해를 줄인다', () {
      final b = engine(heavyEvery: 99, skills: ['knight-2'])..start();
      final events = b.act(
        BattleAction.skill,
        quiz: right,
        skill: sk('knight-2'),
      );
      expect(events.whereType<BuffEvent>().single.skill.id, 'knight-2');
      final guard = sk('knight-2');
      expect(guard.turns, 2);
      final first = events.last as HitEvent;
      expect(first.guarded, isTrue);
      expect(first.damage, guardedBlow(guard.amount));
      final second = b.act(BattleAction.attack, quiz: right).last as HitEvent;
      expect(second.damage, guardedBlow(guard.amount));
      final third = b.act(BattleAction.attack, quiz: right).last as HitEvent;
      expect(third.guarded, isFalse);
      expect(third.damage, 6);
    });

    test('출혈은 정해진 몬스터 턴마다 공격력 비율만큼 피해를 준다', () {
      final b = engine(heavyEvery: 99, skills: ['knight-4'])..start();
      final events = b.act(
        BattleAction.skill,
        quiz: right,
        skill: sk('knight-4'),
      );
      final skill = sk('knight-4');
      expect(skill.turns, 3);
      final hit = heroDamage(skill.power);
      final bleed = (hero.atk * skill.amount).round();
      expect((events[0] as HitEvent).damage, hit);
      expect(events.whereType<BuffEvent>(), hasLength(1));
      // The monster bleeds before it acts.
      expect(events.whereType<BleedEvent>().single.damage, bleed);
      expect(b.enemyHp, 60 - hit - bleed);
      b.act(BattleAction.guard);
      b.act(BattleAction.guard);
      expect(b.enemyHp, 60 - hit - 3 * bleed);
      expect(b.act(BattleAction.guard).whereType<BleedEvent>(), isEmpty);
    });

    test('출혈로 쓰러지면 몬스터는 공격하지 못하고 승리한다', () {
      final b = engine(
        e: Combatant(
          maxHp:
              heroDamage(sk('knight-4').power) +
              (hero.atk * sk('knight-4').amount).round(),
          atk: 8,
          def: 2,
          spd: 3,
        ),
        skills: ['knight-4'],
      )..start();
      final events = b.act(
        BattleAction.skill,
        quiz: right,
        skill: sk('knight-4'),
      );
      expect(events.last, isA<BleedEvent>());
      expect(b.phase, BattlePhase.win);
      expect(b.heroHp, 100);
    });

    test('회복은 맞히면 최대 HP 비율만큼 회복하고 최대치를 넘지 않는다', () {
      final b = engine(heavyEvery: 99, skills: ['knight-6'])..start();
      b.heroHp = 50;
      final events = b.act(
        BattleAction.skill,
        quiz: right,
        skill: sk('knight-6'),
      );
      final heal = events.whereType<HealEvent>().single;
      final healed = (hero.maxHp * sk('knight-6').amount).round();
      expect(heal.healed, healed);
      expect(heal.hpAfter, 50 + healed);
      expect(b.heroHp, 50 + healed - 6);

      final full = engine(skills: ['knight-6'])..start();
      final none = full.act(
        BattleAction.skill,
        quiz: right,
        skill: sk('knight-6'),
      );
      expect(none.whereType<HealEvent>(), isEmpty);
    });

    test('방어 행동과 방어 상승이 겹치면 더 큰 감소 하나만 적용된다', () {
      final b = engine(heavyEvery: 99, skills: ['knight-2'])..start();
      b.act(BattleAction.skill, quiz: right, skill: sk('knight-2'));
      final both = b.act(BattleAction.guard).last as HitEvent;
      final best = sk('knight-2').amount < 0.5 ? sk('knight-2').amount : 0.5;
      expect(both.damage, guardedBlow(best));
    });

    test('기술 한 방에 쓰러지면 출혈은 붙지 않고 바로 승리한다', () {
      final b = engine(
        e: const Combatant(maxHp: 1, atk: 8, def: 2, spd: 3),
        skills: ['knight-4'],
      )..start();
      final events = b.act(
        BattleAction.skill,
        quiz: right,
        skill: sk('knight-4'),
      );
      expect(events, hasLength(1));
      expect(b.phase, BattlePhase.win);
    });

    test('몬스터가 피해도 방어 상승은 적용되고 출혈은 붙지 않는다', () {
      const fast = Combatant(maxHp: 60, atk: 8, def: 2, spd: 30);
      final g = engine(e: fast, roll: 0.1, skills: ['knight-2'])..start();
      final ge = g.act(BattleAction.skill, quiz: right, skill: sk('knight-2'));
      expect(ge.first, isA<DodgeEvent>());
      expect(ge.whereType<BuffEvent>(), hasLength(1));

      final c = engine(e: fast, roll: 0.1, skills: ['knight-4'])..start();
      final ce = c.act(BattleAction.skill, quiz: right, skill: sk('knight-4'));
      expect(ce.whereType<BuffEvent>(), isEmpty);
      expect(ce.whereType<BleedEvent>(), isEmpty);
    });
  });

  group('몬스터 패턴', () {
    test('세 번째 턴마다 1.5배 강공격을 한다', () {
      final b = engine(e: const Combatant(maxHp: 999, atk: 10, def: 0, spd: 1))
        ..start();
      final heavies = [
        for (var i = 0; i < 6; i++)
          (b.act(BattleAction.attack, quiz: right)[1] as HitEvent).heavy,
      ];
      expect(heavies, [false, false, true, false, false, true]);
    });

    test('강공격 피해는 일반 공격보다 크다', () {
      final b = engine(e: const Combatant(maxHp: 999, atk: 10, def: 0, spd: 1))
        ..start();
      final hits = [
        for (var i = 0; i < 3; i++)
          b.act(BattleAction.attack, quiz: right)[1] as HitEvent,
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
      final events = b.act(BattleAction.attack, quiz: right);
      expect(events[1], isA<DodgeEvent>());
      expect(b.heroHp, 100);
    });

    test('몬스터도 플레이어 공격을 피한다', () {
      final b = engine(
        e: const Combatant(maxHp: 60, atk: 8, def: 2, spd: 30),
        roll: 0.1,
      )..start();
      final events = b.act(BattleAction.attack, quiz: right);
      expect(events[0], isA<DodgeEvent>());
      expect(b.enemyHp, 60);
    });
  });

  group('승패', () {
    test('적을 쓰러뜨리면 반격 없이 바로 승리한다', () {
      final b = engine(e: const Combatant(maxHp: 5, atk: 8, def: 0, spd: 1))
        ..start();
      final events = b.act(BattleAction.attack, quiz: right);
      expect(events, hasLength(1));
      expect(b.phase, BattlePhase.win);
      expect(b.enemyHp, 0);
      expect(b.heroHp, 100);
    });

    test('내 HP가 0이 되면 패배하고 음수가 되지 않는다', () {
      final b = engine(e: const Combatant(maxHp: 999, atk: 999, def: 0, spd: 1))
        ..start();
      b.act(BattleAction.attack, quiz: right);
      expect(b.phase, BattlePhase.lose);
      expect(b.heroHp, 0);
    });

    test('끝난 전투에는 행동할 수 없다', () {
      final b = engine(e: const Combatant(maxHp: 5, atk: 8, def: 0, spd: 1))
        ..start();
      b.act(BattleAction.attack, quiz: right);
      expect(() => b.act(BattleAction.attack, quiz: right), throwsStateError);
    });
  });

  test('같은 시드의 전체 전투는 똑같이 흘러가고 동시 사망이 없다', () {
    List<int> run(int seed) {
      final skills = [sk('knight-1'), sk('knight-4')];
      final b = BattleEngine(
        hero: hero,
        enemy: const Combatant(maxHp: 90, atk: 12, def: 3, spd: 8),
        enemyHeavyEvery: 3,
        random: Random(seed),
        skills: skills,
      )..start();
      while (!b.over) {
        final ready = skills.where(b.canUseSkill).firstOrNull;
        b.act(
          ready == null ? BattleAction.attack : BattleAction.skill,
          quiz: answer(correct: b.turn % 3 != 0),
          skill: ready,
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
