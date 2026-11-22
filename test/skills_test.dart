import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/features/battle/skills.dart';
import 'package:study_quest/features/character/user_profile.dart';

UserProfile hero({String look = 'knight_m', int level = 1, int points = 0}) =>
    UserProfile.newHero(look).copyWith(level: level, skillPoints: points);

void main() {
  group('기술 목록', () {
    test('직업마다 기술 6개, id는 직업-번호, 습득 레벨은 1부터 오름차순이다', () {
      for (final job in heroJobs) {
        final list = skillsOf(job.id);
        expect(list, hasLength(6), reason: job.id);
        expect(
          [for (final s in list) s.id],
          [for (var i = 1; i <= 6; i++) '${job.id}-$i'],
        );
        expect(list.first.level, 1);
        for (var i = 1; i < list.length; i++) {
          expect(list[i].level, greaterThan(list[i - 1].level));
        }
      }
    });

    test('어려운 기술은 난이도 3, 나머지는 난이도 1~2 문제를 낸다', () {
      for (final s in allSkills) {
        expect(s.difficulties, s.hard ? {3} : {1, 2}, reason: s.id);
        expect(s.cooldown, greaterThan(0), reason: s.id);
        if (s.effect != SkillEffect.none) {
          expect(s.amount, greaterThan(0), reason: s.id);
        }
      }
    });

    test('id로 찾고, 없는 id는 null이다', () {
      expect(skillById('mage-3')!.name, '번개');
      expect(skillById('nope'), isNull);
    });
  });

  group('기술 습득', () {
    test('새 캐릭터는 직업의 1번 기술을 알고 포인트 없이 시작한다', () {
      final p = UserProfile.newHero('archer_f');
      expect(p.skills, ['archer-1']);
      expect(p.skillPoints, 0);
      expect(learnedSkills(p).single.name, '조준 사격');
    });

    test('포인트를 써서 레벨 조건을 만족한 기술을 배운다', () {
      final p = learnSkill(hero(level: 2, points: 1), 'knight-2');
      expect(p.skills, ['knight-1', 'knight-2']);
      expect(p.skillPoints, 0);
    });

    test('포인트가 없거나, 레벨이 낮거나, 이미 배웠거나, 다른 직업이면 거부한다', () {
      expect(() => learnSkill(hero(level: 2), 'knight-2'), throwsArgumentError);
      expect(
        () => learnSkill(hero(level: 1, points: 1), 'knight-2'),
        throwsArgumentError,
      );
      expect(
        () => learnSkill(hero(level: 2, points: 1), 'knight-1'),
        throwsArgumentError,
      );
      expect(
        () => learnSkill(hero(level: 2, points: 1), 'mage-2'),
        throwsArgumentError,
      );
      expect(() => learnSkill(hero(points: 1), 'nope'), throwsArgumentError);
    });

    test('배울 수 있는 기술만 고른다', () {
      final p = hero(level: 4, points: 2);
      expect([for (final s in learnable(p)) s.id], ['knight-2', 'knight-3']);
      expect(learnable(hero(level: 4)), isEmpty);
    });
  });

  group('사용자 문서', () {
    test('기술과 기술 포인트를 저장하고 읽는다', () {
      final p = learnSkill(hero(level: 3, points: 2), 'knight-2');
      final back = UserProfile.fromMap(p.toMap());
      expect(back.skills, ['knight-1', 'knight-2']);
      expect(back.skillPoints, 1);
    });

    test('v4 이전 고레벨 문서도 남은 기술 수보다 많은 포인트는 받지 않는다', () {
      final old = hero(level: 30).toMap()
        ..remove('skills')
        ..remove('skillPoints');
      expect(UserProfile.fromMap(old).skillPoints, 5);
    });

    test('v4 이전 문서는 1번 기술만 알고, 지난 레벨업만큼 포인트를 받는다', () {
      final old = hero(look: 'mage_m', level: 5).toMap()
        ..remove('skills')
        ..remove('skillPoints');
      final p = UserProfile.fromMap(old);
      expect(p.skills, ['mage-1']);
      expect(p.skillPoints, 4);
    });
  });
}
