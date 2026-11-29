import 'package:flutter/material.dart';

import 'skills.dart';

/// The picture on a skill's tile: what the skill does at a glance.
IconData skillIcon(Skill s) => switch (s.effect) {
  SkillEffect.guard => Icons.shield_outlined,
  SkillEffect.bleed => Icons.water_drop_outlined,
  SkillEffect.heal => Icons.favorite_border,
  SkillEffect.none => s.hard ? Icons.auto_awesome : Icons.bolt,
};

/// "쉬운 문제 · 쿨 2턴": the question a skill asks and how long it rests.
String skillCost(Skill s) => '${s.hard ? '어려운' : '쉬운'} 문제 · 쿨 ${s.cooldown}턴';

/// What a skill does, without its cost: "피해 ×1.3 · 출혈 3턴 (공격력의 40%)".
String skillEffect(Skill s) => s.summary
    .split(' · ')
    .where((part) => !part.startsWith('쿨타임') && part != '어려운 문제')
    .join(' · ');
