import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/quiz_result.dart';
import 'package:study_quest/features/character/user_profile.dart';
import 'package:study_quest/features/growth/growth.dart';

UserProfile hero({
  int level = 1,
  int exp = 0,
  int gold = 0,
  int streak = 0,
  String? lastWin,
  Map<String, int> correct = const {},
}) => UserProfile.newHero('knight_m').copyWith(
  level: level,
  exp: exp,
  gold: gold,
  streak: streak,
  lastClearDate: lastWin,
  subjectCorrect: correct,
);

BattleAnswer answer({
  bool correct = true,
  bool heavy = false,
  QuizCategory category = QuizCategory.grammar,
}) => (
  quiz: QuizResult(
    qid: 'q',
    correct: correct,
    category: category,
    difficulty: heavy ? 3 : 1,
  ),
  heavy: heavy,
);

({UserProfile profile, BattleReward reward}) grant(
  UserProfile p, {
  List<BattleAnswer> answers = const [],
  bool won = true,
  int stageExp = 0,
  int stageGold = 0,
  String date = '2026-11-11',
}) => grantBattleReward(
  p,
  answers: answers,
  won: won,
  stageExp: stageExp,
  stageGold: stageGold,
  date: date,
);

void main() {
  group('EXP와 골드', () {
    test('정답은 10 EXP, 강공격 정답은 20 EXP, 오답은 0이다', () {
      final r = grant(
        hero(),
        answers: [
          answer(),
          answer(heavy: true),
          answer(correct: false),
          answer(correct: false, heavy: true),
        ],
      );
      expect(r.reward.quizExp, 30);
      expect(r.reward.correct, 2);
      expect(r.reward.asked, 4);
    });

    test('이기면 스테이지 EXP와 골드를 더 받는다', () {
      final r = grant(
        hero(gold: 5),
        answers: [answer()],
        stageExp: 25,
        stageGold: 40,
      );
      expect(r.reward.exp, 35);
      expect(r.reward.gold, 40);
      expect(r.profile.exp, 35);
      expect(r.profile.gold, 45);
    });

    test('지면 정답 EXP만 받고 스테이지 EXP와 골드는 없다', () {
      final r = grant(
        hero(gold: 5),
        answers: [answer(), answer(heavy: true)],
        won: false,
        stageExp: 25,
        stageGold: 40,
      );
      expect(r.reward.exp, 30);
      expect(r.reward.gold, 0);
      expect(r.profile.gold, 5);
    });
  });

  group('레벨업', () {
    test('필요 EXP에 정확히 닿으면 오르고 남은 EXP는 0이다', () {
      final r = grant(hero(exp: 90), answers: [answer()]);
      expect(r.profile.level, 2);
      expect(r.profile.exp, 0);
      expect(r.profile.statPoints, 3);
      expect(r.reward.leveledUp, isTrue);
    });

    test('1 모자라면 오르지 않는다', () {
      final r = grant(hero(exp: 89), answers: [answer()]);
      expect(r.profile.level, 1);
      expect(r.profile.exp, 99);
      expect(r.reward.leveledUp, isFalse);
    });

    test('한 번에 2레벨이 오르면 포인트도 두 번 받는다', () {
      final r = grant(hero(exp: 90), stageExp: 210);
      expect(r.profile.level, 3);
      expect(r.profile.exp, 0);
      expect(r.reward.fromLevel, 1);
      expect(r.reward.toLevel, 3);
      expect(r.reward.statPoints, 6);
    });
  });

  group('과목 보너스', () {
    test('같은 과목 정답 20개마다 해당 스탯이 1 오른다', () {
      final r = grant(hero(correct: {'grammar': 19}), answers: [answer()]);
      expect(r.reward.bonus.atk, 1);
      expect(r.profile.stats.atk, 11);
      expect(r.profile.subjectCorrect['grammar'], 20);
    });

    test('20개에 못 미치면 누적만 된다', () {
      final r = grant(hero(correct: {'grammar': 10}), answers: [answer()]);
      expect(r.reward.bonus.atk, 0);
      expect(r.profile.subjectCorrect['grammar'], 11);
    });

    test('오답은 누적하지 않는다', () {
      final r = grant(hero(), answers: [answer(correct: false)]);
      expect(r.profile.subjectCorrect['grammar'] ?? 0, 0);
    });

    test('어휘는 체력, 정보처리기사는 방어력으로 간다', () {
      final r = grant(
        hero(correct: {'vocab': 39, 'engineer': 19}),
        answers: [
          answer(category: QuizCategory.vocab),
          answer(category: QuizCategory.engineer),
        ],
      );
      expect(r.reward.bonus.hp, 1);
      expect(r.reward.bonus.def, 1);
      expect(r.reward.bonus.atk, 0);
    });

    test('과목별 보너스는 +10에서 멈춘다', () {
      final r = grant(
        hero(correct: {'grammar': 199}),
        answers: [answer(), answer()],
      );
      expect(r.reward.bonus.atk, 1);
      final capped = grant(
        hero(correct: {'grammar': 219}),
        answers: [answer()],
      );
      expect(capped.reward.bonus.atk, 0);
      expect(capped.profile.subjectCorrect['grammar'], 220);
    });

    test('지더라도 맞힌 문제는 과목 정답으로 쌓인다', () {
      final r = grant(
        hero(correct: {'grammar': 19}),
        answers: [answer()],
        won: false,
      );
      expect(r.reward.bonus.atk, 1);
    });
  });

  group('출석', () {
    test('첫 승리가 출석 1일이다', () {
      final r = grant(hero());
      expect(r.profile.streak, 1);
      expect(r.profile.lastClearDate, '2026-11-11');
    });

    test('다음 날 이기면 이어지고, 달이 바뀌어도 이어진다', () {
      expect(grant(hero(streak: 1, lastWin: '2026-11-10')).profile.streak, 2);
      expect(
        grant(
          hero(streak: 1, lastWin: '2026-11-30'),
          date: '2026-12-01',
        ).profile.streak,
        2,
      );
    });

    test('같은 날 두 번째 승리는 출석을 늘리지 않는다', () {
      final r = grant(hero(streak: 3, lastWin: '2026-11-11'));
      expect(r.profile.streak, 3);
      expect(r.reward.bonus.spd, 0);
    });

    test('하루 비면 1일부터 다시 센다', () {
      expect(grant(hero(streak: 5, lastWin: '2026-11-09')).profile.streak, 1);
    });

    test('패배는 출석이 아니다', () {
      final r = grant(hero(streak: 2, lastWin: '2026-11-10'), won: false);
      expect(r.profile.streak, 2);
      expect(r.profile.lastClearDate, '2026-11-10');
    });

    test('7일째에 민첩이 1 오르고 6일째와 8일째에는 오르지 않는다', () {
      expect(grant(hero(streak: 6, lastWin: '2026-11-10')).reward.bonus.spd, 1);
      expect(grant(hero(streak: 5, lastWin: '2026-11-10')).reward.bonus.spd, 0);
      expect(grant(hero(streak: 7, lastWin: '2026-11-10')).reward.bonus.spd, 0);
      expect(
        grant(hero(streak: 13, lastWin: '2026-11-10')).reward.bonus.spd,
        1,
      );
    });

    test('지난 날짜의 전투는 출석을 되돌리지 않는다', () {
      final r = grant(
        hero(streak: 4, lastWin: '2026-11-11'),
        date: '2026-11-10',
      );
      expect(r.profile.streak, 4);
      expect(r.profile.lastClearDate, '2026-11-11');
    });
  });

  group('스탯 분배', () {
    test('포인트 1개는 체력 +10, 공격력 +2, 방어력 +2, 민첩 +1이다', () {
      final p = hero().copyWith(statPoints: 4);
      final next = allocateStats(p, const Stats(hp: 1, atk: 1, def: 1, spd: 1));
      expect(next.stats.hp, 110);
      expect(next.stats.atk, 12);
      expect(next.stats.def, 7);
      expect(next.stats.spd, 6);
      expect(next.statPoints, 0);
    });

    test('한 스탯에 여러 포인트를 쓸 수 있다', () {
      final p = hero().copyWith(statPoints: 3);
      final next = allocateStats(p, const Stats(hp: 0, atk: 3, def: 0, spd: 0));
      expect(next.stats.atk, 16);
      expect(next.statPoints, 0);
    });

    test('가진 포인트보다 많이 쓰거나 음수를 쓰면 거부한다', () {
      final p = hero().copyWith(statPoints: 1);
      expect(
        () => allocateStats(p, const Stats(hp: 1, atk: 1, def: 0, spd: 0)),
        throwsArgumentError,
      );
      expect(
        () => allocateStats(p, const Stats(hp: -1, atk: 2, def: 0, spd: 0)),
        throwsArgumentError,
      );
    });

    test('스탯 증가량을 미리 볼 수 있다', () {
      expect(statGain(const Stats(hp: 2, atk: 1, def: 0, spd: 3)).values, [
        20,
        2,
        0,
        3,
      ]);
    });
  });

  test('보상은 전투 기록에 저장했다가 그대로 읽는다', () {
    final r = grant(
      hero(exp: 90, correct: {'grammar': 19}),
      answers: [answer(), answer(heavy: true, correct: false)],
      stageExp: 10,
      stageGold: 30,
    ).reward;
    final back = BattleReward.fromMap(r.toMap());
    expect(back.exp, r.exp);
    expect(back.quizExp, 10);
    expect(back.gold, 30);
    expect(back.toLevel, 2);
    expect(back.bonus.atk, 1);
    expect(back.streak, 1);
    expect(back.correct, 1);
    expect(back.asked, 2);
  });

  group('사용자 문서', () {
    test('이름과 온보딩 상태를 저장하고 읽는다', () {
      final p = UserProfile.newHero('mage_f', name: '준서');
      expect(p.name, '준서');
      expect(p.onboarded, isFalse);
      final back = UserProfile.fromMap(p.toMap());
      expect(back.name, '준서');
      expect(back.onboarded, isFalse);
      expect(back.copyWith(onboarded: true).onboarded, isTrue);
    });

    test('v2 이전 문서는 이름이 비어 있고 온보딩을 마친 것으로 본다', () {
      final old = UserProfile.newHero('azure').toMap()
        ..remove('name')
        ..remove('onboarded')
        ..remove('subjectCorrect')
        ..remove('streak')
        ..remove('lastClearDate');
      final p = UserProfile.fromMap(old);
      expect(p.name, '');
      expect(p.onboarded, isTrue);
      expect(p.streak, 0);
      expect(p.subjectCorrect, isEmpty);
    });
  });
}
