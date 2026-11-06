import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/game_rules.dart';
import '../auth/auth_providers.dart';
import '../character/user_profile.dart';
import 'battle_engine.dart';

const worldNames = {1: '초원', 2: '동굴', 3: '폐허'};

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
/// who has studied steadily up to it. Study bonuses grow with the level squared,
/// so the boss does too; test/phase6_test.dart holds the win rates.
Combatant ddayStats(int level) {
  final studied = level * (level - 1);
  final heroAtk = 10 + 1.5 * (level - 1) + studied / 2;
  final heroHp = 100 + 0.75 * (level - 1) + studied / 2;
  final heroDef = 5 + 0.75 * (level - 1);
  return Combatant(
    maxHp: (heroAtk * 8.5).round(),
    atk: (heroHp * (0.19 - 0.42 / (level + 3)) + heroDef / 2).round(),
    def: (heroAtk * 0.25).round(),
    spd: 5 + level ~/ 2,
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
    required this.energyCost,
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
      energyCost: m['energyCost'] as int,
      gold: rewards['gold'] as int,
      equipment: item == null
          ? null
          : Equipment(Map<String, dynamic>.from(item)),
    );
  }

  final String id, monsterId;
  final int world, order, energyCost, gold;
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

class NotEnoughEnergy implements Exception {}

/// Takes the entry cost; the battle may start once this returns.
Future<void> enterStage(Stage stage) {
  final user = userDoc(_uid);
  return FirebaseFirestore.instance.runTransaction((tx) async {
    final p = UserProfile.fromMap((await tx.get(user)).data()!);
    if (p.energy < stage.energyCost) throw NotEnoughEnergy();
    tx.update(user, {'energy': p.energy - stage.energyCost});
  });
}

/// Gold and the best turn count; gear only the first time it drops. A D-day
/// win is recorded per exam under [progressId] and adds its [title].
/// ponytail: a retry after a lost commit response could pay gold twice; needs
/// a battle id checked here if that ever matters.
Future<void> settleWin(
  Stage stage,
  int turns, {
  String? progressId,
  String? title,
}) {
  final user = userDoc(_uid);
  final doc = _progressOf(_uid).doc(progressId ?? stage.id);
  return FirebaseFirestore.instance.runTransaction((tx) async {
    final userSnap = await tx.get(user);
    final progress = await tx.get(doc);
    final p = UserProfile.fromMap(userSnap.data()!);
    final best = progress.data()?['bestTurns'] as int?;
    final item = stage.equipment;
    final owned = Map<String, dynamic>.from(
      p.equipment['owned'] as Map? ?? const {},
    );
    tx.update(user, {
      'gold': p.gold + stage.gold,
      if (title != null && !p.titles.contains(title))
        'titles': [...p.titles, title],
      if (item != null)
        'equipment': {
          ...p.equipment,
          'owned': {...owned, item.id: item.data},
        },
    });
    tx.set(doc, {
      'cleared': true,
      'bestTurns': best == null || turns < best ? turns : best,
    });
  });
}
