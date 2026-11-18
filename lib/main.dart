import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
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
import 'features/wrong_note/wrong_notes.dart';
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
    await activateAppCheck();
  } catch (e) {
    // Only the AI explanation needs it, and that fails soft.
    debugPrint('app check unavailable: $e');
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

/// A debug token registered in the Firebase console (App Check > Manage debug
/// tokens), passed with --dart-define-from-file=dart_defines.json. Never commit it.
const _appCheckDebugToken = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');

/// Firebase AI Logic enforces App Check. With a debug token the app proves
/// itself with that; without one, phones use Play Integrity or DeviceCheck.
Future<void> activateAppCheck() async {
  if (useEmulator) return;
  if (_appCheckDebugToken.isNotEmpty) {
    return FirebaseAppCheck.instance.activate(
      providerWeb: WebDebugProvider(debugToken: _appCheckDebugToken),
      providerAndroid: const AndroidDebugProvider(
        debugToken: _appCheckDebugToken,
      ),
      providerApple: const AppleDebugProvider(debugToken: _appCheckDebugToken),
    );
  }
  // ponytail: the web has no reCAPTCHA site key yet, so AI explanations fail
  // there without a debug token. Add ReCaptchaV3Provider when the web ships.
  if (!kIsWeb) await FirebaseAppCheck.instance.activate();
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
