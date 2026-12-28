import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app_store.dart';
import '../remote/content_store.dart';
import '../remote/remote_config.dart';
import '../remote/server_api.dart';
import 'puzzle.dart';

/// Boshqotirmalar, kun boshqotirmasi va qaysilari yechilgani.
class PuzzleStore extends ContentStore<List<Puzzle>> {
  PuzzleStore(
    TextStorage storage,
    ServerApi api,
    RemoteConfig config, {
    List<Puzzle> puzzles = const [],
  }) : super(storage, api, config, puzzles);

  static const _daily = 'daily';
  static const _progress = 'puzzle_progress';

  /// Server bergan kunlar: "2026-12-28".
  Map<String, Puzzle> _days = const {};
  final _solved = <String>{};
  String? _solvedDay;

  @override
  String get name => 'puzzles';

  @override
  List<Puzzle> parse(String text) => Puzzle.parseAll(text);

  @override
  Future<void> load() async {
    await _read(_daily, (json) => _days = _readDays(json));
    await _read(_progress, (json) {
      final progress = json as Map<String, dynamic>;
      _solved.addAll((progress['solved'] as List<dynamic>).cast());
      _solvedDay = progress['day'] as String?;
    });
    await super.load();
  }

  Future<void> _read(String name, void Function(Object? json) use) async {
    try {
      final text = await storage.read(name);
      if (text != null) use(jsonDecode(text));
    } on FileSystemException catch (e) {
      debugPrint("$name o'qilmadi: $e");
    } on FormatException catch (e) {
      debugPrint('$name buzilgan: $e');
    } on TypeError catch (e) {
      debugPrint('$name buzilgan: $e');
    }
  }

  // ---------- Kun boshqotirmasi ----------

  /// Server aytgani. U hali javob bermagan bo'lsa, ilova ichidagidan: hamma
  /// qurilmada bir xil.
  Puzzle? daily(DateTime now) {
    if (_days[_key(now)] case final puzzle?) return puzzle;
    final fitting = [
      for (final puzzle in content)
        if (puzzle.level == PuzzleLevel.medium && puzzle.steps > 1) puzzle,
    ];
    if (fitting.isEmpty) return null;
    final day = DateTime.utc(now.year, now.month, now.day);
    // Tub son: ketma-ket kunlarga reytingi har xil boshqotirmalar tushadi.
    return fitting[day.difference(DateTime.utc(2026)).inDays *
        7919 %
        fitting.length];
  }

  bool isDailySolved(DateTime now) => _solvedDay == _key(now);

  void markDailySolved(DateTime now) {
    _solvedDay = _key(now);
    unawaited(_saveProgress());
  }

  static String _key(DateTime day) =>
      '${day.year}-${'${day.month}'.padLeft(2, '0')}-'
      '${'${day.day}'.padLeft(2, '0')}';

  static Map<String, Puzzle> _readDays(Object? json) => {
    for (final day in (json as List<dynamic>).cast<Map<String, dynamic>>())
      day['day'] as String: Puzzle.fromJson(
        day['puzzle'] as Map<String, dynamic>,
      ),
  };

  @override
  void onConfig() {
    super.onConfig();
    unawaited(_loadDays());
  }

  Future<void> _loadDays() async {
    try {
      final text = await api.getText(_daily);
      _days = _readDays(jsonDecode(text));
      notifyListeners();
      await storage.write(_daily, text);
    } on Exception catch (e) {
      debugPrint('Kun boshqotirmasi yangilanmadi: $e');
    } on TypeError catch (e) {
      debugPrint('Kun boshqotirmasi tushunarsiz: $e');
    }
  }

  // ---------- Mavzular ----------

  /// Osonidan boshlab.
  List<Puzzle> select(PuzzleTheme theme, PuzzleLevel level) => [
    for (final puzzle in content)
      if (puzzle.level == level && puzzle.themes.contains(theme)) puzzle,
  ]..sort((a, b) => a.rating.compareTo(b.rating));

  bool isSolved(Puzzle puzzle) => _solved.contains(puzzle.id);
  int get solvedCount => content.where(isSolved).length;

  void markSolved(Puzzle puzzle) {
    if (_solved.add(puzzle.id)) unawaited(_saveProgress());
  }

  Future<void> _saveProgress() async {
    notifyListeners();
    try {
      await storage.write(
        _progress,
        jsonEncode({'solved': _solved.toList(), 'day': _solvedDay}),
      );
    } on FileSystemException catch (e) {
      debugPrint('Yechilgani saqlanmadi: $e');
    }
  }
}
