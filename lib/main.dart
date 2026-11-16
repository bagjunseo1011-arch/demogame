import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/game_rules.dart';
import 'core/notifications.dart';
import 'core/router.dart';
import 'core/sound.dart';
import 'core/theme.dart';
import 'features/auth/auth_providers.dart';
import 'features/exam/exam.dart';
import 'features/quest/quest.dart' show wrongAnswersProvider;
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (useEmulator) {
    final host = defaultTargetPlatform == TargetPlatform.android && !kIsWeb
        ? '10.0.2.2'
        : 'localhost';
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    // On web a saved session calls the real Auth server before the emulator
    // connects, and that error is swallowed. So never save one in emulator mode.
    if (kIsWeb) await FirebaseAuth.instance.setPersistence(Persistence.NONE);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  }
  try {
    await initNotifications();
  } catch (e) {
    // Alerts are optional; the app must start without them.
    debugPrint('notifications unavailable: $e');
  }
  try {
    await Sound.init();
  } catch (e) {
    debugPrint('sound unavailable: $e');
  }
  registerLicenses();
  runApp(const ProviderScope(child: StudyQuestApp()));
}

/// The fonts and pixel art bundled outside pub packages.
void registerLicenses() {
  LicenseRegistry.addLicense(() async* {
    final ofl = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Galmuri'], ofl);
    for (final file in ['LICENSE', 'NOTICE']) {
      final text = await rootBundle.loadString(
        'assets/licenses/pixelfx_$file.txt',
      );
      yield LicenseEntryWithLineBreaks(const ['pixelfx'], text);
    }
  });
}

class StudyQuestApp extends ConsumerWidget {
  const StudyQuestApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(
      profileProvider.select((p) => p.value?.soundOn ?? true),
      (_, on) => Sound.setEnabled(on),
    );
    ref.listen(examsProvider, (_, exams) {
      if (exams.value case final list?) syncExamNotifications(list).ignore();
    });
    // Riverpod pauses an unwatched stream, and a battle picks its first
    // question the moment it asks: without this it could miss a new review.
    ref.listen(wrongAnswersProvider, (_, _) {});
    return MaterialApp.router(
      title: '스터디 퀘스트',
      theme: pixelTheme,
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
      debugShowCheckedModeBanner: false,
    );
  }
}
