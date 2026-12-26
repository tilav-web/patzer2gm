import 'package:analysis_core/analysis_core.dart';

const _months = [
  'Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'Iyun', //
  'Iyul', 'Avgust', 'Sentabr', 'Oktabr', 'Noyabr', 'Dekabr',
];

/// `Dekabr 2026`.
String formatMonth(DateTime date) {
  final d = date.toLocal();
  return '${_months[d.month - 1]} ${d.year}';
}

/// `Bugun 17:10`, `Kecha 09:05` yoki `24-dekabr 17:10`. Yil oy sarlavhasida.
String formatDay(DateTime date, {DateTime? now}) {
  final d = date.toLocal();
  final today = now ?? DateTime.now();
  final days = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  String two(int n) => n.toString().padLeft(2, '0');
  final day = switch (days) {
    0 => 'Bugun',
    1 => 'Kecha',
    _ => '${d.day}-${_months[d.month - 1].toLowerCase()}',
  };
  return '$day ${two(d.hour)}:${two(d.minute)}';
}

String formatClock(Duration clock) {
  String two(int n) => n.toString().padLeft(2, '0');
  final minutes = clock.inMinutes.remainder(60);
  final seconds = two(clock.inSeconds.remainder(60));
  return clock.inHours > 0
      ? '${clock.inHours}:${two(minutes)}:$seconds'
      : '$minutes:$seconds';
}

String playerName(LichessPlayer player) {
  if (player.aiLevel case final level?) return 'Kompyuter ($level-daraja)';
  return player.name ?? 'Anonim';
}

String errorText(Object error) => switch (error) {
  LichessException(isNotFound: true) => 'Bunday foydalanuvchi topilmadi.',
  LichessException(isRateLimited: true) =>
    "So'rovlar juda ko'p. Bir daqiqadan keyin qayta urinib ko'ring.",
  LichessException(:final statusCode) => 'Lichess xatosi: $statusCode.',
  _ => "Lichess'ga ulanib bo'lmadi. Internetni tekshiring.",
};

String speedName(String speed) => switch (speed) {
  'ultraBullet' => 'UltraBullet',
  'bullet' => 'Bullet',
  'blitz' => 'Blits',
  'rapid' => 'Rapid',
  'classical' => 'Klassik',
  'correspondence' => 'Yozishmali',
  _ => speed,
};

/// Bundan kam joy qolsa, foydalanuvchi ogohlantiriladi.
const lowStorageBytes = 100 * 1024 * 1024;

/// `340 KB`, `94 MB`, `5.5 GB`.
String formatBytes(int bytes) {
  const kb = 1024, mb = kb * 1024, gb = mb * 1024;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
  if (bytes >= mb) return '${(bytes / mb).round()} MB';
  return '${(bytes / kb).ceil()} KB';
}

/// `~40 soniya` yoki `~4 daqiqa`.
String aboutTime(Duration time) {
  final seconds = time.inMilliseconds / 1000;
  return seconds <= 55
      ? '~${(seconds / 10).ceil().clamp(1, 6) * 10} soniya'
      : '~${(seconds / 60).ceil()} daqiqa';
}

String statusName(String status) => switch (status) {
  'mate' => 'mat',
  'resign' => 'taslim',
  'outoftime' => 'vaqt tugadi',
  'timeout' => 'raqib chiqib ketdi',
  'stalemate' => 'pat',
  'draw' => 'durang',
  'aborted' => 'bekor qilingan',
  'noStart' => 'boshlanmagan',
  _ => status,
};
