import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/game_rules.dart';
import 'package:study_quest/core/notifications.dart';
import 'package:study_quest/features/battle/battle_engine.dart';
import 'package:study_quest/features/battle/skills.dart';
import 'package:study_quest/features/stage/world.dart';
import 'package:study_quest/features/character/user_profile.dart';
import 'package:study_quest/features/exam/exam.dart';
import 'package:study_quest/core/quiz_result.dart';
import 'package:study_quest/features/quiz/ai_explanation.dart';
import 'package:study_quest/features/quiz/question.dart';
import 'package:study_quest/main.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'balance.dart';

const sword = {'id': 'iron-sword', 'name': '철 검', 'slot': 'weapon', 'atk': 4};
const armor = {'id': 'chain-armor', 'name': '사슬 갑옷', 'slot': 'armor', 'def': 3};

UserProfile geared(Map<String, dynamic> equipment) => UserProfile.fromMap({
  ...UserProfile.newHero('azure').toMap(),
  'equipment': equipment,
});

Exam exam(DateTime date, {int target = 5}) => Exam(
  id: 'e${date.day}',
  type: ExamType.toeic,
  date: date,
  targetLevel: target,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('라이선스 화면에 폰트와 pixelfx가 등록된다', () async {
    registerLicenses();
    final packages = await LicenseRegistry.licenses
        .expand((e) => e.packages)
        .toList();
    expect(packages, containsAll(['Galmuri', 'pixelfx']));
  });

  group('장비', () {
    final owned = {'iron-sword': sword, 'chain-armor': armor};

    test('갖고만 있으면 스탯이 그대로다', () {
      final p = geared({'owned': owned});
      expect(p.owned, hasLength(2));
      expect(p.battleStats.atk, p.stats.atk);
    });

    test('착용하면 전투 스탯에 더해지고 기본 스탯은 그대로다', () {
      final p = geared({
        'owned': owned,
        'weapon': 'iron-sword',
        'armor': 'chain-armor',
      });
      expect(p.equipped('weapon')?.name, '철 검');
      expect(p.battleStats.atk, 14);
      expect(p.battleStats.def, 8);
      expect(p.stats.atk, 10);
      expect(p.gearBonus.hp, 0);
    });

    test('해제하거나 없는 장비를 가리키면 더해지지 않는다', () {
      expect(geared({'owned': owned, 'weapon': null}).gearBonus.atk, 0);
      expect(geared({'weapon': 'iron-sword'}).gearBonus.atk, 0);
    });

    test('저장했다 읽어도 칭호와 장비가 유지된다', () {
      final map = geared({'owned': owned, 'weapon': 'iron-sword'}).toMap()
        ..['titles'] = ['토익 정복자'];
      final back = UserProfile.fromMap(map);
      expect(back.titles, ['토익 정복자']);
      expect(back.copyWith(level: 3).titles, ['토익 정복자']);
      expect(back.copyWith(level: 3).owned, hasLength(2));
    });

    test('v1 문서에 남은 에너지·구독 필드는 무시하고 읽는다', () {
      final old = UserProfile.newHero('azure').toMap()
        ..remove('titles')
        ..['energy'] = 35
        ..['isPremium'] = true;
      final p = UserProfile.fromMap(old);
      expect(p.titles, isEmpty);
      expect(p.toMap().containsKey('energy'), isFalse);
    });
  });

  group('D-day 보스 등장', () {
    final today = DateTime.utc(2026, 11, 7);

    test('시험 전날에만 나온다', () {
      expect(ddayExam([exam(DateTime.utc(2026, 11, 8))], today), isNotNull);
      expect(ddayExam([exam(DateTime.utc(2026, 11, 9))], today), isNull);
      expect(ddayExam([exam(DateTime.utc(2026, 11, 7))], today), isNull);
      expect(ddayExam([exam(DateTime.utc(2026, 11, 6))], today), isNull);
      expect(ddayExam([], today), isNull);
    });

    test('달이 바뀌어도 전날을 찾는다', () {
      final last = DateTime.utc(2026, 11, 30);
      expect(ddayExam([exam(DateTime.utc(2026, 12, 1))], last), isNotNull);
    });

    test('칭호에 시험 이름이 들어간다', () {
      expect(ddayTitle(ExamType.toeic.label), '토익 정복자');
    });
  });

  test('목표 레벨에 막 도달한 70% 정답 플레이어에게 맞는 승부다', () {
    // Points spread evenly over hp, atk and def, as ddayStats assumes.
    Combatant hero(int level) {
      final l = level - 1;
      return Combatant(
        maxHp: GameRules.startHp + 10 * l,
        atk: GameRules.startAtk + 2 * l,
        def: GameRules.startDef + 2 * l,
        spd: GameRules.startSpd + l ~/ 14,
      );
    }

    final boss = monsters()['boss-dday']!;
    double rate(int level) {
      var wins = 0;
      const runs = 2000;
      for (var s = 0; s < runs; s++) {
        final m = boss.withStats(ddayStats(level));
        final known = [
          for (final k in skillsOf('knight'))
            if (k.level <= level) k,
        ];
        final b = fight(hero(level), m, 0.7, Random(s), skills: known);
        if (b.phase == BattlePhase.win) {
          wins++;
        }
      }
      return wins / runs;
    }

    final rates = {
      for (final l in [2, 5, 10, 20, 40]) l: rate(l),
    };
    // ignore: avoid_print
    print(rates);
    for (final r in rates.entries) {
      expect(r.value, inInclusiveRange(0.4, 0.9), reason: 'Lv.${r.key}');
    }
  });

  group('AI 해설 프롬프트', () {
    const q = Question(
      id: 'q',
      examType: ExamType.toeic,
      category: QuizCategory.grammar,
      difficulty: 1,
      source: '자체 제작',
      text: 'Pick one',
      choices: ['alpha', 'beta', 'gamma', 'delta'],
      answer: 2,
      explanation: 'because',
    );

    test('문제, 정답, 학습자 답, 기본 해설을 담는다', () {
      final prompt = explanationPrompt(q, 0);
      expect(prompt, contains('Pick one'));
      expect(prompt, contains('정답: C. gamma'));
      expect(prompt, contains('학습자의 답: A. alpha'));
      expect(prompt, contains('기본 해설: because'));
      expect(prompt, contains('토익 문법'));
    });

    test('답 기록이 없어도 만들 수 있다', () {
      expect(explanationPrompt(q, null), contains('학습자의 답: 기록 없음'));
    });

    test('스트리밍 줄에서 답 글자만 꺼내고 생각·빈 줄은 건너뛴다', () {
      expect(
        geminiChunkText(
          'data: {"candidates":[{"content":{"parts":[{"text":"until은 "},{"text":"지속"}]}}]}',
        ),
        'until은 지속',
      );
      expect(
        geminiChunkText(
          'data: {"candidates":[{"content":{"parts":[{"text":"고민","thought":true}]}}]}',
        ),
        isNull,
      );
      expect(
        geminiChunkText('data: {"usageMetadata":{"totalTokenCount":9}}'),
        isNull,
      );
      expect(geminiChunkText(''), isNull);
    });
  });

  group('알림 시각', () {
    tz.initializeTimeZones();
    final seoul = tz.getLocation('Asia/Seoul');

    test('20시 전이면 오늘, 지났으면 내일이다', () {
      final morning = tz.TZDateTime(seoul, 2026, 11, 7, 9);
      expect(nextDailyAt(20, morning), tz.TZDateTime(seoul, 2026, 11, 7, 20));
      final night = tz.TZDateTime(seoul, 2026, 11, 7, 20, 1);
      expect(nextDailyAt(20, night), tz.TZDateTime(seoul, 2026, 11, 8, 20));
    });

    test('시험 알림은 전날 아침이다', () {
      expect(
        examAlertAt(DateTime.utc(2026, 12, 1), seoul),
        tz.TZDateTime(seoul, 2026, 11, 30, 9),
      );
    });
  });
}
