import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../auth/auth_providers.dart';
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
    return Scaffold(
      appBar: AppBar(title: const Text('기술')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '기술 포인트 ${p.skillPoints}',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: pixelGold),
          ),
          const SizedBox(height: 4),
          const Text(
            '레벨이 오를 때마다 기술 포인트 1개를 받습니다. 기술도 문제를 맞혀야 발동합니다.',
            style: TextStyle(color: pixelDim),
          ),
          const SizedBox(height: 12),
          for (final s in skillsOf(p.job.id))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  title: Text('${s.name} · Lv.${s.level}'),
                  subtitle: Text(
                    s.summary,
                    style: const TextStyle(color: pixelDim),
                  ),
                  trailing: p.skills.contains(s.id)
                      ? const Text('배움', style: TextStyle(color: pixelGreen))
                      : ready.contains(s)
                      ? Semantics(
                          label: '${s.name} 배우기',
                          button: true,
                          excludeSemantics: true,
                          child: FilledButton(
                            onPressed: _saving == null ? () => _learn(s) : null,
                            child: const Text('배우기'),
                          ),
                        )
                      : Text(
                          p.level < s.level ? 'Lv.${s.level} 필요' : '포인트 필요',
                          style: const TextStyle(color: pixelDim),
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
