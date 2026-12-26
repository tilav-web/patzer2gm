/// Tilga bog'liq bo'lmagan yozuvlar. Qolgan matnlar `l10n/` da.
library;

String _two(int n) => n.toString().padLeft(2, '0');

/// `09:05`.
String formatTime(DateTime date) => '${_two(date.hour)}:${_two(date.minute)}';

/// PGN'da soati yozilmagan o'yin aynan yarim tunda turadi.
bool hasTime(DateTime date) =>
    date != DateTime(date.year, date.month, date.day);

/// [from] dan [to] gacha necha kun o'tgan, soatiga qaramasdan.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

String formatClock(Duration clock) {
  final minutes = clock.inMinutes.remainder(60);
  final seconds = _two(clock.inSeconds.remainder(60));
  return clock.inHours > 0
      ? '${clock.inHours}:${_two(minutes)}:$seconds'
      : '$minutes:$seconds';
}

/// Bundan kam joy qolsa, foydalanuvchi ogohlantiriladi.
const lowStorageBytes = 100 * 1024 * 1024;

/// `340 KB`, `94 MB`, `5.5 GB`. Kasr belgisi va birliklar tilga bog'liq.
String formatBytes(
  int bytes, {
  String point = '.',
  List<String> units = const ['KB', 'MB', 'GB'],
}) {
  const kb = 1024, mb = kb * 1024, gb = mb * 1024;
  if (bytes >= gb) {
    final value = (bytes / gb).toStringAsFixed(1).replaceFirst('.', point);
    return '$value ${units[2]}';
  }
  if (bytes >= mb) return '${(bytes / mb).round()} ${units[1]}';
  return '${(bytes / kb).ceil()} ${units[0]}';
}
