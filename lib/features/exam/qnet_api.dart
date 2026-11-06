import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/dates.dart';

/// 정보처리기사. Every 기사 shares these dates, so one code covers the schedule.
const _engineerCode = '1320';
const _endpoint =
    'https://apis.data.go.kr/B490007/qualExamSchd/getQualExamSchdList';

// ponytail: the key ships in the app; a server proxy is the fix if it ever leaks.
const _apiKey = String.fromEnvironment('QNET_API_KEY');

/// One written or practical sitting. CBT exams run over a span of days.
class QnetSchedule {
  const QnetSchedule({
    required this.label,
    required this.start,
    required this.end,
  });
  final String label;
  final DateTime start, end;
}

class QnetException implements Exception {
  const QnetException(this.message);
  final String message;
  @override
  String toString() => 'QnetException: $message';
}

DateTime? _date(Object? raw) {
  if (raw is! String || raw.length != 8) return null;
  final n = int.tryParse(raw);
  if (n == null) return null;
  return dateOnly(n ~/ 10000, n ~/ 100 % 100, n % 100);
}

/// Sittings in [body] that have not finished by [today], soonest first.
///
/// The API repeats a round once per registration window, so rounds are merged.
List<QnetSchedule> parseSchedules(String body, DateTime today) {
  final json = jsonDecode(body) as Map<String, dynamic>;
  final code = (json['header'] as Map?)?['resultCode'];
  if (code != '00') throw QnetException('resultCode $code');

  final found = <String, QnetSchedule>{};
  void add(Map item, String stage, String startKey, String endKey) {
    final start = _date(item[startKey]), end = _date(item[endKey]);
    if (start == null || end == null || daysUntil(end, today) < 0) return;
    final label = '${item['implYy']}년 제${item['implSeq']}회 $stage';
    found[label] = QnetSchedule(label: label, start: start, end: end);
  }

  for (final item in ((json['body'] as Map?)?['items'] as List?) ?? const []) {
    add(item as Map, '필기', 'docExamStartDt', 'docExamEndDt');
    add(item, '실기', 'pracExamStartDt', 'pracExamEndDt');
  }
  return found.values.toList()..sort((a, b) => a.start.compareTo(b.start));
}

/// This year's and next year's sittings; the turn of the year needs both.
Future<List<QnetSchedule>> fetchEngineerSchedules(DateTime today) async {
  if (_apiKey.isEmpty) throw const QnetException('no API key');
  Future<List<QnetSchedule>> year(int y) async {
    final uri = Uri.parse(_endpoint).replace(
      queryParameters: {
        'serviceKey': _apiKey,
        'pageNo': '1',
        'numOfRows': '50',
        'dataFormat': 'json',
        'implYy': '$y',
        'qualgbCd': 'T',
        'jmCd': _engineerCode,
      },
    );
    final res = await http.get(uri).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      throw QnetException('HTTP ${res.statusCode}');
    }
    return parseSchedules(utf8.decode(res.bodyBytes), today);
  }

  final both = await Future.wait([year(today.year), year(today.year + 1)]);
  return [...both[0], ...both[1]];
}
