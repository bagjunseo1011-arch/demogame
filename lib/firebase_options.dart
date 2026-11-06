import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'core/game_rules.dart';

/// Project rpgstudy-e7b50. These values identify the app and are not secrets:
/// firestore.rules is what protects the data. USE_EMULATOR builds get the
/// demo-* project so they can never reach the real one.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (useEmulator) return _emulator;
    if (kIsWeb) return _web;
    return defaultTargetPlatform == TargetPlatform.iOS ? _ios : _android;
  }

  static const _android = FirebaseOptions(
    apiKey: 'AIzaSyClRuFrhX3vjir3CEWeu0q5tvXj6_InzHE',
    appId: '1:324977277403:android:fd4c6579400785eec5cffe',
    messagingSenderId: '324977277403',
    projectId: 'rpgstudy-e7b50',
    storageBucket: 'rpgstudy-e7b50.firebasestorage.app',
  );

  static const _ios = FirebaseOptions(
    apiKey: 'AIzaSyCF2WC3zbYim7-bMLxBIZce5r7NquYAU4k',
    appId: '1:324977277403:ios:420e14fe418a2b3fc5cffe',
    messagingSenderId: '324977277403',
    projectId: 'rpgstudy-e7b50',
    storageBucket: 'rpgstudy-e7b50.firebasestorage.app',
    iosBundleId: 'com.studyquest.app',
  );

  static const _web = FirebaseOptions(
    apiKey: 'AIzaSyBTxPyuW9kRC0VO8mpNGtu8jg9kbXRSMQY',
    appId: '1:324977277403:web:8abd902bb870e70ac5cffe',
    messagingSenderId: '324977277403',
    projectId: 'rpgstudy-e7b50',
    storageBucket: 'rpgstudy-e7b50.firebasestorage.app',
    authDomain: 'rpgstudy-e7b50.firebaseapp.com',
  );

  static final _emulator = FirebaseOptions(
    apiKey: 'demo-key',
    appId: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '1:1234567890:android:abcdef'
        : '1:1:web:1',
    messagingSenderId: '1',
    projectId: 'demo-studyquest',
  );
}
