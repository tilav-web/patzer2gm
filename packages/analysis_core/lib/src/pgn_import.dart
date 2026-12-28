import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dartchess/dartchess.dart';

import 'chess_game.dart';

/// Matndan o'qilgan o'yinlar. Bitta matnda bir nechta o'yin bo'lishi mumkin.
class PgnImport {
  const PgnImport({
    required this.games,
    required this.unreadable,
    required this.unfinished,
  });

  /// Bir xil o'yin ikki marta kirmaydi.
  final List<ChessGame> games;

  /// Yurishlarini o'qib bo'lmagan o'yinlar soni.
  final int unreadable;

  /// Natijasi yozilmagan o'yinlar soni. Halol o'yin qoidasi: hali tugamagan
  /// bo'lishi mumkin bo'lgan o'yin qo'shilmaydi.
  final int unfinished;

  /// O'yinchilar, ko'p o'ynagani birinchi.
  List<PgnPlayer> get players {
    final counts = <({String? name, Side? side}), int>{};
    final names = <({String? name, Side? side}), String?>{};
    for (final game in games) {
      for (final side in Side.values) {
        final key = _keyOf(game, side);
        counts[key] = (counts[key] ?? 0) + 1;
        names.putIfAbsent(key, () => _nameOf(game, side));
      }
    }
    final players = [
      for (final MapEntry(:key, value: count) in counts.entries)
        PgnPlayer(name: names[key], side: key.side, games: count),
    ];
    // Teng bo'lsa, matndagi tartib saqlansin: `sort` buni va'da qilmaydi.
    final order = {for (final (i, p) in players.indexed) p: i};
    return players..sort((a, b) {
      final byGames = b.games.compareTo(a.games);
      return byGames != 0 ? byGames : order[a]!.compareTo(order[b]!);
    });
  }

  /// [player] o'ynagan o'yinlar, tomoni belgilangan holda.
  List<ChessGame> gamesOf(PgnPlayer player) => [
    for (final game in games)
      for (final side in Side.values)
        if (_keyOf(game, side) ==
            (name: player.name?.toLowerCase(), side: player.side))
          game.withOwnSide(side),
  ];

  static String? _nameOf(ChessGame game, Side side) =>
      (side == Side.white ? game.white : game.black).name;

  /// Bir odamning ismi har xil katta-kichik harfda yozilgan bo'lishi mumkin.
  static ({String? name, Side? side}) _keyOf(ChessGame game, Side side) {
    final name = _nameOf(game, side)?.toLowerCase();
    final other = _nameOf(game, side.opposite)?.toLowerCase();
    // Ismi yo'q yoki ikkala tomonda bir xil: faqat rangi ajratadi.
    return (name: name, side: name == null || name == other ? side : null);
  }
}

/// Matndagi bitta o'yinchi. Ismidan ajratib bo'lmasa, [side] ham bor.
class PgnPlayer {
  const PgnPlayer({
    required this.name,
    required this.side,
    required this.games,
  });

  final String? name;
  final Side? side;
  final int games;
}

/// Sana yozilmagan o'yin [now] da o'ynalgan deb olinadi.
PgnImport parsePgnGames(String text, {required DateTime now}) {
  final games = <String, ChessGame>{};
  var unreadable = 0;
  var unfinished = 0;
  for (final part in _split(text)) {
    try {
      final game = _parse(part, now);
      game == null ? unfinished++ : games[game.id] = game;
    } on FormatException {
      unreadable++;
    } on FenException {
      unreadable++;
    } on PositionSetupException {
      unreadable++;
    }
  }
  return PgnImport(
    games: [...games.values],
    unreadable: unreadable,
    unfinished: unfinished,
  );
}

