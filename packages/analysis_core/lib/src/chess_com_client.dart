import 'dart:convert';
import 'dart:isolate';

import 'package:dartchess/dartchess.dart';

import 'chess_game.dart';
import 'chess_profile.dart';
import 'site_client.dart';

typedef _Json = Map<String, dynamic>;

/// Chess.com'ning ommaviy API'si. O'yinlar u yerda oyma-oy arxivda turadi.
class ChessComClient extends SiteClient {
  ChessComClient({super.httpClient});

  /// Faol o'yinchining bir oyi bir necha megabayt: sahifalar almashganda qayta
  /// yuklanmasin. Bittasi oylar chegarasi uchun.
  static const _keptMonths = 2;

  /// Bundan katta javob interfeysni to'xtatmaslik uchun alohida o'qiladi.
  static const _bigResponse = 300 * 1000;

  final _months = <String, List<_Json>>{};

  /// Oxirgi so'ralgan foydalanuvchining arxiv havolalari, eskisidan yangisiga.
  ({String username, List<String> urls})? _archives;

  @override
  ChessSite get site => ChessSite.chessCom;

  /// Username kichik harflarda bo'lmasa, sayt boshqa manzilga yo'naltiradi.
  static Uri _player(String username, [List<String> path = const []]) => Uri(
    scheme: 'https',
    host: 'api.chess.com',
    pathSegments: ['pub', 'player', username.toLowerCase(), ...path],
  );

  @override
  Future<ChessProfile> user(String username) async {
    final json = jsonDecode(await get(_player(username))) as _Json;
    // `username` kichik harflarda, `url` da esa o'zi yozganidek.
    final written = Uri.parse(json['url'] as String).pathSegments.last;
    final name = json['username'] as String;
    return ChessProfile(
      site: site,
      username: written.toLowerCase() == name ? written : name,
    );
  }

  @override
  Future<List<ChessGame>> userGames(
    String username, {
    int max = 20,
    DateTime? until,
  }) async {
    if (until == null || _archives?.username != username) {
      final json = jsonDecode(
        await get(_player(username, ['games', 'archives'])),
      ) as _Json;
      _archives = (
        username: username,
        urls: (json['archives'] as List).cast<String>(),
      );
      _months.clear();
    }
    final result = <ChessGame>[];
    for (final url in _archives!.urls.reversed) {
      if (until != null && _startOf(url).isAfter(until)) continue;
      for (final json in (await _month(url)).reversed) {
        final endedAt = _endOf(json);
        if (until != null && endedAt.isAfter(until)) continue;
        // Bir soniyada tugagan o'yinlar sahifalar orasida yo'qolmasin.
        if (result.length >= max && result.last.createdAt != endedAt) {
          return result;
        }
        if (parseChessComGame(json) case final game?) result.add(game);
      }
    }
    return result;
  }

  /// Chess.com o'yinni id bo'yicha bermaydi.
  @override
  Future<List<ChessGame>> gamesByIds(List<String> ids) async => const [];

  Future<List<_Json>> _month(String url) async {
    if (_months[url] case final games?) return games;
    final body = await get(Uri.parse(url));
    final json = body.length > _bigResponse
        ? await _decodeInBackground(body)
        : jsonDecode(body);
    final games = ((json as _Json)['games'] as List).cast<_Json>()
      ..sort((a, b) => _endOf(a).compareTo(_endOf(b)));
    if (_months.length == _keptMonths) _months.remove(_months.keys.first);
    return _months[url] = games;
  }

  /// `.../games/2026/12` oyining boshi. Sayt oyni qaysi vaqt mintaqasida
  /// hisoblashi aytilmagan, shuning uchun bir kun zaxira.
  static DateTime _startOf(String url) {
    final parts = Uri.parse(url).pathSegments;
    return DateTime.utc(
      int.parse(parts[parts.length - 2]),
      int.parse(parts.last),
    ).subtract(const Duration(days: 1));
  }
}

/// Alohida funksiya: `Isolate` ga mijozning o'zi emas, faqat matn o'tadi.
Future<Object?> _decodeInBackground(String body) =>
    Isolate.run(() => jsonDecode(body));

DateTime _endOf(_Json json) => DateTime.fromMillisecondsSinceEpoch(
  (json['end_time'] as int) * 1000,
  isUtc: true,
);

/// Chess.com o'yinini ilova ichidagi (Lichess'nikidek) ko'rinishga o'tkazadi.
/// Yurishlari berilmagan o'yin uchun `null`.
ChessGame? parseChessComGame(Map<String, dynamic> json) {
  final pgn = json['pgn'];
  if (pgn is! String) return null;
  final white = json['white'] as _Json;
  final black = json['black'] as _Json;
  final moves = PgnGame.parsePgn(pgn).moves.mainline().toList();
  final variant = _variant(json['rules'] as String);
  final setup = json['initial_setup'] as String?;
  final hasSetup =
      setup != null && setup.isNotEmpty && setup != Chess.initial.fen;
  final daily = json['time_class'] == 'daily';
  return ChessGame(
    id: json['uuid'] as String,
    variant: variant == 'standard' && hasSetup ? 'fromPosition' : variant,
    speed: daily ? 'correspondence' : json['time_class'] as String,
    rated: json['rated'] as bool,
    status: _status(white['result'] as String, black['result'] as String),
    // Boshlangan vaqti faqat ayrim o'yinlarda bor, arxiv ham tugagan vaqti
    // bo'yicha tartiblangan.
    createdAt: _endOf(json),
    white: _player(white),
    black: _player(black),
    moves: [for (final move in moves) move.san],
    winner: white['result'] == 'win'
        ? 'white'
        : black['result'] == 'win'
        ? 'black'
        : null,
    openingName: _opening(json['eco']),
    initialFen: hasSetup ? setup : null,
    lastFen: json['fen'] as String?,
    // Yozishmali o'yinda bu qolgan vaqt emas.
    clocks: daily ? const [] : _clocks(moves),
  );
}

ChessPlayer _player(_Json json) => ChessPlayer(
  name: json['username'] as String?,
  rating: json['rating'] as int?,
);

/// Bitta yurishda vaqt yozilmagan bo'lsa, qolganlari ham siljib ketmasin.
List<Duration> _clocks(List<PgnNodeData> moves) {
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

String _variant(String rules) => switch (rules) {
  'chess' => 'standard',
  'kingofthehill' => 'kingOfTheHill',
  'threecheck' => 'threeCheck',
  _ => rules,
};

/// Har tomonning natijasidan o'yin qanday tugagani.
String _status(String white, String black) =>
    switch (white == 'win' ? black : white) {
      'checkmated' => 'mate',
      'resigned' => 'resign',
      'timeout' => 'outoftime',
      'abandoned' => 'timeout',
      'stalemate' => 'stalemate',
      'agreed' ||
      'repetition' ||
      'insufficient' ||
      '50move' ||
      'timevsinsufficient' => 'draw',
      _ => 'variantEnd',
    };

/// Debyut nomi faqat havolada: `.../Three-Knights-Opening-3...Bc5-4.Nxe5`.
String? _opening(Object? eco) {
  if (eco is! String) return null;
  final name = eco
      .split('/')
      .last
      .replaceFirst(RegExp(r'(^|-|\.\.\.)\d+\..*$'), '')
      .replaceAll('-', ' ')
      .trim();
  return name.isEmpty || name == 'Undefined' ? null : name;
}
