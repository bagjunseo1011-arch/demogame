/// Calendar dates are UTC midnights, so subtracting them never meets a clock change.
DateTime dateOnly(int year, int month, int day) =>
    DateTime.utc(year, month, day);

/// Today in Korea, whatever the device's time zone.
DateTime seoulToday([DateTime? now]) {
  final kst = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 9));
  return dateOnly(kst.year, kst.month, kst.day);
}

/// `yyyy-MM-dd`, the form dates are stored in.
String dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDateKey(String key) {
  final p = key.split('-').map(int.parse).toList();
  return dateOnly(p[0], p[1], p[2]);
}

/// Days from [today] to [date]; 0 on the day, negative once it has passed.
int daysUntil(DateTime date, DateTime today) => date.difference(today).inDays;

/// `D-3`, `D-DAY`, `D+2`.
String ddayLabel(int days) => switch (days) {
  0 => 'D-DAY',
  > 0 => 'D-$days',
  _ => 'D+${-days}',
};

String koreanDate(DateTime d) => '${d.year}년 ${d.month}월 ${d.day}일';

/// A stored UTC moment as Korean wall-clock time.
String koreanDateTime(DateTime utc) {
  final kst = utc.toUtc().add(const Duration(hours: 9));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${kst.month}월 ${kst.day}일 ${two(kst.hour)}:${two(kst.minute)}';
}
