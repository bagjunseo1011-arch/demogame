import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/dates.dart';
import '../../core/game_rules.dart';
import '../auth/auth_providers.dart';
import '../character/user_profile.dart';
import '../growth/growth.dart';
import '../battle/battle_engine.dart';

const worldNames = {1: '초원', 2: '동굴', 3: '폐허'};

/// Each world's battle backdrop (0 is the D-day boss's).
const worldBackdrops = {0: 'ruins', 1: 'meadow', 2: 'cave', 3: 'ruins'};

/// A monsters/{mid} document. [image] names its sheet in assets/fx.
class Monster {
  const Monster({
    required this.id,
    required this.name,
    required this.image,
    required this.stats,
    required this.heavyEvery,
    required this.boss,
  });

  factory Monster.fromMap(String id, Map<String, dynamic> m) => Monster(
    id: id,
    name: m['name'] as String,
    image: m['image'] as String,
    stats: Combatant(
      maxHp: m['hp'] as int,
      atk: m['atk'] as int,
      def: m['def'] as int,
      spd: m['spd'] as int,
    ),
    heavyEvery: (m['pattern'] as Map)['heavyEvery'] as int,
    boss: m['boss'] as bool? ?? false,
  );

  final String id, name, image;
  final Combatant stats;
  final int heavyEvery;
  final bool boss;

  Monster withStats(Combatant stats) => Monster(
    id: id,
    name: name,
    image: image,
    stats: stats,
    heavyEvery: heavyEvery,
    boss: boss,
  );
}

/// The D-day boss for an exam whose target is [level]: a fair fight for someone
/// who reached it answering about 70% right, spreading each level's points
/// over health, attack and defence. test/phase6_test.dart holds the win rates.
Combatant ddayStats(int level) {
  final l = level - 1;
  final heroAtk = 10 + 2 * l;
  final heroHp = 100 + 10 * l;
  final heroDef = 5 + 2 * l;
  return Combatant(
    // Heroes learn a skill most levels up to Lv.11, so the boss grows with them.
    maxHp: (heroAtk * (6 + 0.15 * min(l, 10))).round(),
    atk: (heroHp * 0.11 + heroDef / 2).round(),
    def: (heroAtk * 0.25).round(),
    spd: 5 + l ~/ 14,
  );
}

/// The title for beating the D-day boss of an exam.
String ddayTitle(String examLabel) => '$examLabel 정복자';

/// A stages/{sid} document.
class Stage {
  const Stage({
    required this.id,
    required this.world,
    required this.order,
    required this.monsterId,
    required this.exp,
    required this.gold,
    required this.equipment,
  });

  factory Stage.fromMap(String id, Map<String, dynamic> m) {
    final rewards = m['rewards'] as Map;
    final item = rewards['equipment'] as Map?;
    return Stage(
      id: id,
      world: m['world'] as int,
      order: m['order'] as int,
      monsterId: (m['monsterIds'] as List).first as String,
      exp: rewards['exp'] as int? ?? 0,
      gold: rewards['gold'] as int,
      equipment: item == null
          ? null
          : Equipment(Map<String, dynamic>.from(item)),
    );
  }

  final String id, monsterId;
  final int world, order, exp, gold;
  final Equipment? equipment;

  bool get isBoss => order == GameRules.stagesPerWorld + 1;
}

/// A users/{uid}/stageProgress/{sid} document.
class StageProgress {
  const StageProgress({required this.cleared, required this.bestTurns});

  factory StageProgress.fromMap(Map<String, dynamic> m) => StageProgress(
    cleared: m['cleared'] as bool,
    bestTurns: m['bestTurns'] as int,
  );

  final bool cleared;
  final int bestTurns;
}

/// [ordered] runs world by world. A stage opens once the one before is cleared.
bool isUnlocked(
  List<Stage> ordered,
  Map<String, StageProgress> progress,
  Stage stage,
) {
  final i = ordered.indexWhere((s) => s.id == stage.id);
  return i == 0 || (progress[ordered[i - 1].id]?.cleared ?? false);
}

typedef GameWorld = ({
  Map<String, Monster> monsters,
  List<Stage> stages,
  Stage? dday,
});

/// Read once a session: this data only changes with a new seed.
final worldProvider = FutureProvider<GameWorld>((ref) async {
  final db = FirebaseFirestore.instance;
  final monsters = await db.collection('monsters').get();
  final docs = await db.collection('stages').get();
  final stages = [for (final d in docs.docs) Stage.fromMap(d.id, d.data())];
  return (
    monsters: {
      for (final d in monsters.docs) d.id: Monster.fromMap(d.id, d.data()),
    },
    stages: stages.where((s) => s.id != GameRules.ddayStageId).toList()
      ..sort(
        (a, b) => a.world != b.world
            ? a.world.compareTo(b.world)
            : a.order.compareTo(b.order),
      ),
    dday: stages.where((s) => s.id == GameRules.ddayStageId).firstOrNull,
  );
});

CollectionReference<Map<String, dynamic>> _progressOf(String uid) =>
    userDoc(uid).collection('stageProgress');

