import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/game_rules.dart';
import '../../core/theme.dart';
import '../../fx/pixel_fx.dart';
import '../../fx/pixel_sheet.dart';
import '../auth/auth_providers.dart';
import 'battle_controller.dart';
import 'battle_engine.dart';
import 'world.dart';

const _backdrops = {1: 'meadow', 2: 'cave', 3: 'ruins'};

/// Sheet centre to hero chest, in art pixels above the floor.
const _chestY = 22.0;

class BattleScreen extends ConsumerWidget {
  const BattleScreen({super.key, required this.stageId});
  final String stageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final world = ref.watch(worldProvider).value;
    final profile = ref.watch(profileProvider).value;
    if (world == null || profile == null) {
      return const Scaffold(body: Center(child: Text('불러오는 중...')));
    }
    final stage = world.stages.firstWhere((s) => s.id == stageId);
    final s = profile.stats;
    return _Battle(
      look: profile.look,
      setup: (
        stage: stage,
        monster: world.monsters[stage.monsterId]!,
        hero: Combatant(maxHp: s.hp, atk: s.atk, def: s.def, spd: s.spd),
      ),
    );
  }
}

class _Battle extends ConsumerStatefulWidget {
  const _Battle({required this.look, required this.setup});
  final String look;
  final BattleSetup setup;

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
    with SingleTickerProviderStateMixin, FrameTicker {
  // Kept from the first build: a later profile change must not start a new fight.
  late final BattleSetup _setup = widget.setup;
  late final _battle = battleProvider(_setup);

  Map<String, PixelSheet>? _sheets;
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

  bool? _settled; // null until the win is saved; false if saving failed
  bool _settling = false;

  BattleController get _ctrl => ref.read(_battle.notifier);
  BattleEngine get _engine => _ctrl.engine;
  Monster get _monster => _setup.monster;

  double get _monsterHome => GameRules.monsterX + (_monster.boss ? 8.0 : 0.0);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final hero = 'hero_${widget.look}';
    final names = [
      _backdrops[_setup.stage.world]!,
      _monster.image,
      '${hero}_idle',
      '${hero}_sword-slash',
      '${hero}_heavy-cleave',
      '${hero}_shield-block',
      '${hero}_heal',
      '${hero}_shatter-death',
      'hit-spark',
      'crit-hit',
      'poof',
      'victory',
      'defeat',
    ];
    final loaded = await Future.wait(names.map(PixelSheet.load));
    if (!mounted) return;
    setState(() {
      _sheets = {
        'back': loaded[0],
        'monster': loaded[1],
        'idle': loaded[2],
        'slash': loaded[3],
        'heavy': loaded[4],
        'block': loaded[5],
        'heal': loaded[6],
        'death': loaded[7],
        'spark': loaded[8],
        'crit': loaded[9],
        'poof': loaded[10],
        'victory': loaded[11],
        'defeat': loaded[12],
      };
    });
    await _play(_ctrl.start());
  }

