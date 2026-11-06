import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/dates.dart';
import '../../core/game_rules.dart';
import '../../core/theme.dart';
import '../../fx/pixel_fx.dart';
import '../auth/auth_providers.dart';
import '../exam/exam.dart';
import 'world.dart';

class WorldMapScreen extends ConsumerWidget {
  const WorldMapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final world = ref.watch(worldProvider);
    final progress = ref.watch(stageProgressProvider).value ?? const {};
    final energy = ref.watch(profileProvider).value?.energy ?? 0;
    return world.when(
      loading: () => const Center(child: Text('불러오는 중...')),
      error: (_, _) => _Retry(onRetry: () => ref.invalidate(worldProvider)),
      data: (w) {
        if (w.stages.isEmpty) {
          return _Retry(onRetry: () => ref.invalidate(worldProvider));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '에너지 $energy / ${GameRules.maxEnergy}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              '입장할 때마다 에너지 ${GameRules.entryEnergy}이 듭니다.',
              style: const TextStyle(color: pixelDim),
            ),
            if (w.dday case final stage?)
              if (ref.watch(examsProvider).value case final exams?)
                if (ddayExam(exams, seoulToday()) case final exam?)
                  _DdayCard(
                    exam: exam,
                    stage: stage,
                    monster: w.monsters[stage.monsterId]!.withStats(
                      ddayStats(exam.targetLevel),
                    ),
                    cleared: progress.containsKey('dday-${exam.id}'),
                    level: ref.watch(profileProvider).value?.level ?? 0,
                  ),
            for (final number in worldNames.keys) ...[
              const SizedBox(height: 16),
              Text(
                '월드 $number · ${worldNames[number]}',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: pixelGold),
              ),
              const SizedBox(height: 8),
              for (final stage in w.stages.where((s) => s.world == number))
                _StageTile(
                  stage: stage,
                  monster: w.monsters[stage.monsterId]!,
                  progress: progress[stage.id],
                  open: isUnlocked(w.stages, progress, stage),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('월드를 불러오지 못했습니다.'),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
      ],
    ),
  );
}

/// Out only on the eve of an exam, and open only at the exam's target level.
class _DdayCard extends StatelessWidget {
  const _DdayCard({
    required this.exam,
    required this.stage,
    required this.monster,
    required this.cleared,
    required this.level,
  });
  final Exam exam;
  final Stage stage;
  final Monster monster;
  final bool cleared;
  final int level;

  @override
  Widget build(BuildContext context) {
    final ready = level >= exam.targetLevel;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        child: ListTile(
          enabled: ready && !cleared,
          title: Text(
            'D-day 보스 ${monster.name}',
            style: const TextStyle(color: pixelRed),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              cleared
                  ? '격파 완료! 내일 시험을 응원합니다.'
                  : ready
                  ? '내일은 ${exam.type.label} 시험입니다. 도전하세요!'
                  : 'Lv.${exam.targetLevel} 이상이면 도전할 수 있습니다. 현재 Lv.$level',
              style: const TextStyle(color: pixelDim),
            ),
          ),
          onTap: ready && !cleared
              ? () => showDialog<void>(
                  barrierDismissible: false,
                  context: context,
                  builder: (_) => _EnterDialog(
                    stage: stage,
                    monster: monster,
                    query: '?exam=${exam.id}',
                    rewards:
                        '${ddayTitle(exam.type.label)} 칭호, '
                        '${stage.equipment?.name ?? ''}',
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _StageTile extends StatelessWidget {
  const _StageTile({
    required this.stage,
    required this.monster,
    required this.progress,
    required this.open,
  });
  final Stage stage;
  final Monster monster;
  final StageProgress? progress;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final best = progress?.bestTurns;
    final label = stage.isBoss
        ? '보스 ${monster.name}'
        : '${stage.world}-${stage.order} ${monster.name}';
    return Card(
      child: ListTile(
        enabled: open,
        title: Text(
          label,
          style: stage.isBoss && open
              ? const TextStyle(color: pixelGold)
              : null,
        ),
        trailing: Text(
          !open
              ? '잠김'
              : best == null
              ? '도전'
              : '클리어 · 최소 $best턴',
          style: const TextStyle(color: pixelDim),
        ),
        onTap: open
            ? () => showDialog<void>(
                barrierDismissible: false,
                context: context,
                builder: (_) => _EnterDialog(stage: stage, monster: monster),
              )
            : null,
      ),
    );
  }
}

class _EnterDialog extends StatefulWidget {
  const _EnterDialog({
    required this.stage,
    required this.monster,
    this.query = '',
    this.rewards,
  });
  final Stage stage;
  final Monster monster;
  final String query;

  /// Overrides the reward line built from the stage.
  final String? rewards;

  @override
  State<_EnterDialog> createState() => _EnterDialogState();
}

class _EnterDialogState extends State<_EnterDialog> {
  bool _entering = false;

  Future<void> _enter() async {
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _entering = true);
    try {
      messenger.clearSnackBars();
      await enterStage(widget.stage);
      if (!mounted) return;
      context.pop();
      unawaited(router.push('/battle/fight/${widget.stage.id}${widget.query}'));
    } on NotEnoughEnergy {
      if (!mounted) return;
      context.pop();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('에너지가 부족합니다. 퀘스트를 클리어하면 얻을 수 있습니다.'),
          action: SnackBarAction(
            label: '퀘스트',
            onPressed: () => router.go('/quest'),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _entering = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('입장하지 못했습니다. 다시 시도해 주세요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.monster;
    final s = m.stats;
    final item = widget.stage.equipment;
    return PopScope(
      canPop: !_entering,
      child: AlertDialog(
        title: Text(m.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: PixelFx(
                name: m.image,
                artWidth: 124,
                artHeight: 128,
                scale: 1,
              ),
            ),
            const SizedBox(height: 8),
            Text('HP ${s.maxHp} · 공격 ${s.atk} · 방어 ${s.def} · 민첩 ${s.spd}'),
            const SizedBox(height: 4),
            Text(
              '보상: ${widget.rewards ?? '골드 ${widget.stage.gold}${item == null ? '' : ', ${item.name}'}'}',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _entering ? null : () => context.pop(),
            child: const Text('닫기'),
          ),
          FilledButton(
            onPressed: _entering ? null : _enter,
            child: Text('입장 (에너지 ${widget.stage.energyCost})'),
          ),
        ],
      ),
    );
  }
}
