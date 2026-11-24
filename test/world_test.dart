import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/game_rules.dart';
import 'package:study_quest/features/battle/skills.dart';
import 'package:study_quest/features/character/user_profile.dart';
import 'package:study_quest/features/stage/world.dart';
import 'package:study_quest/fx/pixel_sheet.dart';

import 'balance.dart';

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
        expect(stage.exp, greaterThan(0), reason: stage.id);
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

  group('정답률별 승률 (test/balance.dart의 플레이어)', () {
    final s = stages();
    final rates = {
      for (final acc in [0.6, 0.7, 0.8])
        acc: {for (final job in heroJobs) job.label: stageRates(job, acc)},
    };

    test('표를 남긴다', () {
      for (final MapEntry(key: acc, value: byJob) in rates.entries) {
        for (final MapEntry(key: job, value: r) in byJob.entries) {
          // ignore: avoid_print
          print(
            '${(acc * 100).round()}% $job: '
            '${[for (final x in r) (x * 100).round()].join(' ')}',
          );
        }
      }
    });

    void check(double acc, {required double normal, required double boss}) {
      for (final MapEntry(key: job, value: r) in rates[acc]!.entries) {
        expect(r.first, greaterThanOrEqualTo(0.9), reason: '$job 첫 스테이지');
        for (final (i, stage) in s.indexed) {
          final why = '${(acc * 100).round()}% $job ${stage.id}';
          if (stage.isBoss) {
            expect(r[i], inInclusiveRange(boss, 0.9), reason: why);
          } else {
            expect(r[i], greaterThanOrEqualTo(normal), reason: why);
          }
        }
      }
    }

    test('70%면 일반 스테이지 65% 이상, 보스 40~90%', () {
      check(0.7, normal: 0.65, boss: 0.4);
    });

    test('60%여도 어느 스테이지든 35% 이상이라 다시 도전할 만하다', () {
      check(0.6, normal: 0.35, boss: 0.35);
    });

    test('80%면 일반 스테이지 75% 이상, 보스 50% 이상', () {
      for (final r in rates[0.8]!.values) {
        for (final (i, stage) in s.indexed) {
          expect(
            r[i],
            greaterThanOrEqualTo(stage.isBoss ? 0.5 : 0.75),
            reason: stage.id,
          );
        }
      }
    });

    test('많이 맞힐수록 평균 승률이 높다', () {
      double mean(double acc) {
        final all = [for (final r in rates[acc]!.values) ...r];
        return all.reduce((a, b) => a + b) / all.length;
      }

      expect(mean(0.6), lessThan(mean(0.7)));
      expect(mean(0.7), lessThan(mean(0.8)));
    });
  });

  test('직업마다 효과 시트, 사운드, 남녀 스프라이트가 모두 있다', () {
    for (final job in heroJobs) {
      final sheets = [job.attackSheet, for (final s in skillsOf(job.id)) s.fx];
      for (final sheet in sheets) {
        expect(File('assets/fx/fx_$sheet.png').existsSync(), isTrue);
        // the battle lines this hit up with the hero's, and deals damage on it
        final info = SheetInfo.fromJson(
          jsonDecode(File('assets/fx/fx_$sheet.json').readAsStringSync())
              as Map<String, dynamic>,
        );
        expect(info.hits, hasLength(1), reason: sheet);
      }
      expect(File('assets/sfx/${job.attackSound}.wav').existsSync(), isTrue);
    }
    for (final look in heroLooks) {
      expect(File('assets/heroes/${look.id}.png').existsSync(), isTrue);
      final skills = skillsOf(jobOf(look.id).id).map((s) => s.id);
      for (final anim in [
        'idle',
        'attack',
        'guard',
        'hurt',
        'heal',
        'death',
        ...skills,
      ]) {
        expect(
          File('assets/fx/hero_${look.id}_$anim.json').existsSync(),
          isTrue,
          reason: '${look.id} $anim',
        );
      }
      // the attack and every skill say when their blow lands, inside the sheet
      for (final anim in ['attack', ...skills]) {
        final info = SheetInfo.fromJson(
          jsonDecode(
                File('assets/fx/hero_${look.id}_$anim.json').readAsStringSync(),
              )
              as Map<String, dynamic>,
        );
        expect(info.hits, hasLength(1), reason: '${look.id} $anim');
        expect(
          info.hits.single.seconds,
          inExclusiveRange(0, info.seconds),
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
