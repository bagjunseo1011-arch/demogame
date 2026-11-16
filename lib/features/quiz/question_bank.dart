import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'question.dart';

/// Every question, read once a session: the bank is small and rarely changes.
final questionBankProvider = FutureProvider<Map<String, Question>>((ref) async {
  final docs = await FirebaseFirestore.instance.collection('questions').get();
  return {for (final d in docs.docs) d.id: Question.fromMap(d.id, d.data())};
});
