import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'pixel_sheet.dart';

/// Art pixels to logical pixels, so one art pixel is a whole number of device pixels.
double artScale(BuildContext context, double width, int artWidth) {
  final dpr = MediaQuery.devicePixelRatioOf(context);
  final n = (width * dpr / artWidth).floor().clamp(1, 64);
  return n / dpr;
}

/// Calls [onTick] with seconds elapsed since the last frame.
mixin FrameTicker<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  void onTick(double dt);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final dt = (now - _last).inMicroseconds / 1e6;
      _last = now;
      setState(() => onTick(dt));
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Plays one sheet on a loop, feet at the bottom centre of a box [artWidth] x [artHeight].
class PixelFx extends StatefulWidget {
  const PixelFx({
    super.key,
    required this.name,
    required this.artWidth,
    required this.artHeight,
    required this.scale,
  });

  final String name;
  final int artWidth, artHeight;
  final double scale;

  @override
  State<PixelFx> createState() => _PixelFxState();
}

class _PixelFxState extends State<PixelFx>
    with SingleTickerProviderStateMixin, FrameTicker {
  PixelSheet? _sheet;
  double _t = 0;

  @override
  void initState() {
    super.initState();
    _loadSheet();
  }

  @override
  void didUpdateWidget(PixelFx old) {
    super.didUpdateWidget(old);
    if (old.name != widget.name) _loadSheet();
  }

  Future<void> _loadSheet() async {
    final sheet = await PixelSheet.load(widget.name);
    if (mounted) setState(() => _sheet = sheet);
  }

  @override
  void onTick(double dt) => _t += dt;

  @override
  Widget build(BuildContext context) {
    final sheet = _sheet;
    return SizedBox(
      width: widget.artWidth * widget.scale,
      height: widget.artHeight * widget.scale,
      child: sheet == null
          ? null
          : ClipRect(
              child: CustomPaint(
                painter: _SinglePainter(
                  sheet,
                  sheet.info.frameAt(_t),
                  widget.scale,
                  widget.artWidth / 2,
                  widget.artHeight - 2,
                ),
              ),
            ),
    );
  }
}

class _SinglePainter extends CustomPainter {
  _SinglePainter(this.sheet, this.frame, this.scale, this.x, this.y);
  final PixelSheet sheet;
  final int frame;
  final double scale, x, y;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(scale);
    sheet.draw(canvas, frame, x, y);
  }

  @override
  bool shouldRepaint(_SinglePainter old) =>
      old.frame != frame || old.sheet != sheet || old.scale != scale;
}
