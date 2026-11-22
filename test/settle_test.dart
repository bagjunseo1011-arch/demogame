import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/quiz_result.dart';
import 'package:study_quest/features/stage/world.dart';
import 'package:study_quest/features/character/user_profile.dart';
import 'package:study_quest/features/growth/growth.dart';

final stage = Stage.fromMap('w1-3', {
  'world': 1,
  'order': 3,
  'monsterIds': ['snake'],
  'rewards': {
    'exp': 30,
    'gold': 20,
    'equipment': {
      'id': 'wood-sword',
      'name': '나무 검',
      'slot': 'weapon',
      'atk': 2,
    },
  },
});

BattleAnswer answer(String qid, {bool correct = true, String? skill}) => (
  quiz: QuizResult(
    qid: qid,
    correct: correct,
    category: QuizCategory.grammar,
    difficulty: skill == null ? 1 : 3,
  ),
  skillId: skill,
);

SettlePlan plan({
  bool won = true,
  int turns = 5,
  List<BattleAnswer>? answers,
  int? bestTurns,
  Set<String> wrongDocs = const {},
  String? title,
  UserProfile? profile,
}) => planSettlement(
  profile ?? UserProfile.newHero('knight_m'),
  stage: stage,
  won: won,
  turns: turns,
  answers: answers ?? [answer('a'), answer('b', skill: 'knight-1')],
  date: '2026-11-11',
  bestTurns: bestTurns,
  wrongDocs: wrongDocs,
  title: title,
);

void main() {
  test('스테이지 보상은 문서에서 EXP와 골드를 읽고 에너지 비용은 없다', () {
    expect(stage.exp, 30);
    expect(stage.gold, 20);
  });

  group('승리', () {
    test('정답 EXP와 스테이지 EXP·골드를 받고 클리어로 기록한다', () {
      final p = plan();
      expect(p.reward.exp, 10 + 20 + 30);
      expect(p.reward.gold, 20);
      expect(p.user['gold'], 20);
      expect(p.user['exp'], 60);
      expect(p.user['lastClearDate'], '2026-11-11');
      expect(p.progress, {'cleared': true, 'bestTurns': 5});
    });

    test('레벨업하면 기술 포인트를 저장하고 배운 기술도 함께 쓴다', () {
      final p = plan(
        profile: UserProfile.newHero('knight_m').copyWith(exp: 90),
      );
      expect(p.reward.leveledUp, isTrue);
      expect(p.user['skillPoints'], 1);
      expect(p.user['skills'], ['knight-1']);
    });

    test('최소 턴은 더 적을 때만 바뀐다', () {
      expect(plan(turns: 7, bestTurns: 4).progress!['bestTurns'], 4);
      expect(plan(turns: 3, bestTurns: 4).progress!['bestTurns'], 3);
    });

    test('장비와 칭호를 처음 한 번만 더한다', () {
      final first = plan(title: '토익 정복자');
      final owned = (first.user['equipment'] as Map)['owned'] as Map;
      expect(owned.keys, ['wood-sword']);
      expect(first.user['titles'], ['토익 정복자']);

      final again = UserProfile.fromMap({
        ...UserProfile.newHero('knight_m').toMap(),
        ...first.user,
      });
      expect(
        plan(profile: again, title: '토익 정복자').user.containsKey('titles'),
        isFalse,
      );
    });
  });

  group('패배', () {
    test('정답 EXP만 받고 골드·장비·클리어 기록은 없다', () {
      final p = plan(won: false);
      expect(p.reward.exp, 30);
      expect(p.reward.gold, 0);
      expect(p.user['gold'], 0);
      expect(p.user.containsKey('equipment'), isFalse);
      expect(p.progress, isNull);
    });
  });

  group('오답 노트', () {
    test('틀린 문제는 추가하고, 노트에 있던 문제를 맞히면 해결로 바꾼다', () {
      final p = plan(
        answers: [
          answer('old'),
          answer('new'),
          answer('miss', correct: false),
          answer('miss2', correct: false, skill: 'knight-1'),
        ],
        wrongDocs: {'old', 'miss'},
      );
      expect(p.wrong, ['miss', 'miss2']);
      expect(p.resolved, ['old']);
    });
  });

  test('전투 기록에 스테이지, 결과, 턴, 답안, 보상을 남긴다', () {
    final p = plan(
      answers: [
        answer('a', skill: 'knight-1', correct: false),
        answer('b'),
      ],
    );
    expect(p.battle['stageId'], 'w1-3');
    expect(p.battle['result'], 'win');
    expect(p.battle['turns'], 5);
    expect(p.battle['answers'], [
      {
        'qid': 'a',
        'correct': false,
        'category': 'grammar',
        'difficulty': 3,
        'skillId': 'knight-1',
      },
      {'qid': 'b', 'correct': true, 'category': 'grammar', 'difficulty': 1},
    ]);
    expect(
      BattleReward.fromMap(p.battle['reward'] as Map<String, dynamic>).exp,
      10 + 30,
    );
    expect(plan(won: false).battle['result'], 'lose');
  });
}
