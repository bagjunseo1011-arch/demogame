import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Placeholder for the local emulators (project id demo-*, no real project).
/// `flutterfire configure` overwrites this file once a Firebase project exists.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => FirebaseOptions(
    apiKey: 'demo-key',
    appId: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '1:1234567890:android:abcdef'
        : '1:1:web:1',
    messagingSenderId: '1',
    projectId: 'demo-studyquest',
  );
}
