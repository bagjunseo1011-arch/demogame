import 'package:flutter/material.dart';

/// A hero's picture, kept crisp at any size.
class HeroSprite extends StatelessWidget {
  const HeroSprite(this.sprite, {super.key, required this.height});
  final String sprite;
  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/heroes/$sprite.png',
    height: height,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.none,
    isAntiAlias: false,
  );
}
