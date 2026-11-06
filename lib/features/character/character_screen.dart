import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/dates.dart';
import '../../core/game_rules.dart';
import '../../core/theme.dart';
import '../../fx/pixel_fx.dart';
import '../auth/auth_providers.dart';
import 'user_profile.dart';

class CharacterScreen extends ConsumerWidget {
  const CharacterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider).value;
    if (p == null) return const SizedBox.shrink();
    final need = GameRules.expToLevelUp(p.level);
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: PixelFx(
              name: 'hero_${p.look}_idle',
              artWidth: 64,
              artHeight: 72,
              scale: artScale(context, box.maxWidth.clamp(0, 200), 64),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Lv.${p.level}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: pixelGold),
          ),
          const SizedBox(height: 12),
          Text('EXP ${p.exp} / $need'),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: p.exp / need,
            minHeight: 8,
            color: pixelGold,
            backgroundColor: pixelLine,
            semanticsLabel: '경험치',
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('골드 ${p.gold}'),
              Text('에너지 ${p.energy}/${GameRules.maxEnergy}'),
              Text('연속 출석 ${p.streakOn(seoulToday())}일'),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  ExcludeSemantics(
                    child: SizedBox(height: 220, child: _StatRadar(p.stats)),
                  ),
                  const SizedBox(height: 16),
                  for (final (i, label) in statLabels.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [Text(label), Text('${p.stats.values[i]}')],
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (p.statPoints > 0) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.push('/character/stats'),
              child: Text('스탯 포인트 ${p.statPoints} 분배'),
            ),
          ],
          const SizedBox(height: 24),
          const OutlinedButton(onPressed: _signOut, child: Text('로그아웃')),
        ],
      ),
    );
  }
}

void _signOut() => FirebaseAuth.instance.signOut();

class _StatRadar extends StatelessWidget {
  const _StatRadar(this.stats);
  final Stats stats;

  @override
  Widget build(BuildContext context) {
    // Health starts ten times higher than the rest; scale it to share the axes.
    final points = [
      stats.hp / 10,
      for (final v in stats.values.skip(1)) v.toDouble(),
    ];
    return RadarChart(
      RadarChartData(
        radarShape: RadarShape.polygon,
        radarBackgroundColor: Colors.transparent,
        radarBorderData: const BorderSide(color: pixelLine),
        gridBorderData: const BorderSide(color: pixelLine),
        tickBorderData: const BorderSide(color: pixelLine),
        tickCount: 3,
        ticksTextStyle: const TextStyle(
          color: Colors.transparent,
          fontSize: 10,
        ),
        titleTextStyle: const TextStyle(color: pixelText, fontSize: 13),
        getTitle: (i, _) => RadarChartTitle(text: statLabels[i]),
        dataSets: [
          RadarDataSet(
            dataEntries: [for (final v in points) RadarEntry(value: v)],
            fillColor: pixelGold.withValues(alpha: 0.3),
            borderColor: pixelGold,
            borderWidth: 2,
            entryRadius: 3,
          ),
        ],
      ),
    );
  }
}
