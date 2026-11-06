import 'package:firebase_core/firebase_core.dart';

/// Placeholder for the local emulators (project id demo-*, no real project).
/// `flutterfire configure` overwrites this file once a Firebase project exists.
class DefaultFirebaseOptions {
  static const currentPlatform = FirebaseOptions(
    apiKey: 'demo-key',
    appId: '1:1:web:1',
    messagingSenderId: '1',
    projectId: 'demo-studyquest',
  );
}
