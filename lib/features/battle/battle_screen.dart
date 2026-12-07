import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/game_rules.dart';
import '../../core/sound.dart';
import '../../core/theme.dart';
import '../../fx/pixel_fx.dart';
import '../../fx/pixel_sheet.dart';
import '../auth/auth_providers.dart';
import '../character/hero_sprite.dart';
import '../character/user_profile.dart';
import '../exam/exam.dart';
import '../growth/growth.dart';
import '../quiz/quiz_panel.dart';
import 'battle_controller.dart';
import 'battle_engine.dart';
import 'skill_icon.dart';
import 'skills.dart';
import '../stage/world.dart';

const _heroAnims = ['idle', 'attack', 'guard', 'hurt', 'heal', 'death'];

class BattleScreen extends ConsumerWidget {
  const BattleScreen({super.key, required this.stageId, this.examId});
  final String stageId;

  /// Which exam a D-day boss battle is for.
  final String? examId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final worldAsync = ref.watch(worldProvider);
    final examsAsync = ref.watch(examsProvider);
    final world = worldAsync.value;
    final profile = ref.watch(profileProvider).value;
    final exams = examsAsync.value;
    final failed = worldAsync.hasError || examsAsync.hasError;
    if (world == null || profile == null || exams == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: failed
              ? OutlinedButton(
                  onPressed: () {
                    ref.invalidate(worldProvider);
                    ref.invalidate(examsProvider);
                  },
                  child: const Text('불러오지 못했습니다. 다시 시도'),
                )
              : const Text('불러오는 중...'),
        ),
      );
    }
    final isDday = stageId == GameRules.ddayStageId;
    final exam = exams.where((e) => e.id == examId).firstOrNull;
    final stage = isDday
        ? world.dday
        : world.stages.where((s) => s.id == stageId).firstOrNull;
    final monster = world.monsters[stage?.monsterId];
    // A stage that is gone, or a D-day boss whose exam was deleted.
    if (stage == null || monster == null || (isDday && exam == null)) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('이 전투는 지금 열 수 없습니다.')),
      );
    }
    final s = profile.battleStats;
    return _Battle(
      job: profile.job,
      sprite: profile.sprite,
      dday: exam,
      setup: (
        stage: stage,
        monster: exam == null
            ? monster
            : monster.withStats(ddayStats(exam.targetLevel)),
        hero: Combatant(maxHp: s.hp, atk: s.atk, def: s.def, spd: s.spd),
        skills: learnedSkills(profile),
      ),
    );
  }
}

class _Battle extends ConsumerStatefulWidget {
  const _Battle({
    required this.job,
    required this.sprite,
    required this.setup,
    this.dday,
  });
  final HeroJob job;
  final String sprite;
  final BattleSetup setup;
  final Exam? dday;

  @override
  ConsumerState<_Battle> createState() => _BattleState();
}

/// A one-shot sheet playing at a spot on the stage.
class _Burst {
  _Burst(this.sheet, this.x, this.y);
  final PixelSheet sheet;
  final double x, y;
  double t = 0;
}

class _Number {
  _Number(this.id, this.text, this.x, this.color);
  final int id;
  final String text;
  final double x;
  final Color color;
}

