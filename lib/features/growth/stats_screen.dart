import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/game_rules.dart';
import '../../core/theme.dart';
import '../auth/auth_providers.dart';
import '../character/user_profile.dart';
import 'growth.dart';

/// Rechecks the balance on the server's copy, so two devices can't overspend.
Future<void> spendStatPoints(Stats spend) {
  final doc = userDoc(FirebaseAuth.instance.currentUser!.uid);
  return FirebaseFirestore.instance.runTransaction((tx) async {
    final profile = UserProfile.fromMap((await tx.get(doc)).data()!);
    tx.update(doc, allocateStats(profile, spend).toMap());
  });
}

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  final _spend = [0, 0, 0, 0];
  bool _saving = false;

  int get _spent => _spend.fold(0, (a, b) => a + b);

  Future<void> _apply() async {
    setState(() => _saving = true);
    try {
      await spendStatPoints(
        Stats(hp: _spend[0], atk: _spend[1], def: _spend[2], spd: _spend[3]),
      );
      if (mounted) context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('적용하지 못했습니다. 다시 시도해 주세요.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(profileProvider).value;
    if (p == null) return const Scaffold();
    final left = p.statPoints - _spent;
    return Scaffold(
      appBar: AppBar(title: const Text('스탯 분배')),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    '남은 포인트 $left',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(color: pixelGold),
                  ),
                  const SizedBox(height: 16),
                  for (final (i, label) in statLabels.indexed)
                    _StatRow(
                      label: label,
                      gain: GameRules.statPointGain[i],
                      points: p.statPoints,
                      value: p.stats.values[i],
                      added: _spend[i] * GameRules.statPointGain[i],
                      onAdd: left > 0
                          ? () => setState(() => _spend[i]++)
                          : null,
                      onRemove: _spend[i] > 0
                          ? () => setState(() => _spend[i]--)
                          : null,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: FilledButton(
                onPressed: _spent > 0 && left >= 0 && !_saving ? _apply : null,
                child: const Text('적용'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A stat with its - and + buttons. Spending a point pops the number and
/// grows the bar, which is full when every point goes here.
class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.label,
    required this.gain,
    required this.points,
    required this.value,
    required this.added,
    required this.onAdd,
    required this.onRemove,
  });
  final String label;
  final int gain, points, value, added;
  final VoidCallback? onAdd, onRemove;

  Widget _button(String tip, IconData icon, VoidCallback? onPressed) => Tooltip(
    message: tip,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
      ),
      onPressed: onPressed,
      child: Icon(icon, size: 18),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final pop = Duration(milliseconds: still ? 0 : 180);
    final full = value + points * gain;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text('$label (1포인트 +$gain)')),
              AnimatedSwitcher(
                duration: pop,
                transitionBuilder: (child, a) => ScaleTransition(
                  scale: Tween(begin: 1.5, end: 1.0).animate(a),
                  child: child,
                ),
                layoutBuilder: (current, _) => current ?? const SizedBox(),
                child: Text(
                  added > 0 ? '${value + added} (+$added)' : '$value',
                  key: ValueKey(added),
                  style: TextStyle(color: added > 0 ? pixelGold : pixelText),
                ),
              ),
              const SizedBox(width: 12),
              _button('$label 줄이기', Icons.remove, onRemove),
              const SizedBox(width: 8),
              _button('$label 올리기', Icons.add, onAdd),
            ],
          ),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: full == 0 ? 0 : (value + added) / full),
              duration: pop,
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                color: added > 0 ? pixelGold : pixelDim,
                backgroundColor: pixelLine,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
