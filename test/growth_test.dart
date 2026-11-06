import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/features/character/growth.dart';
import 'package:study_quest/features/character/user_profile.dart';

UserProfile hero({
  int level = 1,
  int exp = 0,
  int energy = 0,
  int streak = 0,
  String? lastClear,
  Map<String, int> correct = const {},
}) => UserProfile.newHero('azure').copyWith(
  level: level,
  exp: exp,
  energy: energy,
  streak: streak,
  lastClearDate: lastClear,
  subjectCorrect: correct,
);

({UserProfile profile, QuestReward reward}) grant(
  UserProfile p, {
  int score = 6,
  bool? cleared,
  Map<Subject, int> bySubject = const {},
  String date = '2026-11-06',
}) => grantQuestReward(
  p,
  score: score,
  cleared: cleared ?? score >= 6,
  correctBySubject: bySubject,
  date: date,
);

void main() {
  group('EXP와 에너지', () {
    test('클리어하면 정답 수 EXP와 에너지 10을 받는다', () {
      final r = grant(hero(), score: 7);
      expect(r.reward.exp, 70);
      expect(r.reward.energy, 10);
      expect(r.profile.exp, 70);
      expect(r.profile.energy, 10);
    });

    test('클리어하지 못해도 EXP는 받지만 에너지는 없다', () {
      final r = grant(hero(), score: 5);
      expect(r.reward.exp, 50);
      expect(r.reward.energy, 0);
      expect(r.profile.energy, 0);
    });

    test('에너지는 100을 넘지 않고 실제로 오른 만큼만 기록한다', () {
      final r = grant(hero(energy: 95));
      expect(r.profile.energy, 100);
      expect(r.reward.energy, 5);
    });

    test('에너지가 가득 차 있으면 0이다', () {
      expect(grant(hero(energy: 100)).reward.energy, 0);
    });
  });

  group('레벨업', () {
    test('필요 EXP에 정확히 닿으면 오르고 남은 EXP는 0이다', () {
      final r = grant(hero(exp: 40));
      expect(r.profile.level, 2);
      expect(r.profile.exp, 0);
      expect(r.profile.statPoints, 3);
      expect(r.reward.leveledUp, isTrue);
    });

    test('1 모자라면 오르지 않는다', () {
      final r = grant(hero(exp: 39));
      expect(r.profile.level, 1);
      expect(r.profile.exp, 99);
      expect(r.reward.leveledUp, isFalse);
    });

    test('한 번에 2레벨이 오르면 포인트도 두 번 받는다', () {
      final r = grant(hero(exp: 290), score: 10);
      expect(r.profile.level, 3);
      expect(r.profile.exp, 90);
      expect(r.profile.statPoints, 6);
      expect(r.reward.fromLevel, 1);
      expect(r.reward.toLevel, 3);
      expect(r.reward.statPoints, 6);
    });
  });

  group('과목 보너스', () {
    test('누적 5개를 넘을 때마다 해당 스탯이 1 오른다', () {
      final r = grant(
        hero(correct: {'grammar': 4}),
        bySubject: {Subject.grammar: 1},
      );
      expect(r.reward.bonus.atk, 1);
      expect(r.profile.stats.atk, 11);
      expect(r.profile.subjectCorrect['grammar'], 5);
    });

    test('5개에 못 미치면 누적만 된다', () {
      final r = grant(hero(), bySubject: {Subject.grammar: 4});
      expect(r.reward.bonus.atk, 0);
      expect(r.profile.subjectCorrect['grammar'], 4);
    });

    test('한 번에 두 구간을 넘으면 2 오른다', () {
      final r = grant(
        hero(correct: {'engineer': 3}),
        bySubject: {Subject.engineer: 7},
      );
      expect(r.reward.bonus.def, 2);
      expect(r.profile.stats.def, 7);
    });

    test('어휘는 체력, 정보처리기사는 방어력으로 간다', () {
      final r = grant(
        hero(),
        bySubject: {Subject.vocab: 5, Subject.engineer: 5},
      );
      expect(r.reward.bonus.hp, 1);
      expect(r.reward.bonus.def, 1);
      expect(r.reward.bonus.atk, 0);
      expect(r.profile.stats.hp, 101);
    });

    test('클리어하지 못해도 과목 정답은 쌓인다', () {
      final r = grant(hero(), score: 5, bySubject: {Subject.grammar: 5});
      expect(r.reward.bonus.atk, 1);
    });
  });

  group('연속 출석', () {
    test('첫 클리어는 1일이다', () {
      expect(grant(hero()).profile.streak, 1);
    });

    test('다음 날 클리어하면 이어진다', () {
      final r = grant(hero(streak: 1, lastClear: '2026-11-05'));
      expect(r.profile.streak, 2);
      expect(r.profile.lastClearDate, '2026-11-06');
    });

    test('달이 바뀌어도 이어진다', () {
      final r = grant(
        hero(streak: 1, lastClear: '2026-11-30'),
        date: '2026-12-01',
      );
      expect(r.profile.streak, 2);
    });

    test('하루 비면 1일부터 다시 시작한다', () {
      final r = grant(hero(streak: 5, lastClear: '2026-11-04'));
      expect(r.profile.streak, 1);
    });

    test('3일째에 민첩이 1 오른다', () {
      final r = grant(hero(streak: 2, lastClear: '2026-11-05'));
      expect(r.reward.bonus.spd, 1);
      expect(r.profile.stats.spd, 6);
    });

    test('2일째와 4일째에는 오르지 않는다', () {
      expect(
        grant(hero(streak: 1, lastClear: '2026-11-05')).reward.bonus.spd,
        0,
      );
      expect(
        grant(hero(streak: 3, lastClear: '2026-11-05')).reward.bonus.spd,
        0,
      );
    });

    test('클리어하지 못하면 스트릭이 그대로다', () {
      final r = grant(hero(streak: 2, lastClear: '2026-11-05'), score: 5);
      expect(r.profile.streak, 2);
      expect(r.profile.lastClearDate, '2026-11-05');
    });

    test('같은 날 다시 지급되어도 늘지 않는다', () {
      final r = grant(hero(streak: 2, lastClear: '2026-11-06'));
      expect(r.profile.streak, 2);
      expect(r.reward.bonus.spd, 0);
    });

    test('지난 날짜의 퀘스트는 스트릭을 되돌리지 않는다', () {
      for (final streak in [1, 4]) {
        final r = grant(
          hero(streak: streak, lastClear: '2026-11-06'),
          date: '2026-11-05',
        );
        expect(r.profile.streak, streak);
        expect(r.profile.lastClearDate, '2026-11-06');
      }
    });

    test('화면에는 끊긴 스트릭을 0으로 보여준다', () {
      final today = DateTime.utc(2026, 11, 6);
      expect(hero(streak: 3, lastClear: '2026-11-06').streakOn(today), 3);
      expect(hero(streak: 3, lastClear: '2026-11-05').streakOn(today), 3);
      expect(hero(streak: 3, lastClear: '2026-11-04').streakOn(today), 0);
      expect(hero().streakOn(today), 0);
    });
  });

  group('스탯 분배', () {
    const nothing = Stats(hp: 0, atk: 0, def: 0, spd: 0);

    test('고른 만큼 스탯이 오르고 포인트가 줄어든다', () {
      final p = hero().copyWith(statPoints: 3);
      final next = allocateStats(p, const Stats(hp: 1, atk: 2, def: 0, spd: 0));
      expect(next.stats.hp, 101);
      expect(next.stats.atk, 12);
      expect(next.statPoints, 0);
    });

    test('가진 포인트보다 많이 쓰면 거부한다', () {
      final p = hero().copyWith(statPoints: 1);
      expect(
        () => allocateStats(p, const Stats(hp: 1, atk: 1, def: 0, spd: 0)),
        throwsArgumentError,
      );
    });

    test('음수로 다른 스탯을 늘리는 것을 거부한다', () {
      final p = hero().copyWith(statPoints: 1);
      expect(
        () => allocateStats(p, const Stats(hp: -5, atk: 6, def: 0, spd: 0)),
        throwsArgumentError,
      );
    });

    test('아무것도 고르지 않으면 그대로다', () {
      final p = hero().copyWith(statPoints: 2);
      expect(allocateStats(p, nothing).statPoints, 2);
    });
  });

  test('보상은 저장했다가 그대로 읽을 수 있다', () {
    final r = grant(
      hero(exp: 290, energy: 95),
      score: 10,
      bySubject: {Subject.grammar: 5},
    ).reward;
    final back = QuestReward.fromMap(r.toMap());
    expect(back.exp, 100);
    expect(back.energy, 5);
    expect(back.toLevel, 3);
    expect(back.bonus.atk, 1);
    expect(back.streak, 1);
  });

  test('예전 사용자 문서도 읽을 수 있다', () {
    final old = UserProfile.newHero('azure').toMap()
      ..remove('subjectCorrect')
      ..remove('streak')
      ..remove('lastClearDate');
    final p = UserProfile.fromMap(old);
    expect(p.streak, 0);
    expect(p.lastClearDate, isNull);
    expect(p.subjectCorrect, isEmpty);
  });
}
