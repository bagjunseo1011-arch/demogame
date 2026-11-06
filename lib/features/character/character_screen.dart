import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/dates.dart';
import '../../core/game_rules.dart';
import '../../core/notifications.dart';
import '../../core/theme.dart';
import '../../fx/pixel_fx.dart';
import '../auth/auth_providers.dart';
import '../exam/exam.dart';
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
              name: 'hero_${p.job.id}_idle',
              artWidth: 64,
              artHeight: 72,
              scale: artScale(context, box.maxWidth.clamp(0, 200), 64),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Lv.${p.level} ${p.job.label}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: pixelGold),
          ),
          if (p.titles.isNotEmpty)
            Text(p.titles.last, textAlign: TextAlign.center),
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
                    child: SizedBox(
                      height: 220,
                      child: _StatRadar(p.battleStats),
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final (i, label) in statLabels.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(label),
                          Text(
                            p.gearBonus.values[i] > 0
                                ? '${p.battleStats.values[i]} '
                                      '(장비 +${p.gearBonus.values[i]})'
                                : '${p.stats.values[i]}',
                          ),
                        ],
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
          const SizedBox(height: 12),
          for (final slot in equipmentSlots.keys) _SlotTile(p, slot),
          const SizedBox(height: 12),
          const _NotificationSwitch(),
          Card(
            child: SwitchListTile(
              title: const Text('소리'),
              value: p.soundOn,
              onChanged: (on) =>
                  userDoc(FirebaseAuth.instance.currentUser!.uid)
                      .update({'soundOn': on})
                      .ignore(),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => context.push('/subscribe'),
            child: Text(p.isPremium ? '구독 중' : '구독 안내'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () =>
                showLicensePage(context: context, applicationName: '스터디 퀘스트'),
            child: const Text('오픈소스 라이선스'),
          ),
          const SizedBox(height: 8),
          const OutlinedButton(onPressed: _signOut, child: Text('로그아웃')),
        ],
      ),
    );
  }
}

Future<void> _signOut() async {
  await disableNotifications();
  await FirebaseAuth.instance.signOut();
}

Future<void> _equip(String slot, String? id) =>
    userDoc(FirebaseAuth.instance.currentUser!.uid)
        .update({'equipment.$slot': id});

class _SlotTile extends StatelessWidget {
  const _SlotTile(this.profile, this.slot);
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
    return Card(
      child: ListTile(
        title: Text(equipmentSlots[slot]!),
        trailing: Text(
          item == null ? '비어 있음' : '${item.name} (${_bonusText(item)})',
          style: const TextStyle(color: pixelDim),
        ),
        onTap: () => _pick(context),
      ),
    );
  }
}

String _bonusText(Equipment item) => [
  for (final (i, label) in statLabels.indexed)
    if (item.bonus.values[i] > 0) '$label +${item.bonus.values[i]}',
].join(', ');

class _NotificationSwitch extends ConsumerStatefulWidget {
  const _NotificationSwitch();

  @override
  ConsumerState<_NotificationSwitch> createState() =>
      _NotificationSwitchState();
}

class _NotificationSwitchState extends ConsumerState<_NotificationSwitch> {
  bool? _on;

  @override
  void initState() {
    super.initState();
    notificationsEnabled().then((on) {
      if (mounted) setState(() => _on = on);
    });
  }

  Future<void> _toggle(bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final exams = ref.read(examsProvider).value ?? const <Exam>[];
    final enabled = on
        ? await enableNotifications(exams)
        : await disableNotifications().then((_) => false);
    if (!mounted) return;
    setState(() => _on = enabled);
    if (on && !enabled) {
      messenger.showSnackBar(
        const SnackBar(content: Text('기기 설정에서 알림을 허용해 주세요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: SwitchListTile(
      title: const Text('학습 알림'),
      subtitle: const Text('매일 20시, 시험 전날', style: TextStyle(color: pixelDim)),
      value: _on ?? false,
      onChanged: _on == null ? null : _toggle,
    ),
  );
}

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
