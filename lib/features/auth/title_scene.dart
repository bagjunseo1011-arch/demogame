import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/game_rules.dart';
import '../../core/theme.dart';
import '../../fx/pixel_fx.dart';
import '../../fx/pixel_sheet.dart';

const _looks = [
  'knight_m',
  'mage_f',
  'archer_m',
  'knight_f',
  'mage_m',
  'archer_f',
];

/// One round of the title loop: idle, then a swing at the slime.
const _round = 3.2;
const _swingAt = 2.0;
const _hitAt = _swingAt + 0.45;

/// The title card: the meadow at dusk, a hero who changes every round and
/// strikes a slime, on a card that slowly tilts in 3D.
class TitleScene extends StatefulWidget {
  const TitleScene({super.key});

  @override
  State<TitleScene> createState() => _TitleSceneState();
}

class _TitleSceneState extends State<TitleScene>
    with SingleTickerProviderStateMixin, FrameTicker {
  Map<String, PixelSheet>? _sheets;
  double _t = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final names = [
      'meadow',
      'slime',
      'hit-spark',
      for (final look in _looks) ...[
        'hero_${look}_idle',
        'hero_${look}_attack',
      ],
    ];
    final sheets = await Future.wait(names.map(PixelSheet.load));
    if (mounted) setState(() => _sheets = Map.fromIterables(names, sheets));
  }

  @override
  void onTick(double dt) => _t += min(dt, 0.1);

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final tilt = reduceMotion ? 0.0 : _t;
    return LayoutBuilder(
      builder: (context, box) {
        final scale = artScale(context, box.maxWidth, GameRules.stageWidth);
        final card = Container(
          width: GameRules.stageWidth * scale,
          height: GameRules.stageHeight * scale,
          decoration: const BoxDecoration(
            color: pixelPanel,
            border: Border.fromBorderSide(
              BorderSide(color: pixelLine, width: 2),
            ),
            boxShadow: pixelShadow,
          ),
          child: _sheets == null
              ? null
              : CustomPaint(painter: _ScenePainter(_sheets!, _t, scale)),
        );
        return Center(
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateX(0.05 * cos(tilt * 0.7))
              ..rotateY(0.09 * sin(tilt * 0.5)),
            child: card,
          ),
        );
      },
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.s, this.t, this.scale);
  final Map<String, PixelSheet> s;
  final double t, scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    final floor = GameRules.stageFloorY.toDouble();
    final round = (t / _round).floor();
    final r = t - round * _round;
    final look = _looks[round % _looks.length];

    final back = s['meadow']!;
    back.draw(canvas, back.info.frameAt(t), 0, 0);

    // The slime is knocked back a little when the blow lands.
    final sinceHit = r - _hitAt;
    final knock = sinceHit >= 0 && sinceHit < 0.3
        ? 4 * (1 - sinceHit / 0.3)
        : 0;
    final slime = s['slime']!;
    slime.draw(
      canvas,
      slime.info.frameAt(t),
      (GameRules.monsterX + knock).roundToDouble(),
      floor,
      flip: true,
    );

    final swinging = r >= _swingAt;
    final body = s['hero_${look}_${swinging ? 'attack' : 'idle'}']!;
    body.draw(
      canvas,
      body.info.frameAt(swinging ? r - _swingAt : t),
      GameRules.heroX.toDouble(),
      floor,
    );

    if (sinceHit >= 0) {
      final spark = s['hit-spark']!;
      spark.draw(
        canvas,
        spark.info.frameAt(sinceHit),
        GameRules.monsterX - 10,
        floor - 14,
      );
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => true;
}

/// A title that stands out of the page: stacked darker copies below the gold
/// face, bobbing gently.
class ExtrudedTitle extends StatefulWidget {
  const ExtrudedTitle(this.text, {super.key, this.size = 36});
  final String text;
  final double size;

  @override
  State<ExtrudedTitle> createState() => _ExtrudedTitleState();
}

class _ExtrudedTitleState extends State<ExtrudedTitle>
    with SingleTickerProviderStateMixin, FrameTicker {
  double _t = 0;

  @override
  void onTick(double dt) => _t += min(dt, 0.1);

  @override
  Widget build(BuildContext context) {
    const depth = 6;
    final bob = MediaQuery.disableAnimationsOf(context)
        ? 0.0
        : (sin(_t * 2) * 3).roundToDouble();
    TextStyle style(Color c) => TextStyle(
      fontSize: widget.size,
      color: c,
      fontFamily: 'Galmuri11',
      height: 1,
    );
    return Semantics(
      header: true,
      label: widget.text,
      child: ExcludeSemantics(
        child: Transform.translate(
          offset: Offset(0, bob),
          child: Stack(
            children: [
              for (var i = depth; i >= 1; i--)
                Transform.translate(
                  offset: Offset(i * 0.5, i.toDouble()),
                  child: Text(
                    widget.text,
                    style: style(
                      Color.lerp(
                        const Color(0xFF3A2410),
                        const Color(0xFFB07A22),
                        (depth - i) / depth,
                      )!,
                    ),
                  ),
                ),
              Text(widget.text, style: style(pixelGold)),
            ],
          ),
        ),
      ),
    );
  }
}