  @override
  void onTick(double dt) {
    final sheets = _sheets;
    if (sheets == null) return;
    _idleT += dt;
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
      if (hit != null && clip.info.frameAt(_clipT) >= hit.frame) {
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
    _numbers.add(_Number(_nextNumber++, text, x, color));
  }

  void _burst(String sheet, double x, double y) {
    _bursts.add(_Burst(_sheets![sheet]!, x, y));
  }

  Future<void> _wait(double seconds) =>
      Future.delayed(Duration(milliseconds: (seconds * 1000).round()));

  /// Plays events back in order, then ends the battle if it is over.
  Future<void> _play(List<BattleEvent> events) async {
    setState(() => _playing = true);
    for (final event in events) {
      if (!mounted) return;
      await switch (event) {
        HitEvent(byHero: true) => _heroHit(event),
        DodgeEvent(byHero: true) => _heroMiss(event),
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

  Future<void> _heroHit(HitEvent e) => _heroAct(
    e.heavy ? 'heavy' : 'slash',
    onHit: () {
      _ctrl.show(e);
      _burst(
        e.heavy ? 'crit' : 'spark',
        _monsterHome,
        GameRules.stageFloorY - _chestY,
      );
      _number('${e.damage}', _monsterHome, e.heavy ? pixelGold : pixelText);
    },
  );

  Future<void> _heroMiss(DodgeEvent e) => _heroAct(
    e.heavy ? 'heavy' : 'slash',
    onHit: () {
      _freeze = 0;
      _ctrl.show(e);
      _number('회피', _monsterHome, pixelDim);
    },
  );

  Future<void> _guard(GuardEvent e) async {
    _ctrl.show(e);
    await _wait(0.4);
  }

  Future<void> _potion(PotionEvent e) => _heroAct(
    'heal',
    onHit: () {
      _ctrl.show(e);
      _number('+${e.healed}', GameRules.heroX.toDouble(), pixelGreen);
    },
  );

  Future<void> _monsterHit(HitEvent e) async {
    await _wait(0.25);
    if (!mounted) return;
    await _lungeTo2(1, e.heavy ? 0.32 : 0.2);
    if (!mounted) return;
    _ctrl.show(e);
    _number('${e.damage}', GameRules.heroX.toDouble(), pixelRed);
    if (e.guarded) {
      unawaited(_lungeTo2(0, 0.3));
      await _heroAct('block');
      return;
    }
    _shake(e.heavy ? 0.4 : 0.2, e.heavy ? 4 : 2);
    _burst(
      e.heavy ? 'crit' : 'spark',
      GameRules.heroX + 6,
      GameRules.stageFloorY - _chestY,
    );
    await _lungeTo2(0, 0.3);
  }

  Future<void> _monsterMiss(DodgeEvent e) async {
    await _wait(0.25);
    if (!mounted) return;
    await _lungeTo2(1, e.heavy ? 0.32 : 0.2);
    if (!mounted) return;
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
      await _heroAct('death');
      if (mounted) setState(() => _heroGone = true);
    }
    if (!mounted) return;
    setState(() {
      _banner = _sheets![won ? 'victory' : 'defeat'];
      _bannerT = 0;
    });
    if (won) await _settle();
  }

  Future<void> _settle() async {
    setState(() {
      _settling = true;
      _settled = null;
    });
    try {
      await settleWin(_setup.stage, _engine.turn);
      if (mounted) {
        setState(() {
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
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('전투를 포기할까요?'),
        content: const Text('소모한 에너지는 돌아오지 않습니다.'),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text('계속 싸우기'),
          ),
          TextButton(
            onPressed: () => context.pop(true),
            child: const Text('포기'),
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
        if (_banner != null || await _confirmLeave()) router.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            '${_setup.stage.world}-${_setup.stage.order} ${_monster.name}',
          ),
        ),
        body: LayoutBuilder(
          builder: (context, box) {
            final scale = artScale(context, box.maxWidth, GameRules.stageWidth);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: SizedBox(
                    width: GameRules.stageWidth * scale,
                    height: GameRules.stageHeight * scale,
                    child: Stack(
                      children: [
                        Positioned.fill(child: _stage(scale)),
                        _HpBars(setup: _setup, state: state),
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
                Expanded(child: _Log(state: state)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: SafeArea(
                    top: false,
                    child: over ? _result() : _actions(),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stage(double scale) {
    final s = _sheets;
    if (s == null) return const ColoredBox(color: pixelBg);
    final clip = _clip;
    final hero = clip ?? s['idle']!;
    return CustomPaint(
      painter: _StagePainter(
        scale: scale,
        back: s['back']!,
        backFrame: s['back']!.info.frameAt(_idleT),
        hero: _heroGone ? null : hero,
        heroFrame: clip == null
            ? hero.info.frameAt(_idleT)
            : hero.info.frameAt(_clipT),
        monster: _monsterGone ? null : s['monster'],
        monsterFrame: s['monster']!.info.frameAt(_monsterT),
        monsterX:
            _monsterHome -
            _lunge * (_monsterHome - GameRules.heroX - 24) +
            _pushAmp * (_pushT / 0.3),
        flipMonster: !_monster.boss,
        shake: _shakeAmp * (_shakeT / _shakeLength) * sin(_shakeT * 90),
        bursts: _bursts,
        banner: _banner,
        bannerFrame: _banner?.info.frameAt(_bannerT) ?? 0,
      ),
    );
  }

  Widget _actions() {
    final e = _engine;
    final live = !_playing && _sheets != null;
    void act(BattleAction a) => _play(_ctrl.act(a));
    Widget button(BattleAction a, String label) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: FilledButton(
          onPressed: live && e.canUse(a) ? () => act(a) : null,
          child: Text(label),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            button(BattleAction.attack, '공격'),
            button(
              BattleAction.heavy,
              e.heavyCooldown > 0 ? '강공격 (${e.heavyCooldown}턴)' : '강공격',
            ),
          ],
        ),
        Row(
          children: [
            button(BattleAction.guard, '방어'),
            button(BattleAction.potion, '포션 ${e.potions}'),
          ],
        ),
      ],
    );
  }

  Widget _result() {
    final won = _engine.phase == BattlePhase.win;
    final stage = _setup.stage;
    final item = stage.equipment;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              won ? '승리! ${_engine.turn}턴' : '패배',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: won ? pixelGold : pixelRed),
            ),
            const SizedBox(height: 8),
            if (won) ...[
              Text('골드 +${stage.gold}'),
              if (item != null && !_alreadyOwned(item))
                Text('장비 획득: ${item.name}'),
              if (_settled == false) ...[
                const SizedBox(height: 4),
                const Text(
                  '보상을 저장하지 못했습니다.',
                  style: TextStyle(color: pixelRed),
                ),
                const SizedBox(height: 4),
                OutlinedButton(
                  onPressed: _settling ? null : _settle,
                  child: const Text('다시 시도'),
                ),
              ],
            ] else ...[
              const Text('에너지만 소모되었습니다. 퀘스트를 풀고 다시 도전하세요.'),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => context.go('/quest'),
                child: const Text('퀘스트로'),
              ),
            ],
            const SizedBox(height: 8),
            FilledButton(
              onPressed: won && _settled != true ? null : () => context.pop(),
              child: const Text('월드맵으로'),
            ),
          ],
        ),
      ),
    );
  }

  late final _ownedAtStart = Map<String, dynamic>.from(
    ref.read(profileProvider).value?.equipment['owned'] as Map? ?? const {},
  );

  bool _alreadyOwned(Equipment item) => _ownedAtStart.containsKey(item.id);
}

class _HpBars extends StatelessWidget {
  const _HpBars({required this.setup, required this.state});
  final BattleSetup setup;
  final BattleState state;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 8,
    right: 8,
    top: 8,
    child: Row(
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
    ),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Align(
      alignment: Alignment.topLeft,
      child: ListView(
        reverse: true,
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
    ),
  );
}

class _StagePainter extends CustomPainter {
  _StagePainter({
    required this.scale,
    required this.back,
    required this.backFrame,
    required this.hero,
    required this.heroFrame,
    required this.monster,
    required this.monsterFrame,
    required this.monsterX,
    required this.flipMonster,
    required this.shake,
    required this.bursts,
    required this.banner,
    required this.bannerFrame,
  });

  final double scale, monsterX, shake;
  final PixelSheet back;
  final PixelSheet? hero, monster, banner;
  final int backFrame, heroFrame, monsterFrame, bannerFrame;
  final bool flipMonster;
  final List<_Burst> bursts;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    final floor = GameRules.stageFloorY.toDouble();
    final dx = shake.roundToDouble();
    back.draw(canvas, backFrame, 0, 0);
    monster?.draw(
      canvas,
      monsterFrame,
      monsterX.roundToDouble() + dx,
      floor,
      flip: flipMonster,
    );
    hero?.draw(canvas, heroFrame, GameRules.heroX + dx, floor);
    for (final b in bursts) {
      b.sheet.draw(canvas, b.sheet.info.frameAt(b.t), b.x + dx, b.y);
    }
    banner?.draw(
      canvas,
      bannerFrame,
      GameRules.stageWidth / 2,
      GameRules.stageHeight / 3,
    );
  }

  @override
  bool shouldRepaint(_StagePainter old) => true;
}
