import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../features/exam/exam.dart';
import 'dates.dart';

const _dailyId = 1;

/// Exam alerts take ids from here up, one per upcoming exam.
const _examBaseId = 100;
const _maxExams = 20;

const _dailyHour = 20;
const _examEveHour = 9;

const _details = NotificationDetails(
  android: AndroidNotificationDetails(
    'study',
    '학습 알림',
    channelDescription: '오늘의 퀘스트와 시험 일정을 알려 줍니다.',
  ),
  iOS: DarwinNotificationDetails(),
);

final _plugin = FlutterLocalNotificationsPlugin();

/// The next [hour]:00 in Korea after [now].
tz.TZDateTime nextDailyAt(int hour, tz.TZDateTime now) {
  final today = tz.TZDateTime(now.location, now.year, now.month, now.day, hour);
  return today.isAfter(now) ? today : today.add(const Duration(days: 1));
}

/// When to warn about an exam: the morning before, when its D-day boss is out.
tz.TZDateTime examAlertAt(DateTime examDate, tz.Location seoul) {
  final eve = examDate.subtract(const Duration(days: 1));
  return tz.TZDateTime(seoul, eve.year, eve.month, eve.day, _examEveHour);
}

Future<void> initNotifications() async {
  if (kIsWeb) return;
  tz.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
  await _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );
}

/// Scheduled alerts are the only record that the user turned them on.
Future<bool> notificationsEnabled() async {
  if (kIsWeb) return false;
  final pending = await _plugin.pendingNotificationRequests();
  return pending.any((n) => n.id == _dailyId);
}

Future<bool> _askPermission() async {
  final android = _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  if (android != null) {
    return await android.requestNotificationsPermission() ?? false;
  }
  final ios = _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();
  return await ios?.requestPermissions(alert: true, sound: true) ?? false;
}

/// Asks for the OS permission; alerts are only scheduled once it is granted.
Future<bool> enableNotifications(List<Exam> exams) async {
  if (kIsWeb || !await _askPermission()) return false;
  await _plugin.zonedSchedule(
    id: _dailyId,
    title: '오늘의 퀘스트',
    body: '10문제를 풀고 전투 에너지를 받으세요.',
    scheduledDate: nextDailyAt(_dailyHour, tz.TZDateTime.now(tz.local)),
    notificationDetails: _details,
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: DateTimeComponents.time,
  );
  await _scheduleExams(exams);
  return true;
}

Future<void> disableNotifications() async {
  if (!kIsWeb) await _plugin.cancelAll();
}

/// Keeps the exam alerts in step with the registered exams.
Future<void> syncExamNotifications(List<Exam> exams) async {
  if (await notificationsEnabled()) await _scheduleExams(exams);
}

Future<void> _scheduleExams(List<Exam> exams) async {
  for (var id = _examBaseId; id < _examBaseId + _maxExams; id++) {
    await _plugin.cancel(id: id);
  }
  final now = tz.TZDateTime.now(tz.local);
  final today = seoulToday();
  final upcoming = exams.where((e) => daysUntil(e.date, today) >= 1).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  for (final (i, exam) in upcoming.take(_maxExams).indexed) {
    final at = examAlertAt(exam.date, tz.local);
    if (!at.isAfter(now)) continue;
    await _plugin.zonedSchedule(
      id: _examBaseId + i,
      title: '내일은 ${exam.type.label} 시험입니다',
      body: 'D-day 보스가 나타났습니다. 도전해 보세요!',
      scheduledDate: at,
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
