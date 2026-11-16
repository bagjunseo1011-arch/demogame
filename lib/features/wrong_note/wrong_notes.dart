import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../quiz/question.dart';

/// The wrong-answer note, most-missed first. Battles write it when they settle.
final wrongAnswersProvider = StreamProvider<List<WrongAnswer>>((ref) {
  final uid = ref.watch(authProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return userDoc(uid)
      .collection('wrongAnswers')
      .orderBy('wrongCount', descending: true)
      .snapshots()
      .map(
        (s) => [for (final d in s.docs) WrongAnswer.fromMap(d.id, d.data())],
      );
});
