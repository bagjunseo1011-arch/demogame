import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_providers.dart';
import '../features/auth/login_screen.dart';
import '../features/character/create_character_screen.dart';
import '../features/character/user_profile.dart';
import '../features/debug/battle_preview_screen.dart';
import '../features/exam/exam_form_screen.dart';
import '../features/quest/quest_screen.dart';
import '../features/quest/quiz_screen.dart';
import '../features/quest/result_screen.dart';
import '../features/quest/wrong_notes_screen.dart';
import '../fx/pixel_fx.dart';
import 'game_rules.dart';
import 'theme.dart';

/// Where a user in this state may be; null keeps them on [location].
String? redirectFor({
  required bool loading,
  required bool signedIn,
  required bool hasProfile,
  required String location,
}) {
  if (loading) return location == '/splash' ? null : '/splash';
  if (!signedIn) return location == '/login' ? null : '/login';
  if (!hasProfile) return location == '/create' ? null : '/create';
  const entry = {'/splash', '/login', '/create'};
  return entry.contains(location) ? '/quest' : null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.onDispose(refresh.dispose);
  ref.listen(authProvider, (_, _) => refresh.value++);
  ref.listen(profileProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final profile = ref.read(profileProvider);
      final signedIn = auth.value != null;
      return redirectFor(
        // A failed read must not look like "no character yet": that route overwrites.
        loading:
            auth.isLoading ||
            (signedIn &&
                profile.value == null &&
                (profile.isLoading || profile.hasError)),
        signedIn: signedIn,
        hasProfile: profile.value != null,
        location: state.matchedLocation,
      );
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/exam/new', builder: (_, _) => const ExamFormScreen()),
      GoRoute(
        path: '/quest/play/:date',
        builder: (_, state) => QuizScreen(date: state.pathParameters['date']!),
      ),
      GoRoute(
        path: '/quest/result/:date',
        builder: (_, state) =>
            ResultScreen(date: state.pathParameters['date']!),
      ),
      GoRoute(
        path: '/quest/wrong',
        builder: (_, _) => const WrongNotesScreen(),
      ),
      GoRoute(
        path: '/create',
        builder: (_, _) => const CreateCharacterScreen(),
      ),
      if (useEmulator)
        GoRoute(
          path: '/debug/battle',
          builder: (_, _) => const BattlePreviewScreen(),
        ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => _TabShell(shell),
        branches: [
          _tab('/quest', const QuestScreen()),
          _tab('/battle', const _BattleTab()),
          _tab('/character', const _CharacterTab()),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _tab(String path, Widget child) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (_, _) => child)],
);

class _TabShell extends StatelessWidget {
  const _TabShell(this.shell);
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: shell),
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.menu_book), label: '퀘스트'),
          NavigationDestination(icon: Icon(Icons.shield), label: '전투'),
          NavigationDestination(icon: Icon(Icons.person), label: '캐릭터'),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(text, style: const TextStyle(color: pixelDim)),
  );
}

class _BattleTab extends StatelessWidget {
  const _BattleTab();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Placeholder('전투는 다음 단계에서 열립니다.'),
          if (useEmulator) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => context.push('/debug/battle'),
              child: const Text('전투 미리보기'),
            ),
          ],
        ],
      ),
    );
  }
}

class _CharacterTab extends ConsumerWidget {
  const _CharacterTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UserProfile? p = ref.watch(profileProvider).value;
    if (p == null) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelFx(
              name: 'hero_${p.look}_idle',
              artWidth: 64,
              artHeight: 72,
              scale: artScale(context, box.maxWidth.clamp(0, 320), 64),
            ),
            const SizedBox(height: 16),
            Text('Lv.${p.level}   골드 ${p.gold}   에너지 ${p.energy}'),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: FirebaseAuth.instance.signOut,
              child: const Text('로그아웃'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashScreen extends ConsumerWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failed = ref.watch(profileProvider).hasError;
    return Scaffold(
      body: Center(
        child: failed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('데이터를 불러오지 못했습니다.'),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(profileProvider),
                    child: const Text('다시 시도'),
                  ),
                ],
              )
            : const Text('불러오는 중...'),
      ),
    );
  }
}
