import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// One hit in a pixelfx act. `frame` is where the blow lands in the sheet.
class SheetHit {
  const SheetHit({
    required this.frame,
    required this.freeze,
    required this.shake,
    required this.amp,
    required this.push,
  });
  final int frame;
  final double freeze, shake, amp, push;
}

/// The timing of a pixelfx sheet, read from its JSON.
class SheetInfo {
  const SheetInfo({
    required this.frames,
    required this.columns,
    required this.width,
    required this.height,
    required this.pivotX,
    required this.pivotY,
    required this.fps,
    required this.loop,
    this.hits = const [],
  });

  factory SheetInfo.fromJson(Map<String, dynamic> json) {
    final p = (json['meta'] as Map)['pixelfx'] as Map;
    final size = p['frameSize'] as List, pivot = p['pivot'] as List;
    final fps = (p['fps'] as num).toDouble();
    final act = p['act'] as Map?;
    final windup = (act?['windup'] as num?)?.toDouble() ?? 0;
    return SheetInfo(
      frames: p['frames'] as int,
      columns: p['columns'] as int,
      width: size[0] as int,
      height: size[1] as int,
      pivotX: pivot[0] as int,
      pivotY: pivot[1] as int,
      fps: fps,
      loop: p['loop'] as bool,
      hits: [
        for (final h in (act?['hits'] as List?) ?? const [])
          SheetHit(
            frame: ((windup + (h['t'] as num)) * fps).round(),
            freeze: (h['freeze'] as num).toDouble(),
            shake: (h['shake'] as num).toDouble(),
            amp: (h['amp'] as num).toDouble(),
            push: ((h['push'] as num?) ?? 0).toDouble(),
          ),
      ],
    );
  }

  final int frames, columns, width, height, pivotX, pivotY;
  final double fps;
  final bool loop;
  final List<SheetHit> hits;

  double get seconds => frames / fps;

  /// The frame shown [t] seconds in. One-shots hold their last frame.
  int frameAt(double t) {
    final i = (t * fps).floor();
    return loop ? i % frames : i.clamp(0, frames - 1);
  }
}

class PixelSheet {
  PixelSheet(this.image, this.info);
  final ui.Image image;
  final SheetInfo info;

  static final _cache = <String, Future<PixelSheet>>{};

  /// [name] is a file in assets/fx without its extension.
  static Future<PixelSheet> load(String name) => _cache[name] ??= _load(name);

  static Future<PixelSheet> _load(String name) async {
    final json = jsonDecode(
      await rootBundle.loadString('assets/fx/$name.json'),
    );
    final bytes = await rootBundle.load('assets/fx/$name.png');
    final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
    final image = (await codec.getNextFrame()).image;
    return PixelSheet(image, SheetInfo.fromJson(json as Map<String, dynamic>));
  }

  /// Draws [frame] with its pivot at (x, y), on an art-pixel canvas.
  void draw(
    ui.Canvas canvas,
    int frame,
    double x,
    double y, {
    bool flip = false,
  }) {
    final i = info;
    final src = ui.Rect.fromLTWH(
      (frame % i.columns) * i.width.toDouble(),
      (frame ~/ i.columns) * i.height.toDouble(),
      i.width.toDouble(),
      i.height.toDouble(),
    );
    canvas.save();
    canvas.translate(x, y);
    if (flip) canvas.scale(-1, 1);
    canvas.drawImageRect(
      image,
      src,
      ui.Rect.fromLTWH(
        -i.pivotX.toDouble(),
        -i.pivotY.toDouble(),
        i.width.toDouble(),
        i.height.toDouble(),
      ),
      ui.Paint()
        ..filterQuality = ui.FilterQuality.none
        ..isAntiAlias = false,
    );
    canvas.restore();
  }
}