class _BattleState extends ConsumerState<_Battle>
    with SingleTickerProviderStateMixin {
  // Kept from the first build: a later profile change must not start a new fight.
  late final BattleSetup _setup = widget.setup;
  late final _battle = battleProvider(_setup);

  late final Ticker _ticker;
  late final AppLifecycleListener _lifecycle;
  Duration _lastFrame = Duration.zero;

  /// Bumped every frame for the stage painter alone.
  final _frame = ValueNotifier(0);

  /// Height the bars and the question took at the last layout; the stage
  /// gets the rest. Null until measured, and then the stage stays small.
  final _barsKey = GlobalKey(), _questionKey = GlobalKey();
  double? _questionRoom;

  Map<String, PixelSheet>? _sheets;

  /// The hero's own animation; idle when null.
  PixelSheet? _bodyClip;
  double _bodyT = 0;

  /// The hero's step away from home, chasing [_bodyTarget].
  double _body = 0, _bodyTarget = 0;
  double _idleT = 0, _monsterT = 0, _clipT = 0;
  PixelSheet? _clip;
  SheetHit? _clipHit;
  VoidCallback? _onClipHit;
  Completer<void>? _clipDone;

  double _freeze = 0, _shakeT = 0, _shakeLength = 1, _shakeAmp = 0;
  double _pushT = 0, _pushAmp = 0;

  /// How far the monster has dashed at the hero, 0 at home to 1 at contact.
  double _lunge = 0,
      _lungeFrom = 0,
      _lungeTo = 0,
      _lungeT = 0,
      _lungeLength = 1;
  Completer<void>? _lungeDone;

  final _bursts = <_Burst>[];
  final _numbers = <_Number>[];
  int _nextNumber = 0;

  bool _playing = true, _monsterGone = false, _heroGone = false;
  PixelSheet? _banner;
  double _bannerT = 0;

  bool? _settled; // null until the result is saved; false if saving failed
  bool _settling = false;
  BattleReward? _reward;

  /// Set once the level-up effect has played, so it runs a single time.
  bool _celebrated = false;

  /// Names this fight's record, so retrying the save cannot pay twice.
  final _battleId =
      '${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(1 << 30)}';

  /// The attack waiting on its question, if one is being asked.
  BattleAction? _asking;

  /// The skill that question is for.
  Skill? _askingSkill;

  /// The choice made on each wrong answer, for the wrong-answer note.
  final _picked = <String, int>{};

  /// Taken before any reward, so the result can tell what is new.
  UserProfile? _startedWith;

  BattleController get _ctrl => ref.read(_battle.notifier);
  BattleEngine get _engine => _ctrl.engine;
  Monster get _monster => _setup.monster;

  String? get _title {
    final exam = widget.dday;
    return exam == null ? null : ddayTitle(exam.type.label);
  }

  double get _monsterHome => GameRules.monsterX + (_monster.boss ? 8.0 : 0.0);

  @override
  void initState() {
    super.initState();
    _startedWith = ref.read(profileProvider).value;
    _ticker = createTicker(_onFrame)..start();
    _lifecycle = AppLifecycleListener(
      onHide: Sound.pause,
      onShow: Sound.resume,
    );
    Sound.playMusic('bgm${_setup.stage.world == 0 ? 3 : _setup.stage.world}');
    _load();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _lifecycle.dispose();
    Sound.stopMusic();
    super.dispose();
  }

  void _onFrame(Duration now) {
    final dt = (now - _lastFrame).inMicroseconds / 1e6;
    _lastFrame = now;
    _tick(dt);
    _frame.value++;
  }

  Future<void> _load() async {
    final job = widget.job;
    // Effect sheets are kept under their file names, fx_{name}.
    final effects = {
      'fx_${job.attackSheet}',
      for (final s in _setup.skills) 'fx_${s.fx}',
      'fx_shield-block',
      'fx_heal',
    };
    final names = {
      'back': worldBackdrops[_setup.stage.world]!,
      'monster': _monster.image,
      for (final anim in [..._heroAnims, for (final s in _setup.skills) s.id])
        'body_$anim': 'hero_${widget.sprite}_$anim',
      for (final fx in effects) fx: fx,
      'spark': 'hit-spark',
      'crit': 'crit-hit',
      'poof': 'poof',
      'victory': 'victory',
      'defeat': 'defeat',
    };
    final loaded = await Future.wait(names.values.map(PixelSheet.load));
    if (!mounted) return;
    setState(() => _sheets = Map.fromIterables(names.keys, loaded));
    await _play(_ctrl.start());
  }

  void _tick(double dt) {
    if (_sheets == null) return;
    _idleT += dt;
    _body += (_bodyTarget - _body) * min(1, dt * 18);
    _bodyT += dt;
    if (_bodyClip case final clip? when _bodyT >= clip.info.seconds) {
      _bodyClip = null;
    }
    _shakeT = max(0, _shakeT - dt);
    _pushT = max(0, _pushT - dt);
    if (_freeze > 0) {
      _freeze = max(0, _freeze - dt);
      if (_freeze == 0) _pushT = 0.3;
    } else {
      _monsterT += dt;
    }

    final clip = _clip;
    if (clip != null) {
      _clipT += dt;
      final hit = _clipHit;
      if (hit != null && _clipT >= hit.seconds) {
        _clipHit = null;
        // The hero's sheet has the freeze baked in, so only the monster stops.
        _freeze = hit.freeze;
        _shake(hit.shake, hit.amp);
        _pushAmp = hit.push;
        _fireClipHit();
      }
      if (_clipT >= clip.info.seconds) {
        _fireClipHit();
        _clip = null;
        _clipDone?.complete();
      }
    }

    if (_lungeDone != null) {
      _lungeT += dt;
      final u = (_lungeT / _lungeLength).clamp(0.0, 1.0);
      _lunge = _lungeFrom + (_lungeTo - _lungeFrom) * u * u;
      if (u == 1) {
        final done = _lungeDone!;
        _lungeDone = null;
        done.complete();
      }
    }

    for (final b in _bursts) {
      b.t += dt;
    }
    _bursts.removeWhere((b) => b.t >= b.sheet.info.seconds);
    if (_banner != null) _bannerT += dt;
  }

  void _fireClipHit() {
    final fire = _onClipHit;
    _onClipHit = null;
    fire?.call();
  }

  void _shake(double seconds, double amp) {
    _shakeT = _shakeLength = max(seconds, 0.01);
    _shakeAmp = amp;
  }

  /// Plays a hero sheet; [onHit] runs when its blow lands, or at its end.
  Future<void> _heroAct(String sheet, {VoidCallback? onHit}) {
    final clip = _sheets![sheet]!;
    _clip = clip;
    _clipT = 0;
    _clipHit = clip.info.hits.isEmpty ? null : clip.info.hits.first;
    _onClipHit = onHit;
    return (_clipDone = Completer()).future;
  }

  Future<void> _lungeTo2(double target, double seconds) {
    _lungeFrom = _lunge;
    _lungeTo = target;
    _lungeT = 0;
    _lungeLength = seconds;
    return (_lungeDone = Completer()).future;
  }

  void _number(String text, double x, Color color) {
    setState(() => _numbers.add(_Number(_nextNumber++, text, x, color)));
  }

  void _burst(String sheet, double x, double y) {
    _bursts.add(_Burst(_sheets![sheet]!, x, y));
  }

  Future<void> _wait(double seconds) =>
      Future.delayed(Duration(milliseconds: (seconds * 1000).round()));

  /// Plays events back in order, then ends the battle if it is over.
  Future<void> _play(List<BattleEvent> events) async {
    setState(() => _playing = true);
    // Saved before the animations, so leaving early cannot lose the result.
    if (_engine.over) unawaited(_settle());
    for (final event in events) {
      if (!mounted) return;
      await switch (event) {
        HitEvent(byHero: true) => _heroHit(event),
        DodgeEvent(byHero: true) => _heroMiss(event),
        MissEvent() => _heroWrong(event),
        BuffEvent() => _buff(event),
        HealEvent() => _heal(event),
        BleedEvent() => _bleed(event),
        GuardEvent() => _guard(event),
        PotionEvent() => _potion(event),
        HitEvent() => _monsterHit(event),
        DodgeEvent() => _monsterMiss(event),
      };
    }
    if (!mounted) return;
    if (_engine.phase == BattlePhase.win) return _finish(won: true);
    if (_engine.phase == BattlePhase.lose) return _finish(won: false);
    setState(() => _playing = false);
  }

  void _pose(String anim) {
    _bodyClip = _sheets!['body_$anim'];
    _bodyT = 0;
  }

  /// Starts the hero's attack: the attack or skill's own sheet, with its
  /// effect started so that both sheets' hits fall together. Melee heroes
  /// step in just before the blow (not for a guard skill).
  Future<void> _attack({
    required Skill? skill,
    required VoidCallback onHit,
  }) async {
    final job = widget.job;
    final anim = skill?.id ?? 'attack';
    final fx = 'fx_${skill?.fx ?? job.attackSheet}';
    _pose(anim);
    double hitOf(String sheet) =>
        _sheets![sheet]!.info.hits.firstOrNull?.seconds ?? 0;
    final lead = max(0.0, hitOf('body_$anim') - hitOf(fx));
    if (job.melee && skill?.effect != SkillEffect.guard) {
      _bodyTarget = -4;
      await _wait(max(0, lead - 0.12));
      if (!mounted) return;
      _bodyTarget = 13;
      await _wait(min(lead, 0.12));
    } else {
      await _wait(lead);
    }
    if (!mounted) return;
    final soundAtHit = job.attackSound == 'arrow';
    if (!soundAtHit) Sound.play(job.attackSound);
    await _heroAct(
      fx,
      onHit: () {
        if (soundAtHit) Sound.play(job.attackSound);
        onHit();
      },
    );
    _bodyTarget = 0;
  }

  Future<void> _heroHit(HitEvent e) {
    final strong = (e.skill?.power ?? 1) >= 2;
    return _attack(
      skill: e.skill,
      onHit: () {
        Sound.play(strong ? 'heavy' : 'hit');
        _ctrl.show(e);
        _burst(
          strong ? 'crit' : 'spark',
          _monsterHome,
          GameRules.stageFloorY - (strong ? 0.0 : 8.0),
        );
        _number(
          '${e.damage}',
          _monsterHome,
          e.skill == null ? pixelText : pixelGold,
        );
      },
    );
  }

  Future<void> _buff(BuffEvent e) async {
    final guard = e.skill.effect == SkillEffect.guard;
    Sound.play(guard ? 'guard' : 'hit');
    _ctrl.show(e);
    // the skill's own sheet has already shown the stance
    if (guard) {
      _number('방어↑', GameRules.heroX.toDouble(), pixelGreen);
    } else {
      _number('출혈', _monsterHome, pixelRed);
    }
    await _wait(0.5);
  }

  Future<void> _heal(HealEvent e) => _heroAct(
    'fx_heal',
    onHit: () {
      _pose('heal');
      Sound.play('potion');
      _ctrl.show(e);
      _number('+${e.healed}', GameRules.heroX.toDouble(), pixelGreen);
    },
  );

  Future<void> _bleed(BleedEvent e) async {
    await _wait(0.2);
    if (!mounted) return;
    Sound.play('hit');
    _ctrl.show(e);
    _burst('spark', _monsterHome, GameRules.stageFloorY - 8.0);
    _number('${e.damage}', _monsterHome, pixelRed);
    await _wait(0.4);
  }

  Future<void> _heroMiss(DodgeEvent e) => _attack(
    skill: e.skill,
    onHit: () {
      Sound.play('dodge');
      _freeze = 0;
      _ctrl.show(e);
      _number('회피', _monsterHome, pixelDim);
    },
  );

  Future<void> _heroWrong(MissEvent e) async {
    Sound.play('dodge');
    _ctrl.show(e);
    _number('빗나감', _monsterHome, pixelDim);
    await _wait(0.5);
  }

  Future<void> _guard(GuardEvent e) async {
    Sound.play('guard');
    _pose('guard');
    _ctrl.show(e);
    await _wait(0.4);
  }

  Future<void> _potion(PotionEvent e) => _heroAct(
    'fx_heal',
    onHit: () {
      _pose('heal');
      Sound.play('potion');
      _ctrl.show(e);
      _number('+${e.healed}', GameRules.heroX.toDouble(), pixelGreen);
    },
  );

  Future<void> _monsterHit(HitEvent e) async {
    await _wait(0.25);
    if (!mounted) return;
    await _lungeTo2(1, e.heavy ? 0.32 : 0.2);
    if (!mounted) return;
    Sound.play(e.guarded ? 'guard' : 'hurt');
    _ctrl.show(e);
    _number('${e.damage}', GameRules.heroX.toDouble(), pixelRed);
    if (e.guarded) {
      _pose('guard');
      unawaited(_lungeTo2(0, 0.3));
      await _heroAct('fx_shield-block');
      return;
    }
    _pose('hurt');
    _shake(e.heavy ? 0.4 : 0.2, e.heavy ? 4 : 2);
    _burst(
      e.heavy ? 'crit' : 'spark',
      GameRules.heroX + 6,
      GameRules.stageFloorY - (e.heavy ? 0.0 : 8.0),
    );
    await _lungeTo2(0, 0.3);
  }

  Future<void> _monsterMiss(DodgeEvent e) async {
    await _wait(0.25);
    if (!mounted) return;
    await _lungeTo2(1, e.heavy ? 0.32 : 0.2);
    if (!mounted) return;
    Sound.play('dodge');
    _ctrl.show(e);
    _number('회피', GameRules.heroX.toDouble(), pixelDim);
    await _lungeTo2(0, 0.3);
  }

  Future<void> _finish({required bool won}) async {
    if (won) {
      _burst('poof', _monsterHome, GameRules.stageFloorY - 20);
      setState(() => _monsterGone = true);
      await _wait(0.9);
    } else {
      _pose('death');
      await _wait(_bodyClip!.info.seconds - 0.1);
      if (mounted) setState(() => _heroGone = true);
    }
    if (!mounted) return;
    Sound.stopMusic();
    Sound.play(won ? 'win' : 'lose');
    setState(() {
      _banner = _sheets![won ? 'victory' : 'defeat'];
      _bannerT = 0;
    });
  }

  Future<void> _settle() async {
    setState(() {
      _settling = true;
      _settled = null;
    });
    try {
      final exam = widget.dday;
      final reward = await settleBattle(
        _battleId,
        stage: _setup.stage,
        won: _engine.phase == BattlePhase.win,
        turns: _engine.turn,
        answers: _engine.answers,
        picked: _picked,
        progressId: exam == null ? null : 'dday-${exam.id}',
        title: _title,
      );
      if (mounted) {
        setState(() {
          _reward = reward;
          _settled = true;
          _settling = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _settled = false;
          _settling = false;
        });
      }
    }
  }

  Future<bool> _confirmLeave() async {
    final over = _engine.over;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(over ? '결과가 아직 저장되지 않았습니다' : '전투를 포기할까요?'),
        content: Text(
          over ? '지금 나가면 보상을 받지 못할 수 있습니다.' : '포기하면 이번 전투의 보상은 받지 못합니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: Text(over ? '기다리기' : '계속 싸우기'),
          ),
          TextButton(
            onPressed: () => context.pop(true),
            child: Text(over ? '나가기' : '포기'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_battle);
    final over = _engine.over && !_playing || _banner != null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final router = GoRouter.of(context);
        final safe = _engine.over && _settled == true;
        if (safe || await _confirmLeave()) router.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.dday != null
                ? 'D-day 보스 ${_monster.name}'
                : '${_setup.stage.world}-${_setup.stage.order} ${_monster.name}',
          ),
        ),
        body: LayoutBuilder(
          builder: (context, box) {
            // The stage gives way to the controls on short screens, and
            // while a question is up it shrinks only as far as the question
            // needs (never below the old 55% width), so tall phones keep a
            // big stage and short ones scroll as before.
            final full = min(
              artScale(context, box.maxWidth, GameRules.stageWidth),
              artScale(
                context,
                max(0.0, box.maxHeight - 400) *
                    GameRules.stageWidth /
                    GameRules.stageHeight,
                GameRules.stageWidth,
              ),
            );
            var scale = full;
            if (_asking != null) {
              final small = min(
                full,
                artScale(context, box.maxWidth * 0.55, GameRules.stageWidth),
              );
              scale = switch (_questionRoom) {
                final room? => fitArtHeight(
                  box.maxHeight - room,
                  GameRules.stageHeight,
                  MediaQuery.devicePixelRatioOf(context),
                  small,
                  full,
                ),
                null => small,
              };
              WidgetsBinding.instance.addPostFrameCallback(_measureQuestion);
            }
            final levelUp =
                _banner != null &&
                !_celebrated &&
                (_reward?.leveledUp ?? false) &&
                !MediaQuery.disableAnimationsOf(context);
            final column = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  key: _barsKey,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: _HpBars(setup: _setup, state: state),
                ),
                Center(
                  child: SizedBox(
                    width: GameRules.stageWidth * scale,
                    height: GameRules.stageHeight * scale,
                    child: Stack(
                      children: [
                        Positioned.fill(child: _stage(scale)),
                        for (final n in _numbers)
                          _FloatingNumber(
                            key: ValueKey(n.id),
                            number: n,
                            scale: scale,
                            onDone: () => setState(() => _numbers.remove(n)),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_asking != null)
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      // the panel rebuilds alone when the explanation opens
                      child:
                          NotificationListener<SizeChangedLayoutNotification>(
                            onNotification: (_) {
                              WidgetsBinding.instance.addPostFrameCallback(
                                _measureQuestion,
                              );
                              return true;
                            },
                            child: SizeChangedLayoutNotifier(
                              child: SafeArea(
                                key: _questionKey,
                                top: false,
                                child: _quiz(),
                              ),
                            ),
                          ),
                    ),
                  )
                else if (over) ...[
                  // the rewards pop in once the level-up effect is over
                  Expanded(
                    child: levelUp
                        ? const SizedBox.shrink()
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                            child: _resultCard(),
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: SafeArea(top: false, child: _resultButtons()),
                  ),
                ] else ...[
                  // the log takes what is left; a screen too short for even a
                  // small log (landscape, large text) scrolls instead
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, rest) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: rest.maxHeight,
                          ),
                          child: IntrinsicHeight(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      12,
                                      16,
                                      8,
                                    ),
                                    child: SizedBox(
                                      height: 72,
                                      child: PixelPanel(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        child: _Log(state: state),
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: _skills(),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    4,
                                    12,
                                    12,
                                  ),
                                  child: SafeArea(
                                    top: false,
                                    child: _actions(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
            return Stack(
              children: [
                column,
                if (levelUp)
                  Positioned.fill(
                    child: _LevelUp(
                      sprite: widget.sprite,
                      onDone: () => setState(() => _celebrated = true),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stage(double scale) => _sheets == null
      ? const ColoredBox(color: pixelBg)
      : RepaintBoundary(
          child: CustomPaint(painter: _StagePainter(this, scale)),
        );

  bool get _live => !_playing && _sheets != null;

  /// Attack, defend and potion; skills have their own tiles above.
  Widget _actions() {
    final e = _engine;
    void act(BattleAction a) => a == BattleAction.attack
        ? setState(() {
            _asking = a;
            _askingSkill = null;
          })
        : _play(_ctrl.act(a));
    Widget button(BattleAction a, String label, {bool main = false}) =>
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: main
                ? FilledButton(
                    onPressed: _live && e.canUse(a) ? () => act(a) : null,
                    child: Text(label),
                  )
                : OutlinedButton(
                    onPressed: _live && e.canUse(a) ? () => act(a) : null,
                    child: Text(label),
                  ),
          ),
        );
    return Row(
      children: [
        button(BattleAction.attack, '공격', main: true),
        button(BattleAction.guard, '방어'),
        button(BattleAction.potion, '포션 ${e.potions}'),
      ],
    );
  }

  /// The job's six skills, two to a row: ready, resting, or not learned yet.
  /// A ready one asks its question.
  Widget _skills() {
    final job = widget.job;
    final level = _startedWith?.level ?? 1;
    final all = skillsOf(job.id);
    Widget tile(Skill s) {
      final learned = _setup.skills.contains(s);
      final rest = learned ? _engine.cooldownOf(s) : 0;
      final ready = learned && _live && _engine.canUseSkill(s);
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: _SkillTile(
            skill: s,
            note: !learned
                ? (level >= s.level ? '미습득' : 'Lv ${s.level} 해금')
                : rest > 0
                ? '$rest턴 후 사용'
                : skillCost(s),
            learned: learned,
            onTap: ready
                ? () => setState(() {
                    _asking = BattleAction.skill;
                    _askingSkill = s;
                  })
                : null,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
          child: Row(
            children: [
              const Text('기술', style: TextStyle(color: pixelGold)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${job.label} Lv $level · ${_setup.skills.length}/${all.length} 습득',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: pixelDim),
                ),
              ),
            ],
          ),
        ),
        for (var i = 0; i < all.length; i += 2)
          Row(
            children: [
              tile(all[i]),
              if (i + 1 < all.length) tile(all[i + 1]) else const Spacer(),
            ],
          ),
      ],
    );
  }

  /// Re-reads the question's height after layout; it grows when the
  /// explanation opens, and then the stage steps down to make room.
  void _measureQuestion(Duration _) {
    if (!mounted || _asking == null) return;
    final bars = _barsKey.currentContext?.size?.height;
    final question = _questionKey.currentContext?.size?.height;
    if (bars == null || question == null) return;
    final room = bars + question + 28; // the question's scroll padding
    if (_questionRoom == null || (room - _questionRoom!).abs() > 0.5) {
      setState(() => _questionRoom = room);
    }
  }

  Widget _quiz() {
    final action = _asking!;
    final skill = _askingSkill;
    return QuizPanel(
      key: ValueKey(_engine.turn),
      difficulties: skill?.difficulties ?? const {1, 2},
      label: skill?.name ?? '공격',
      used: _engine.asked,
      onAnswered: (result, picked) {
        if (!result.correct) _picked[result.qid] = picked;
        setState(() {
          _asking = null;
          _askingSkill = null;
        });
        _play(_ctrl.act(action, quiz: result, skill: skill));
      },
    );
  }

  /// What the battle earned. The lines pop in one after another and the
  /// numbers count up from zero.
  Widget _resultCard() {
    final won = _engine.phase == BattlePhase.win;
    final stage = _setup.stage;
    final item = stage.equipment;
    final lines = <Widget>[
      if (_reward case final r?) ...[
        _CountUp(r.exp, (n) => '정답 ${r.correct} / ${r.asked} · EXP +$n'),
        if (_engine.answers.where((a) => a.quiz.explained).length
            case final read when read > 0)
          Text(
            '해설 확인 $read문제 · EXP +${read * GameRules.expPerExplanation} 포함',
            style: const TextStyle(color: pixelGreen),
          ),
        if (r.leveledUp)
          Text(
            '레벨 업! Lv.${r.toLevel} · 스탯 포인트 +${r.statPoints}'
            '${r.skillPoints > 0 ? ' · 기술 포인트 +${r.skillPoints}' : ''}',
            style: const TextStyle(color: pixelGold),
          ),
        for (final (i, label) in statLabels.indexed)
          if (r.bonus.values[i] > 0) Text('$label +${r.bonus.values[i]}'),
        if (r.gold > 0) _CountUp(r.gold, (n) => '골드 +$n', color: pixelGold),
        if (won) Text('연속 출석 ${r.streak}일'),
      ] else if (_settled == null)
        const Text('결과를 저장하는 중...'),
      if (won) ...[
        if (item != null &&
            !(_startedWith?.owned.containsKey(item.id) ?? false))
          Text('장비 획득: ${item.name}'),
        if (_title case final title?
            when !(_startedWith?.titles.contains(title) ?? false))
          Text('칭호 획득: $title'),
      ] else
        const Text('맞힌 문제의 EXP는 받았습니다. 다시 도전하세요.'),
    ];
    return PixelPanel(
      // saved rewards replace the waiting line, so they pop in afresh
      key: ValueKey(_reward != null),
      border: won ? pixelGold : pixelRed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            won ? '승리! ${_engine.turn}턴' : '패배',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: won ? pixelGold : pixelRed),
          ),
          const SizedBox(height: 8),
          for (final (i, line) in lines.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: _PopIn(index: i, child: line),
            ),
          if (_settled == false) ...[
            const SizedBox(height: 4),
            const Text('보상을 저장하지 못했습니다.', style: TextStyle(color: pixelRed)),
            const SizedBox(height: 4),
            OutlinedButton(
              onPressed: _settling ? null : _settle,
              child: const Text('다시 시도'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _resultButtons() {
    final r = _reward;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (r != null && r.leveledUp)
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.pushReplacement('/character/stats'),
                  child: const Text('스탯 분배하기'),
                ),
              ),
              if (r.skillPoints > 0) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        context.pushReplacement('/character/skills'),
                    child: const Text('기술 배우기'),
                  ),
                ),
              ],
            ],
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _settled != true ? null : () => context.pop(),
          child: const Text('월드맵으로'),
        ),
      ],
    );
  }
}

