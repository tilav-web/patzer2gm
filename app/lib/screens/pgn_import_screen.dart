import 'dart:async';
import 'dart:isolate';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app_store.dart';
import '../l10n/strings.dart';

typedef PgnFilePicker = Future<XFile?> Function();

/// Fayldan yoki matndan o'yin qo'shadi. Yopilganda qo'shilgan o'yinlar sonini
/// qaytaradi.
class PgnImportScreen extends StatefulWidget {
  const PgnImportScreen({
    super.key,
    required this.store,
    required this.user,
    this.pickFile = _pickFile,
  });

  final AppStore store;
  final ChessProfile user;
  final PgnFilePicker pickFile;

  /// Bir necha ming o'yin. Bundan kattasi xotirani to'ldiradi.
  static const maxBytes = 5 * 1024 * 1024;

  /// Telefonda `.pgn` turi noma'lum: cheklansa, fayl tanlab bo'lmay qoladi.
  static Future<XFile?> _pickFile() => openFile(
    acceptedTypeGroups: [
      if (defaultTargetPlatform == TargetPlatform.windows)
        const XTypeGroup(label: 'PGN', extensions: ['pgn', 'txt']),
    ],
  );

  @override
  State<PgnImportScreen> createState() => _PgnImportScreenState();
}

class _PgnImportScreenState extends State<PgnImportScreen> {
  /// Bundan katta matn interfeysni to'xtatmaslik uchun alohida o'qiladi.
  static const _bigText = 100 * 1000;

  /// Shundan ko'p o'yinchi bo'lsa, qolganlari so'ralganda ko'rinadi.
  static const _shownPlayers = 6;

  final _text = TextEditingController();
  Timer? _delay;

  /// Oxirgi boshlangan o'qish. Oldingisi kechikib tugasa, hisobga olinmaydi.
  int _request = 0;
  bool _reading = false;
  String? _fileName;
  String? _error;
  PgnImport? _import;
  List<PgnPlayer> _players = const [];
  PgnPlayer? _me;
  bool _showAll = false;
  bool _saving = false;

  @override
  void dispose() {
    _delay?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _chooseFile() async {
    final strings = context.strings;
    try {
      final file = await widget.pickFile();
      if (file == null || !mounted) return;
      _delay?.cancel();
      _text.clear();
      _reset();
      if (await file.length() > PgnImportScreen.maxBytes) {
        if (mounted) setState(() => _error = strings.pgnTooBig);
        return;
      }
      final text = decodePgn(await file.readAsBytes());
      if (!mounted) return;
      setState(() => _fileName = file.name);
      await _read(text);
    } on Exception {
      if (mounted) setState(() => _error = strings.pgnFileError);
    }
  }

  void _onText(String text) {
    _delay?.cancel();
    _reset();
    if (text.trim().isEmpty) return;
    if (text.length > PgnImportScreen.maxBytes) {
      setState(() => _error = context.strings.pgnTooBig);
      return;
    }
    _delay = Timer(const Duration(milliseconds: 400), () => _read(text));
  }

  void _reset() => setState(() {
    _request++;
    _reading = false;
    _fileName = _error = _import = _me = null;
    _players = const [];
    _showAll = false;
  });

  Future<void> _read(String text) async {
    final request = ++_request;
    setState(() => _reading = true);
    final import = text.length > _bigText
        ? await _parseInBackground(text)
        : parsePgnGames(text, now: DateTime.now());
    if (!mounted || request != _request) return;
    final players = import.players;
    setState(() {
      _reading = false;
      _import = import;
      _players = players;
      _me = _guess(players);
    });
  }

  /// Profil nomidagi o'yinchi, bo'lmasa boshqalardan ko'p uchragani.
  PgnPlayer? _guess(List<PgnPlayer> players) {
    final username = widget.user.username.toLowerCase();
    for (final player in players) {
      if (player.name?.toLowerCase() == username) return player;
    }
    return players.length > 1 && players[0].games > players[1].games
        ? players[0]
        : null;
  }

  Future<void> _add() async {
    setState(() => _saving = true);
    final added = await widget.store.addImported(_import!.gamesOf(_me!));
    if (mounted) Navigator.of(context).pop(added);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return Scaffold(
      appBar: AppBar(title: Text(strings.addPgn)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Text(strings.addPgnHint),
                  FilledButton.icon(
                    onPressed: _reading || _saving ? null : _chooseFile,
                    icon: const Icon(Icons.folder_open),
                    label: Text(strings.choosePgnFile),
                  ),
                  if (_fileName case final name?)
                    Text(name, textAlign: TextAlign.center),
                  TextField(
                    controller: _text,
                    enabled: !_saving,
                    minLines: 4,
                    maxLines: 8,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      hintText: strings.pastePgn,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: _onText,
                  ),
                  if (_error case final error?)
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (_reading)
                    const Center(child: CircularProgressIndicator()),
                  if (_import case final import?) _buildResult(import),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResult(PgnImport import) {
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    final me = _me;
    // Tanlangani ro'yxat pastida bo'lsa ham ko'rinib tursin.
    final shown = _showAll || _players.length <= _shownPlayers + 1
        ? _players
        : {?me, ..._players.take(_shownPlayers)}.toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.pgnFound(import.games.length),
              style: text.titleMedium,
            ),
            if (import.unreadable > 0)
              Text(strings.pgnUnreadable(import.unreadable)),
            if (import.unfinished > 0)
              Text(strings.pgnUnfinished(import.unfinished)),
            if (import.games.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(strings.whoAreYou, style: text.titleSmall),
              const SizedBox(height: 4),
              Text(strings.whoAreYouHint, style: text.bodySmall),
              RadioGroup<PgnPlayer>(
                groupValue: me,
                onChanged: (player) => setState(() => _me = player),
                child: Column(
                  children: [
                    for (final player in shown)
                      RadioListTile(
                        contentPadding: EdgeInsets.zero,
                        value: player,
                        title: Text(_label(player)),
                        secondary: import.games.length == 1
                            ? null
                            : Text(strings.gameCount(player.games)),
                      ),
                  ],
                ),
              ),
              if (shown.length < _players.length)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _showAll = true),
                    child: Text(strings.allPlayers(_players.length)),
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: me == null || _saving ? null : _add,
                child: Text(strings.addGames(me?.games ?? 0)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Ism ajratmasa yoki o'yin bitta bo'lsa, rangi ham yoziladi.
  String _label(PgnPlayer player) {
    final games = _import!.games;
    final side =
        player.side ??
        (games.length > 1
            ? null
            : games.single.white.name == player.name
            ? Side.white
            : Side.black);
    return [
      player.name ?? context.strings.playerName(const ChessPlayer()),
      if (side != null) context.strings.playedSide(side),
    ].join(' · ');
  }
}

/// Alohida funksiya: `Isolate` ga ekran holati emas, faqat matn o'tadi.
Future<PgnImport> _parseInBackground(String text) =>
    Isolate.run(() => parsePgnGames(text, now: DateTime.now()));