/// Fayl matni. Eski dasturlar PGN'ni UTF-8'da yozmaydi.
String decodePgn(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

/// Har bir o'yin sarlavhadan boshlanadi. Undan oldin yurishlar bo'lgan bo'lsa,
/// bu yangi o'yin.
List<String> _split(String text) {
  final parts = <StringBuffer>[];
  var inMoves = true;
  for (final line in const LineSplitter().convert(
    text.replaceFirst('\uFEFF', ''),
  )) {
    final isHeader = _header.hasMatch(line);
    if (line.trim().isEmpty) {
      if (parts.isNotEmpty) parts.last.writeln();
      continue;
    }
    if (parts.isEmpty || (isHeader && inMoves)) parts.add(StringBuffer());
    inMoves = !isHeader;
    parts.last.writeln(line);
  }
  return [for (final part in parts) part.toString()];
}

final _header = RegExp(r'^\s*\[\w+\s+"');

/// Tugamagan o'yin uchun `null`.
ChessGame? _parse(String text, DateTime now) {
  final pgn = PgnGame.parsePgn(text, initHeaders: PgnGame.emptyHeaders);
  String? header(String name) => switch (pgn.headers[name]?.trim()) {
    null || '' || '?' || '-' => null,
    final value => value,
  };

  final rule = Rule.fromPgn(header('Variant'));
  if (rule == null) throw const FormatException("Noma'lum shaxmat turi");
  final fen = header('FEN');
  final setup = fen == null ? null : Setup.parseFen(fen);
  final start = setup == null
      ? Position.initialPosition(rule)
      : Position.setupPosition(rule, setup);
  final hasSetup = start.fen != Position.initialPosition(rule).fen;

  var position = start;
  final moves = <String>[];
  final nodes = pgn.moves.mainline().toList();
  for (final node in nodes) {
    final move = position.parseSan(
      node.san.startsWith('0-0') ? node.san.replaceAll('0', 'O') : node.san,
    );
    if (move == null) throw FormatException("Noto'g'ri yurish", node.san);
    // `0-0` yoki `e8Q` kabi yozuvlar bir xil ko'rinishga keladi.
    final (next, san) = position.makeSan(move);
    moves.add(san);
    position = next;
  }
  if (moves.isEmpty) throw const FormatException("Yurishlar yo'q");

  // dartchess durangni faqat sarlavhadan o'qiydi.
  final result =
      header('Result') ??
      (RegExp(r'1/2-1/2\s*$').hasMatch(text) ? '1/2-1/2' : null);
  final winner = switch (result) {
    '1-0' => Side.white,
    '0-1' => Side.black,
    '1/2-1/2' => null,
    _ => position.outcome?.winner,
  };
  const results = {'1-0', '0-1', '1/2-1/2'};
  if (!results.contains(result) && position.outcome == null) return null;

  final speed = _speed(header('TimeControl'));
  final variant = _variant(rule, header('Variant'), hasSetup: hasSetup);
  final white = _player(header('White'), header('WhiteElo'));
  final black = _player(header('Black'), header('BlackElo'));
  final key = [
    white.name,
    black.name,
    header('UTCDate') ?? header('Date'),
    header('UTCTime'),
    variant,
    if (hasSetup) start.fen,
    ...moves,
  ].join('|');
  return ChessGame(
    id:
        '${ChessGame.importedPrefix}'
        '${sha1.convert(utf8.encode(key)).toString().substring(0, 20)}',
    variant: variant,
    speed: speed,
    rated: !(header('Event')?.toLowerCase().contains('casual') ?? false),
    status: _status(position, winner, header('Termination')),
    createdAt:
        _date(header('UTCDate') ?? header('Date'), header('UTCTime')) ??
        now.toUtc(),
    white: white,
    black: black,
    moves: moves,
    winner: winner?.name,
    openingName: header('Opening'),
    initialFen: hasSetup ? start.fen : null,
    lastFen: position.fen,
    // Yozishmali o'yinda bu qolgan vaqt emas.
    clocks: speed == 'correspondence' ? const [] : clocksOf(nodes),
    increment: incrementOf(header('TimeControl')),
  );
}

ChessPlayer _player(String? name, String? rating) =>
    ChessPlayer(name: name, rating: int.tryParse(rating ?? ''));

/// Nomlar Lichess'nikidek.
String _variant(Rule rule, String? header, {required bool hasSetup}) =>
    switch (rule) {
      Rule.chess
          when header != null &&
              RegExp('960|fischer', caseSensitive: false).hasMatch(header) =>
        'chess960',
      Rule.chess => hasSetup ? 'fromPosition' : 'standard',
      Rule.kingofthehill => 'kingOfTheHill',
      Rule.threecheck => 'threeCheck',
      _ => rule.name,
    };

/// Qanday tugagani noma'lum bo'lsa, bo'sh.
String _status(Position position, Side? winner, String? termination) {
  if (position.isCheckmate) return 'mate';
  if (position.isStalemate) return 'stalemate';
  if (winner == null) return 'draw';
  final text = termination?.toLowerCase() ?? '';
  if (text.contains('time forfeit') || text.contains('on time')) {
    return 'outoftime';
  }
  if (text.contains('abandon')) return 'timeout';
  // Lichess taslim bo'lingan o'yinga "Normal" deb yozadi.
  if (text == 'normal' || text.contains('resign')) return 'resign';
  return '';
}

/// `300+3` yoki `1/86400`. Lichess'dagidek 40 yurishga hisoblanadi. Noma'lum
/// bo'lsa, bo'sh.
String _speed(String? control) {
  if (control == null) return '';
  if (RegExp(r'^\d+/(\d+)').firstMatch(control) case final match?) {
    return int.parse(match[1]!) >= Duration.secondsPerDay
        ? 'correspondence'
        : 'classical';
  }
  final match = RegExp(r'^(\d{1,6})(?:\+(\d{1,4}))?$').firstMatch(control);
  if (match == null) return '';
  final seconds = int.parse(match[1]!) + 40 * int.parse(match[2] ?? '0');
  return switch (seconds) {
    < 30 => 'ultraBullet',
    < 180 => 'bullet',
    < 480 => 'blitz',
    < 1500 => 'rapid',
    _ => 'classical',
  };
}

/// `2026.12.??` kabi qisman sana ham o'qiladi. Soati yozilmagan bo'lsa, kun
/// shu yerdagi vaqtda, yarim tunda boshlanadi: aks holda sana surilib ketadi.
DateTime? _date(String? date, String? time) {
  final match = RegExp(r'^(\d{4})\D(\d\d|\?\?)\D(\d\d|\?\?)')
      .firstMatch(date ?? '');
  if (match == null) return null;
  final clock = RegExp(r'^(\d\d):(\d\d):(\d\d)').firstMatch(time ?? '');
  final year = int.parse(match[1]!);
  final month = int.tryParse(match[2]!) ?? 1;
  final day = int.tryParse(match[3]!) ?? 1;
  if (clock == null) return DateTime(year, month, day).toUtc();
  return DateTime.utc(
    year,
    month,
    day,
    int.parse(clock[1]!),
    int.parse(clock[2]!),
    int.parse(clock[3]!),
  );
}

/// `180+2` dagi `2`, `600` da nol. Boshqacha yozuvda `null`.
Duration? incrementOf(String? timeControl) {
  final match = RegExp(r'^\d+(?:\+(\d+))?$').firstMatch(timeControl ?? '');
  return match == null ? null : Duration(seconds: int.parse(match[1] ?? '0'));
}

/// Yurishlar yonidagi soat yozuvi. Bitta yurishda vaqt yozilmagan bo'lsa,
/// qolganlari ham siljib ketmasin.
List<Duration> clocksOf(List<PgnNodeData> moves) {
  final clocks = <Duration>[];
  for (final move in moves) {
    final clock = (move.comments ?? const [])
        .map((c) => PgnComment.fromPgn(c).clock)
        .nonNulls
        .firstOrNull;
    if (clock == null) break;
    clocks.add(clock);
  }
  return clocks;
}
