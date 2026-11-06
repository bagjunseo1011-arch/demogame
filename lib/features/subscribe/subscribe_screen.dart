import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../auth/auth_providers.dart';

Future<void> _setPremium(bool on) =>
    userDoc(FirebaseAuth.instance.currentUser!.uid).update({'isPremium': on});

/// Only flips a flag: price and payment are still undecided.
class SubscribeScreen extends ConsumerStatefulWidget {
  const SubscribeScreen({super.key});

  @override
  ConsumerState<SubscribeScreen> createState() => _SubscribeScreenState();
}

class _SubscribeScreenState extends ConsumerState<SubscribeScreen> {
  bool _saving = false;

  Future<void> _toggle(bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await _setPremium(on);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('변경하지 못했습니다. 다시 시도해 주세요.')),
      );
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final premium = ref.watch(profileProvider).value?.isPremium ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('구독')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            premium ? '구독 중입니다' : '월 구독으로 더 깊이 공부하세요',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: pixelGold),
          ),
          const SizedBox(height: 12),
          const Text('AI 맞춤 해설: 틀린 문제를 내 답에 맞춰 설명합니다.'),
          const SizedBox(height: 4),
          const Text(
            '추가 문제와 특별 콘텐츠는 준비 중입니다.',
            style: TextStyle(color: pixelDim),
          ),
          const SizedBox(height: 16),
          const Text(
            '결제 기능이 아직 없어 요금은 청구되지 않습니다. 해지해도 진행 데이터는 그대로입니다.',
            style: TextStyle(color: pixelDim),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : () => _toggle(!premium),
            child: Text(premium ? '구독 해지' : '구독하기'),
          ),
        ],
      ),
    );
  }
}
