import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../character/user_profile.dart';

final authProvider = StreamProvider<User?>(
  (ref) => FirebaseAuth.instance.authStateChanges(),
);

DocumentReference<Map<String, dynamic>> userDoc(String uid) =>
    FirebaseFirestore.instance.collection('users').doc(uid);

/// null while signed out or before the character exists.
final profileProvider = StreamProvider<UserProfile?>((ref) {
  final uid = ref.watch(authProvider).value?.uid;
  if (uid == null) return Stream.value(null);
  return userDoc(uid)
      .snapshots()
      .map((s) => s.exists ? UserProfile.fromMap(s.data()!) : null);
});
