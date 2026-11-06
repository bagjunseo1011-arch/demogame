import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/game_rules.dart';
import '../../core/theme.dart';
import '../../fx/pixel_fx.dart';
import '../../fx/pixel_sheet.dart';

/// Debug only: proves the sheets line up and the hit lands in sync.
class BattlePreviewScreen extends StatefulWidget {
  const BattlePreviewScreen({super.key});

  @override
  State<BattlePreviewScreen> createState() => _BattlePreviewScreenState();
}

class _BattlePreviewScreenState extends State<BattlePreviewScreen>
    with SingleTickerProviderStateMixin, FrameTicker {
  PixelSheet? _idle, _slash, _slime;
  double _heroT = 0, _slimeT = 0, _freeze = 0, _shakeT = 0, _pushT = 0;
  bool _attacking = false;
  SheetHit? _pendingHit;

  @override
  void initState() {
    super.initState();
    Future.wait([
      PixelSheet.load('hero_azure_idle'),
      PixelSheet.load('hero_azure_sword-slash'),
      PixelSheet.load('slime'),
    ]).then((s) {
      if (mounted) {
        setState(() {
          _idle = s[0];
          _slash = s[1];
          _slime = s[2];
        });
      }
    });
  }

  void _attack() {
    setState(() {
      _attacking = true;
      _heroT = 0;
      _pendingHit = _slash!.info.hits.first;
    });
  }

  @override
  void onTick(double dt) {
    if (_slime == null) return;
    _heroT += dt;
    _shakeT = max(0, _shakeT - dt);
    _pushT = max(0, _pushT - dt);
    // The hero's sheet has the freeze baked in, so only the monster stops here.
    if (_freeze > 0) {
      _freeze = max(0, _freeze - dt);
      if (_freeze == 0) _pushT = 0.3;
    } else {
      _slimeT += dt;
    }
    final hit = _pendingHit;
    if (_attacking) {
      if (hit != null && _slash!.info.frameAt(_heroT) >= hit.frame) {
        _pendingHit = null;
        _freeze = hit.freeze;
        _shakeT = hit.shake;
      }
      if (_heroT >= _slash!.info.seconds) {
        _attacking = false;
        _heroT = 0;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('전투 미리보기')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final scale = artScale(context, box.maxWidth, GameRules.stageWidth);
            final ready = _slime != null;
            final hit = ready ? _slash!.info.hits.first : null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: SizedBox(
                    width: GameRules.stageWidth * scale,
                    height: GameRules.stageHeight * scale,
                    child: ready
                        ? CustomPaint(
                            painter: _StagePainter(
                              scale: scale,
                              hero: _attacking ? _slash! : _idle!,
                              heroFrame: (_attacking ? _slash! : _idle!).info
                                  .frameAt(_heroT),
                              slime: _slime!,
                              slimeFrame: _slime!.info.frameAt(_slimeT),
                              shake: hit!.shake == 0
                                  ? 0
                                  : hit.amp *
                                        (_shakeT / hit.shake) *
                                        sin(_shakeT * 90),
                              push: hit.push * (_pushT / 0.3),
                            ),
                          )
                        : const ColoredBox(color: pixelBg),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: FilledButton(
                    onPressed: ready && !_attacking ? _attack : null,
                    child: const Text('공격'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StagePainter extends CustomPainter {
  _StagePainter({
    required this.scale,
    required this.hero,
    required this.heroFrame,
    required this.slime,
    required this.slimeFrame,
    required this.shake,
    required this.push,
  });

  final double scale, shake, push;
  final PixelSheet hero, slime;
  final int heroFrame, slimeFrame;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 180, 150),
      Paint()..color = const Color(0xFF17142A),
    );
    final floor = GameRules.stageFloorY.toDouble();
    canvas.drawRect(
      Rect.fromLTWH(0, floor, 180, 150 - floor),
      Paint()..color = const Color(0xFF242038),
    );
    final dx = shake.roundToDouble();
    slime.draw(
      canvas,
      slimeFrame,
      GameRules.monsterX + dx + push.roundToDouble(),
      floor,
      flip: true,
    );
    hero.draw(canvas, heroFrame, GameRules.heroX + dx, floor);
  }

  @override
  bool shouldRepaint(_StagePainter old) => true;
}