/// A skill's tile in battle: its icon, name and what is in its way, if any.
class _SkillTile extends StatelessWidget {
  const _SkillTile({
    required this.skill,
    required this.note,
    required this.learned,
    required this.onTap,
  });
  final Skill skill;
  final String note;
  final bool learned;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ready = onTap != null;
    final fg = ready ? pixelText : pixelDim;
    return Semantics(
      button: true,
      enabled: ready,
      label: '${skill.name}, $note',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        // Ink, not Container: the press ripple must show on top of it
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: ready ? pixelPanel : pixelBg,
            border: Border(
              top: BorderSide(color: ready ? pixelGold : pixelLine, width: 2),
              left: BorderSide(color: ready ? pixelGold : pixelLine, width: 2),
              right: BorderSide(color: ready ? pixelGold : pixelLine, width: 2),
              // ready tiles stand up like the buttons
              bottom: BorderSide(
                color: ready ? const Color(0xFF9A6A12) : pixelLine,
                width: ready ? 4 : 2,
              ),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  color: pixelLine,
                  child: Icon(
                    learned ? skillIcon(skill) : Icons.lock_outline,
                    size: 18,
                    color: ready ? pixelGold : pixelDim,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        skill.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: fg),
                      ),
                      Text(
                        note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: pixelDim, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades and slides its child in, [index] beats after the screen shows it.
class _PopIn extends StatefulWidget {
  const _PopIn({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<_PopIn> createState() => _PopInState();
}

class _PopInState extends State<_PopIn> {
  bool _shown = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(milliseconds: 150 + 180 * widget.index), () {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown || MediaQuery.disableAnimationsOf(context);
    return AnimatedSlide(
      offset: shown ? Offset.zero : const Offset(0, 0.6),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: const Duration(milliseconds: 220),
        child: widget.child,
      ),
    );
  }
}

/// Counts [value] up from zero into [text].
class _CountUp extends StatelessWidget {
  const _CountUp(this.value, this.text, {this.color});
  final int value;
  final String Function(int) text;
  final Color? color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
    tween: IntTween(begin: 0, end: value),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 700),
    builder: (_, n, _) => Text(text(n), style: TextStyle(color: color)),
  );
}

/// The level-up effect over the finished battle. Taps pass through it.
class _LevelUp extends StatefulWidget {
  const _LevelUp({required this.sprite, required this.onDone});
  final String sprite;
  final VoidCallback onDone;

  @override
  State<_LevelUp> createState() => _LevelUpState();
}

class _LevelUpState extends State<_LevelUp> {
  @override
  void initState() {
    super.initState();
    Sound.play('levelup');
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ColoredBox(
      color: const Color(0xB3000000),
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = artScale(context, box.maxWidth, 176);
          return Center(
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Padding(
                  padding: EdgeInsets.only(bottom: 24 * scale),
                  child: HeroSprite(widget.sprite, height: 54 * scale),
                ),
                PixelFx(
                  name: 'fx_level-up',
                  artWidth: 176,
                  artHeight: 138,
                  origin: const Offset(88, 114),
                  scale: scale,
                  onDone: widget.onDone,
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _HpBars extends StatelessWidget {
  const _HpBars({required this.setup, required this.state});
  final BattleSetup setup;
  final BattleState state;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: _HpBar('나', state.heroHp, setup.hero.maxHp)),
      const SizedBox(width: 16),
      Expanded(
        child: _HpBar(
          setup.monster.name,
          state.enemyHp,
          setup.monster.stats.maxHp,
        ),
      ),
    ],
  );
}

class _HpBar extends StatelessWidget {
  const _HpBar(this.label, this.hp, this.max);
  final String label;
  final int hp, max;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label HP $hp / $max',
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label $hp/$max',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            shadows: [Shadow(offset: Offset(1, 1))],
          ),
        ),
        const SizedBox(height: 2),
        TweenAnimationBuilder<double>(
          tween: Tween(end: hp / max),
          duration: const Duration(milliseconds: 350),
          builder: (context, value, _) => Container(
            height: 8,
            decoration: BoxDecoration(
              color: pixelBg,
              border: Border.all(color: pixelLine),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: value.clamp(0.0, 1.0),
              child: ColoredBox(
                color: value > 0.3 ? pixelGreen : pixelRed,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Rises and fades over the stage, then removes itself.
class _FloatingNumber extends StatefulWidget {
  const _FloatingNumber({
    super.key,
    required this.number,
    required this.scale,
    required this.onDone,
  });
  final _Number number;
  final double scale;
  final VoidCallback onDone;

  @override
  State<_FloatingNumber> createState() => _FloatingNumberState();
}

class _FloatingNumberState extends State<_FloatingNumber> {
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _gone = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.number;
    const duration = Duration(milliseconds: 800);
    return AnimatedPositioned(
      duration: duration,
      curve: Curves.easeOut,
      left: (n.x - 30) * widget.scale,
      width: 60 * widget.scale,
      top: (GameRules.stageFloorY - (_gone ? 76 : 52)) * widget.scale,
      child: AnimatedOpacity(
        duration: duration,
        curve: Curves.easeIn,
        opacity: _gone ? 0 : 1,
        onEnd: widget.onDone,
        child: Text(
          n.text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: n.color,
            fontSize: 22,
            shadows: const [Shadow(offset: Offset(1, 1))],
          ),
        ),
      ),
    );
  }
}

class _Log extends StatelessWidget {
  const _Log({required this.state});
  final BattleState state;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: ListView(
      reverse: true,
      shrinkWrap: true,
      children: [
        for (final (i, line) in state.log.reversed.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              line,
              style: TextStyle(color: i == 0 ? pixelText : pixelDim),
            ),
          ),
      ],
    ),
  );
}

/// Repaints itself every frame, so the screen around it rebuilds only when
/// something on it changes.
class _StagePainter extends CustomPainter {
  _StagePainter(this.b, this.scale) : super(repaint: b._frame);
  final _BattleState b;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final sheets = b._sheets!;
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    final floor = GameRules.stageFloorY.toDouble();
    final dx =
        (b._shakeAmp * (b._shakeT / b._shakeLength) * sin(b._shakeT * 90))
            .roundToDouble();

    final back = sheets['back']!;
    back.draw(canvas, back.info.frameAt(b._idleT), 0, 0);
    if (!b._monsterGone) {
      final monster = sheets['monster']!;
      final home = b._monsterHome;
      final x =
          home -
          b._lunge * (home - GameRules.heroX - 24) +
          b._pushAmp * (b._pushT / 0.3);
      monster.draw(
        canvas,
        monster.info.frameAt(b._monsterT),
        x.roundToDouble() + dx,
        floor,
        flip: !b._monster.boss,
      );
    }
    if (!b._heroGone) {
      final body = b._bodyClip ?? sheets['body_idle']!;
      body.draw(
        canvas,
        body.info.frameAt(b._bodyClip == null ? b._idleT : b._bodyT),
        GameRules.heroX + dx + b._body.roundToDouble(),
        floor,
      );
    }
    final clip = b._clip;
    clip?.draw(
      canvas,
      clip.info.frameAt(b._clipT),
      GameRules.heroX + dx,
      floor,
    );
    for (final burst in b._bursts) {
      burst.sheet.draw(
        canvas,
        burst.sheet.info.frameAt(burst.t),
        burst.x + dx,
        burst.y,
      );
    }
    final banner = b._banner;
    banner?.draw(
      canvas,
      banner.info.frameAt(b._bannerT),
      GameRules.stageWidth / 2,
      GameRules.stageHeight / 3,
    );
  }

  @override
  bool shouldRepaint(_StagePainter old) => old.scale != scale;
}
