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
}) => UserProfile.newHero('knight_m').copyWith(
  level: level,
  exp: exp,
  gold: gold,
  streak: streak,
  lastClearDate: lastWin,
);

BattleAnswer answer({
  bool correct = true,
  String? skill,
  QuizCategory category = QuizCategory.grammar,
  bool explained = false,
}) => (
  quiz: QuizResult(
    qid: 'q',
    correct: correct,
    category: category,
    difficulty: skill == null ? 1 : 3,
    explained: explained,
  ),
  skillId: skill,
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
    test('정답은 10 EXP, 기술 정답은 20 EXP, 오답은 0이다', () {
      final r = grant(
        hero(),
        answers: [
          answer(),
          answer(skill: 'knight-1'),
          answer(correct: false),
          answer(correct: false, skill: 'knight-1'),
        ],
      );
      expect(r.reward.quizExp, 30);
      expect(r.reward.correct, 2);
      expect(r.reward.asked, 4);
    });

    test('정답 뒤 해설을 열면 5 EXP를 더 받는다', () {
      final r = grant(
        hero(),
        answers: [
          answer(explained: true),
          answer(skill: 'knight-1', explained: true),
          answer(),
        ],
      );
      expect(r.reward.quizExp, 10 + 5 + 20 + 5 + 10);
      expect(r.reward.correct, 3);
    });

    test('해설 확인은 정답에만 보너스가 붙는다', () {
      final r = grant(
        hero(),
        answers: [answer(correct: false, explained: true)],
      );
      expect(r.reward.quizExp, 0);
    });

    test('해설을 열었는지는 전투 기록에 남고, 열지 않은 답의 기록은 예전과 같다', () {
      expect(answer(explained: true).quiz.toMap()['explained'], isTrue);
      expect(answer().quiz.toMap().containsKey('explained'), isFalse);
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
        answers: [
          answer(),
          answer(skill: 'knight-1'),
        ],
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
      expect(r.profile.skillPoints, 1);
      expect(r.reward.skillPoints, 1);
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
      expect(r.reward.skillPoints, 2);
    });

    test('배울 기술이 남지 않으면 기술 포인트를 더 주지 않는다', () {
      final allKnown = hero(exp: 90)
          .copyWith(skills: [for (var i = 1; i <= 6; i++) 'knight-$i']);
      expect(grant(allKnown, answers: [answer()]).reward.skillPoints, 0);
      final oneLeft = hero(exp: 90).copyWith(
        skills: [for (var i = 1; i <= 5; i++) 'knight-$i'],
        skillPoints: 1,
      );
      expect(grant(oneLeft, answers: [answer()]).profile.skillPoints, 1);
    });

    test('레벨이 오르지 않으면 기술 포인트도 없다', () {
      final r = grant(hero(exp: 10), answers: [answer()]);
      expect(r.profile.skillPoints, 0);
      expect(r.reward.skillPoints, 0);
    });

    test('예전 전투 기록의 보상에는 기술 포인트가 없어 0으로 읽는다', () {
      final map = grant(hero(exp: 90), answers: [answer()]).reward.toMap()
        ..remove('skillPoints');
      expect(BattleReward.fromMap(map).skillPoints, 0);
    });
  });

  group('과목 스탯 없음 (v4)', () {
    test('어느 과목을 많이 맞혀도 스탯은 오르지 않는다', () {
      final r = grant(
        hero(),
        answers: [
          for (var i = 0; i < 25; i++) answer(),
          for (var i = 0; i < 25; i++) answer(category: QuizCategory.vocab),
          for (var i = 0; i < 25; i++) answer(category: QuizCategory.engineer),
        ],
      );
      expect(r.reward.bonus.hp, 0);
      expect(r.reward.bonus.atk, 0);
      expect(r.reward.bonus.def, 0);
      expect(
        r.profile.stats.toMap(),
        UserProfile.newHero('knight_m').stats.toMap(),
      );
    });

    test('예전 문서의 과목 정답 기록은 읽을 때 무시하고 다시 저장하지 않는다', () {
      final old = UserProfile.newHero('knight_m').toMap()
        ..['subjectCorrect'] = {'grammar': 19};
      final p = UserProfile.fromMap(old);
      expect(p.toMap().containsKey('subjectCorrect'), isFalse);
      expect(grant(p, answers: [answer()]).reward.bonus.atk, 0);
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
      hero(exp: 90),
      answers: [
        answer(),
        answer(skill: 'knight-1', correct: false),
      ],
      stageExp: 10,
      stageGold: 30,
    ).reward;
    final back = BattleReward.fromMap(r.toMap());
    expect(back.exp, r.exp);
    expect(back.quizExp, 10);
    expect(back.gold, 30);
    expect(back.toLevel, 2);
    expect(back.bonus.atk, 0);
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
        ..remove('streak')
        ..remove('lastClearDate');
      final p = UserProfile.fromMap(old);
      expect(p.name, '');
      expect(p.onboarded, isTrue);
      expect(p.streak, 0);
    });
  });
}