final stageProgressProvider = StreamProvider<Map<String, StageProgress>>((ref) {
  final uid = ref.watch(authProvider).value?.uid;
  if (uid == null) return Stream.value(const {});
  return _progressOf(uid).snapshots().map(
    (s) => {for (final d in s.docs) d.id: StageProgress.fromMap(d.data())},
  );
});

String get _uid => FirebaseAuth.instance.currentUser!.uid;

/// Everything one finished battle writes, worked out before the transaction.
typedef SettlePlan = ({
  BattleReward reward,
  Map<String, dynamic> user,

  /// The stage's progress document, only after a win.
  Map<String, dynamic>? progress,

  /// Question ids to add to the wrong-answer note.
  List<String> wrong,

  /// Ids already in the note that were answered right this time.
  List<String> resolved,
  Map<String, dynamic> battle,
});

/// Pure: [wrongDocs] are the answered ids already in the wrong-answer note.
SettlePlan planSettlement(
  UserProfile p, {
  required Stage stage,
  required bool won,
  required int turns,
  required List<BattleAnswer> answers,
  required String date,
  int? bestTurns,
  Set<String> wrongDocs = const {},
  String? title,
}) {
  final (:profile, :reward) = grantBattleReward(
    p,
    answers: answers,
    won: won,
    stageExp: stage.exp,
    stageGold: stage.gold,
    date: date,
  );
  final item = won ? stage.equipment : null;
  return (
    reward: reward,
    user: {
      'level': profile.level,
      'exp': profile.exp,
      'gold': profile.gold,
      'statPoints': profile.statPoints,
      'skillPoints': profile.skillPoints,
      'skills': profile.skills,
      'stats': profile.stats.toMap(),
      'streak': profile.streak,
      'lastClearDate': profile.lastClearDate,
      if (won && title != null && !p.titles.contains(title))
        'titles': [...p.titles, title],
      if (item != null)
        'equipment': {
          ...p.equipment,
          'owned': {
            ...Map<String, dynamic>.from(
              p.equipment['owned'] as Map? ?? const {},
            ),
            item.id: item.data,
          },
        },
    },
    progress: won
        ? {
            'cleared': true,
            'bestTurns': bestTurns == null || turns < bestTurns
                ? turns
                : bestTurns,
          }
        : null,
    wrong: [
      for (final a in answers)
        if (!a.quiz.correct) a.quiz.qid,
    ],
    resolved: [
      for (final a in answers)
        if (a.quiz.correct && wrongDocs.contains(a.quiz.qid)) a.quiz.qid,
    ],
    battle: {
      'stageId': stage.id,
      'result': won ? 'win' : 'lose',
      'turns': turns,
      'answers': [
        for (final a in answers) {...a.quiz.toMap(), 'skillId': ?a.skillId},
      ],
      'reward': reward.toMap(),
    },
  );
}

/// Pays a finished battle once: a second call with the same [battleId], say a
/// retry after a lost response, returns the stored reward and writes nothing.
/// [picked] is the choice made for each wrong answer. A D-day win is recorded
/// per exam under [progressId] and adds its [title].
Future<BattleReward> settleBattle(
  String battleId, {
  required Stage stage,
  required bool won,
  required int turns,
  required List<BattleAnswer> answers,
  Map<String, int> picked = const {},
  String? progressId,
  String? title,
}) {
  final user = userDoc(_uid);
  final battleRef = user.collection('battles').doc(battleId);
  final progressRef = _progressOf(_uid).doc(progressId ?? stage.id);
  final notes = user.collection('wrongAnswers');
  return FirebaseFirestore.instance.runTransaction((tx) async {
    final done = await tx.get(battleRef);
    if (done.exists) {
      return BattleReward.fromMap(
        Map<String, dynamic>.from(done.data()!['reward'] as Map),
      );
    }
    final p = UserProfile.fromMap((await tx.get(user)).data()!);
    int? best;
    if (won) best = (await tx.get(progressRef)).data()?['bestTurns'] as int?;
    final wrongDocs = <String>{};
    for (final a in answers.where((a) => a.quiz.correct)) {
      if ((await tx.get(notes.doc(a.quiz.qid))).exists) {
        wrongDocs.add(a.quiz.qid);
      }
    }
    final plan = planSettlement(
      p,
      stage: stage,
      won: won,
      turns: turns,
      answers: answers,
      date: dateKey(seoulToday()),
      bestTurns: best,
      wrongDocs: wrongDocs,
      title: title,
    );
    tx.update(user, plan.user);
    if (plan.progress case final progress?) tx.set(progressRef, progress);
    for (final qid in plan.wrong) {
      tx.set(notes.doc(qid), {
        'wrongCount': FieldValue.increment(1),
        'lastWrongAt': FieldValue.serverTimestamp(),
        'lastPicked': ?picked[qid],
        'resolved': false,
      }, SetOptions(merge: true));
    }
    for (final qid in plan.resolved) {
      tx.update(notes.doc(qid), {'resolved': true});
    }
    tx.set(battleRef, {...plan.battle, 'at': FieldValue.serverTimestamp()});
    return plan.reward;
  });
}
