import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../auth/auth_providers.dart';
import '../battle/skill_icon.dart';
import '../battle/skills.dart';
import '../character/user_profile.dart';

/// Rechecks on the server's copy, so two devices can't spend a point twice.
Future<void> saveLearnedSkill(String id) {
  final doc = userDoc(FirebaseAuth.instance.currentUser!.uid);
  return FirebaseFirestore.instance.runTransaction((tx) async {
    final profile = UserProfile.fromMap((await tx.get(doc)).data()!);
    final next = learnSkill(profile, id);
    tx.update(doc, {'skills': next.skills, 'skillPoints': next.skillPoints});
  });
}

/// The job's six skills: learned, ready to learn, or waiting for a level.
class SkillsScreen extends ConsumerStatefulWidget {
  const SkillsScreen({super.key});

  @override
  ConsumerState<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends ConsumerState<SkillsScreen> {
  String? _saving;

  Future<void> _learn(Skill skill) async {
    setState(() => _saving = skill.id);
    try {
      await saveLearnedSkill(skill.id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('배우지 못했습니다. 다시 시도해 주세요.')));
      }
    }
    if (mounted) setState(() => _saving = null);
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(profileProvider).value;
    if (p == null) return const Scaffold();
    final ready = learnable(p);
    final all = skillsOf(p.job.id);
    return Scaffold(
      appBar: AppBar(title: const Text('기술 배우기')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PixelPanel(
            border: pixelGold,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${p.job.label} · Lv ${p.level}',
                        style: const TextStyle(color: pixelDim),
                      ),
                      const SizedBox(height: 4),
                      const Text('보유 기술 포인트'),
                      const SizedBox(height: 4),
                      const Text(
                        '레벨업할 때마다 1P를 얻어요',
                        style: TextStyle(color: pixelDim),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${p.skillPoints}P',
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(color: pixelGold),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: Text('${p.job.label} 기술')),
              Text(
                '${learnedSkills(p).length}/${all.length} 습득',
                style: const TextStyle(color: pixelDim),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final s in all)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SkillCard(
                skill: s,
                learned: p.skills.contains(s.id),
                locked: p.level < s.level,
                ready: ready.contains(s),
                onLearn: ready.contains(s) && _saving == null
                    ? () => _learn(s)
                    : null,
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            '기술을 배울 때 1P를 써요. 기술도 문제를 맞혀야 발동합니다.',
            style: TextStyle(color: pixelDim),
          ),
        ],
      ),
    );
  }
}

/// One skill: what it does and costs, and whether it can be learned.
class _SkillCard extends StatelessWidget {
  const _SkillCard({
    required this.skill,
    required this.learned,
    required this.locked,
    required this.ready,
    required this.onLearn,
  });
  final Skill skill;
  final bool learned, locked, ready;
  final VoidCallback? onLearn;

  @override
  Widget build(BuildContext context) => PixelPanel(
    border: ready ? pixelGold : pixelLine,
    color: locked ? pixelBg : pixelPanel,
    padding: const EdgeInsets.all(12),
    shadow: false,
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          color: pixelLine,
          child: Icon(
            skillIcon(skill),
            size: 22,
            color: locked ? pixelDim : pixelGold,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                skill.name,
                style: TextStyle(color: locked ? pixelDim : pixelText),
              ),
              const SizedBox(height: 4),
              Text(skillEffect(skill), style: const TextStyle(color: pixelDim)),
              const SizedBox(height: 2),
              Text(skillCost(skill), style: const TextStyle(color: pixelDim)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (learned)
          const Text('배움', style: TextStyle(color: pixelGreen))
        else if (locked)
          Semantics(
            label: 'Lv ${skill.level} 해금',
            excludeSemantics: true,
            child: Row(
              children: [
                const Icon(Icons.lock_outline, size: 16, color: pixelDim),
                const SizedBox(width: 4),
                Text(
                  'Lv ${skill.level}',
                  style: const TextStyle(color: pixelDim),
                ),
              ],
            ),
          )
        else
          FilledButton(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(48, 48),
            ),
            onPressed: onLearn,
            child: Text('배우기 1P', semanticsLabel: '${skill.name} 배우기'),
          ),
      ],
    ),
  );
}
