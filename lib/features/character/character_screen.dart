import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/dates.dart';
import '../../core/game_rules.dart';
import '../../core/theme.dart';
import '../auth/auth_providers.dart';
import '../../fx/pixel_fx.dart';
import '../battle/skills.dart';
import 'user_profile.dart';

/// The character tab: the hero, level and stats, equipment and skills.
/// Reminders, sound and signing out live in the settings tab.
class CharacterScreen extends ConsumerWidget {
  const CharacterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider).value;
    if (p == null) return const SizedBox.shrink();
    final need = GameRules.expToLevelUp(p.level);
    final scale = artScale(context, MediaQuery.sizeOf(context).width, 130);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // a shadow under the feet keeps the hero standing on something
              Container(
                width: 44 * scale,
                height: 6 * scale,
                margin: EdgeInsets.only(bottom: 7 * scale),
                decoration: const ShapeDecoration(
                  color: Color(0x66000000),
                  shape: OvalBorder(),
                ),
              ),
              PixelFx(
                name: 'hero_${p.sprite}_idle',
                artWidth: 130,
                // the sheet's headroom is for swings; idling needs none
                artHeight: 68,
                origin: const Offset(60, 60),
                scale: scale,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (p.name.isNotEmpty)
          Text(
            p.name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
        const SizedBox(height: 4),
        Text(
          [
            'Lv.${p.level} ${p.job.label}',
            if (p.titles.isNotEmpty) p.titles.last,
          ].join(' · '),
          textAlign: TextAlign.center,
          style: const TextStyle(color: pixelDim),
        ),
        const SizedBox(height: 16),
        Text('EXP ${p.exp} / $need', style: const TextStyle(color: pixelDim)),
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
            Text('골드 ${p.gold}', style: const TextStyle(color: pixelGold)),
            Text('연속 출석 ${p.streakOn(seoulToday())}일'),
          ],
        ),
        const SizedBox(height: 16),
        ExcludeSemantics(
          child: SizedBox(height: 200, child: _StatRadar(p.battleStats)),
        ),
        const SizedBox(height: 24),
        PixelPanel(
          border: pixelGold,
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Column(
            children: [
              for (final (i, label) in statLabels.indexed)
                _Row(
                  '$label ${p.battleStats.values[i]}',
                  p.gearBonus.values[i] > 0
                      ? '장비 +${p.gearBonus.values[i]}'
                      : '',
                ),
              const Divider(color: pixelLine, height: 16),
              for (final slot in equipmentSlots.keys) _SlotRow(p, slot),
            ],
          ),
        ),
        if (p.statPoints > 0) ...[
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => context.push('/character/stats'),
            child: Text('스탯 포인트 ${p.statPoints} 분배'),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: const Text('기술'),
            subtitle: Text(
              learnedSkills(p).map((s) => s.name).join(', '),
              style: const TextStyle(color: pixelDim),
            ),
            trailing: Text(
              learnable(p).isNotEmpty ? '배우기 ${p.skillPoints}' : '보기',
              style: const TextStyle(color: pixelGold),
            ),
            onTap: () => context.push('/character/skills'),
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.left, this.right);
  final String left, right;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(left)),
        Text(right, style: const TextStyle(color: pixelDim)),
        const SizedBox(width: 8),
      ],
    ),
  );
}

Future<void> _equip(String slot, String? id) =>
    userDoc(FirebaseAuth.instance.currentUser!.uid)
        .update({'equipment.$slot': id});

class _SlotRow extends StatelessWidget {
  const _SlotRow(this.profile, this.slot);
  final UserProfile profile;
  final String slot;

  Future<void> _pick(BuildContext context) async {
    final items = profile.owned.values.where((e) => e.slot == slot).toList();
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (items.isEmpty) const ListTile(title: Text('보유한 장비가 없습니다.')),
            for (final item in items)
              ListTile(
                title: Text(item.name),
                subtitle: Text(_bonusText(item)),
                trailing: profile.equipped(slot)?.id == item.id
                    ? const Text('착용 중')
                    : null,
                onTap: () {
                  context.pop();
                  _equip(slot, item.id).ignore();
                },
              ),
            if (profile.equipped(slot) != null)
              ListTile(
                title: const Text('해제'),
                onTap: () {
                  context.pop();
                  _equip(slot, null).ignore();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = profile.equipped(slot);
    return InkWell(
      onTap: () => _pick(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          child: _Row(
            equipmentSlots[slot]!,
            item == null ? '비어 있음' : '${item.name} (${_bonusText(item)})',
          ),
        ),
      ),
    );
  }
}

String _bonusText(Equipment item) => [
  for (final (i, label) in statLabels.indexed)
    if (item.bonus.values[i] > 0) '$label +${item.bonus.values[i]}',
].join(', ');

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
