import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/notifications.dart';
import '../../core/theme.dart';
import '../auth/auth_providers.dart';
import '../exam/exam.dart';

/// The settings tab: reminders, sound, licences and signing out.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider).value;
    if (p == null) return const SizedBox.shrink();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('설정', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        const _NotificationSwitch(),
        const SizedBox(height: 8),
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
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () =>
              showLicensePage(context: context, applicationName: '스터디 퀘스트'),
          child: const Text('오픈소스 라이선스'),
        ),
        const SizedBox(height: 8),
        const OutlinedButton(onPressed: _signOut, child: Text('로그아웃')),
      ],
    );
  }
}

Future<void> _signOut() async {
  try {
    await disableNotifications();
  } catch (_) {
    // a notification fault must not keep anyone signed in
  }
  await FirebaseAuth.instance.signOut();
}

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
