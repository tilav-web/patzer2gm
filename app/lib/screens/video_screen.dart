import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:crypto/crypto.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../device_status.dart';
import '../game_controller.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import '../video/video_encoder.dart';
import '../video/video_export.dart';
import '../video/video_moves.dart';
import '../video/video_painter.dart';
import '../video/video_script.dart';
import 'line_editor_screen.dart';

/// Videoga o'yinning qaysi qismi tushadi.
enum VideoPart { moment, range, full, ownLine }

/// O'yindan qisqa video yasash: ko'rib turib sozlanadi.
class VideoScreen extends StatefulWidget {
  const VideoScreen({
    super.key,
    required this.controller,
    required this.orientation,
    this.encoder = const PlatformVideoEncoder(),
    this.folder = _videoFolder,
  });

  final GameController controller;
  final Side orientation;
  final VideoEncoder encoder;

  /// Video yoziladigan papka.
  final Future<Directory> Function() folder;

  /// Windows'da "Yuklanmalar", telefonda vaqtinchalik papka.
  static Future<Directory> _videoFolder() async {
    if (Platform.isWindows) {
      return await getDownloadsDirectory() ?? await getTemporaryDirectory();
    }
    // Avvalgi videolar joy egallab turmasin.
    final folder = Directory('${(await getTemporaryDirectory()).path}/video');
    if (await folder.exists()) await folder.delete(recursive: true);
    return folder.create(recursive: true);
  }

  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen>
    with SingleTickerProviderStateMixin {
  /// Zo'r yurishdan oldin va keyin ko'rsatiladigan yurishlar.
  static const _lead = 3;
  static const _follow = 2;

  final _time = ValueNotifier(0.0);
  late final Ticker _ticker = createTicker(_tick);
  late final List<VideoMove> _moves;

  /// Tanlash mumkin bo'lgan zo'r yurishlar va xatolar.
  late final List<VideoMove> _moments;
  bool _ready = false;
  VideoImages? _images;
  VideoScene? _scene;

  late VideoPart _part;
  late int _moment;
  late RangeValues _range;

  /// Foydalanuvchi o'zi tuzgan variant.
  List<VideoMove> _line = const [];
  VideoFormat _format = VideoFormat.vertical;
  bool _showsNames = true;
  bool _withSound = true;

  double? _progress;
  bool _cancelled = false;
  String? _path;
  String? _error;

  GameController get _c => widget.controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _moves = videoMoves(_c, context.strings);
    _moments = [
      for (final glyph in highlightGlyphs)
        for (final move in _moves)
          if (move.glyph == glyph) move,
    ];
    // Ochiq turgan yurish zo'r bo'lsa, o'sha.
    _moment = _moments.any((m) => m.ply == _c.ply)
        ? _c.ply
        : _moments.firstOrNull?.ply ?? 1;
    _part = _moments.isEmpty ? VideoPart.full : VideoPart.moment;
    final end = (_c.ply + 6).clamp(1, _c.lastPly);
    _range = RangeValues(
      (end - 10).clamp(1, _c.lastPly).toDouble(),
      end.toDouble(),
    );
    unawaited(_load());
  }

  Future<void> _load() async {
    final images = await VideoImages.load();
    if (!mounted) return images.dispose();
    _images = images;
    _rebuildScene();
    await _ticker.start();
  }

  @override
  void dispose() {
    _cancelled = true;
    _ticker.dispose();
    _time.dispose();
    // Yozilayotgan kadr rasmlardan foydalanayotgan bo'lishi mumkin.
    if (_progress == null) _images?.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final duration = _scene?.script.duration ?? 1;
    _time.value =
        (elapsed.inMicroseconds / Duration.microsecondsPerSecond) % duration;
  }

  List<VideoMove> get _chosen => switch (_part) {
    VideoPart.full => _moves,
    VideoPart.ownLine => _line,
    VideoPart.range => _moves.sublist(
      _range.start.round() - 1,
      _range.end.round(),
    ),
    VideoPart.moment => _moves.sublist(
      (_moment - 1 - _lead).clamp(0, _moves.length),
      (_moment + _follow).clamp(0, _moves.length),
    ),
  };

  /// O'yinchilar qilmagan yurishlar ularning ismi bilan chiqmaydi.
  String _name(ChessPlayer player, String hidden) =>
      _showsNames && _part != VideoPart.ownLine
      ? [
          context.strings.playerName(player),
          if (player.rating case final rating?) '($rating)',
        ].join(' ')
      : hidden;

  /// Tanlov o'zgarganda video boshidan ko'rsatiladi.
  void _rebuildScene() {
    final images = _images;
    if (images == null) return;
    final moves = _chosen;
    // O'z variantida baho yo'q, ustun ham ko'rinmaydi.
    final startScore = _part == VideoPart.ownLine
        ? null
        : _c.analysis?.scoreAt(moves.first.ply - 1);
    if (_ticker.isActive) {
      _ticker
        ..stop()
        ..start();
    }
    setState(() {
      _path = null;
      _error = null;
      _scene = VideoScene(
        script: VideoScript(
          moves,
          main: _part == VideoPart.moment ? _moment : null,
        ),
        start: moves.first.before,
        orientation: widget.orientation,
        white: _name(_c.game.white, context.strings.white),
        black: _name(_c.game.black, context.strings.black),
        slogan: context.strings.slogan,
        images: images,
        startWhitePercent: startScore == null
            ? null
            : winPercent(startScore, Side.white),
        board: context.boardTheme,
      );
    });
  }

  void _change(VoidCallback change) {
    change();
    _rebuildScene();
  }

  Future<void> _editLine() async {
    final line = await Navigator.of(context).push(
      MaterialPageRoute<List<VideoMove>>(
        builder: (_) => LineEditorScreen(
          controller: _c,
          orientation: widget.orientation,
          line: _line,
        ),
      ),
    );
    if (!mounted || line == null || line.isEmpty) return;
    _change(() {
      _line = line;
      _part = VideoPart.ownLine;
    });
  }

  Future<String> _newPath() async {
    final moves = _chosen;
    // Uzunligi bir xil variantlar bir-birining ustiga yozilmasin.
    final own = _part == VideoPart.ownLine
        ? '-${sha1.convert(utf8.encode(lineText(moves))).toString().substring(0, 6)}'
        : '';
    final name =
        'Patzer2GM-${_c.game.id}-${moves.first.ply}-${moves.last.ply}$own-'
        '${_format.name}.mp4';
    return '${(await widget.folder()).path}${Platform.pathSeparator}$name';
  }

  Future<void> _create() async {
    final scene = _scene;
    if (scene == null) return;
    _ticker.stop();
    _cancelled = false;
    setState(() {
      _progress = 0;
      _path = null;
      _error = null;
    });
    String? path;
    String? error;
    final failed = context.strings.videoFailed;
    unawaited(keepScreenOn(true));
    try {
      path = await _newPath();
      await exportVideo(
        scene: scene,
        format: _format,
        encoder: widget.encoder,
        path: path,
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
        isCancelled: () => _cancelled,
        withSound: _withSound,
      );
    } on VideoCancelled {
      path = null;
    } on Exception {
      path = null;
      error = failed;
    }
    unawaited(keepScreenOn(false));
    if (!mounted) {
      _images?.dispose();
      return;
    }
    setState(() {
      _progress = null;
      _path = path;
      _error = error;
    });
    unawaited(_ticker.start());
  }

  Future<void> _save(String path) async {
    final strings = context.strings;
    String text;
    try {
      text = await PlatformVideoEncoder.saveToGallery(path)
          ? strings.videoSaved
          : Platform.isIOS
          ? strings.videoSaveDenied
          : strings.videoSaveUnsupported;
    } on Exception {
      text = strings.videoFailed;
    }
    if (!mounted) return;
    // Qisqa: pastdagi "Ulashish" tugmasini to'sib turmasin.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.videoTitle)),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final wide =
              box.maxWidth >= wideBreakpoint ||
              box.maxWidth > box.maxHeight * 1.2;
          final preview = Padding(
            padding: const EdgeInsets.all(12),
            child: _buildPreview(),
          );
          final options = SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: _buildOptions(),
          );
          final actions = Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: _buildActions(),
          );
          return wide
              ? Row(
                  children: [
                    Expanded(child: preview),
                    SizedBox(
                      width: (box.maxWidth * 0.45).clamp(300.0, 460.0),
                      child: Column(
                        children: [
                          Expanded(child: options),
                          actions,
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    SizedBox(height: box.maxHeight * 0.5, child: preview),
                    Expanded(child: options),
                    actions,
                  ],
                );
        },
      ),
    ),
  );

  Widget _buildPreview() {
    final scene = _scene;
    return Center(
      child: AspectRatio(
        aspectRatio: _format.width / _format.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: ColoredBox(
            color: pine,
            child: scene == null
                ? const Center(child: CircularProgressIndicator())
                : RepaintBoundary(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: VideoPainter(
                        scene: scene,
                        format: _format,
                        time: _time,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildOptions() {
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    final enabled = _progress == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<VideoPart>(
          showSelectedIcon: false,
          segments: [
            if (_moments.isNotEmpty)
              ButtonSegment(
                value: VideoPart.moment,
                label: Text(strings.videoMoment),
              ),
            ButtonSegment(
              value: VideoPart.range,
              label: Text(strings.videoRange),
            ),
            ButtonSegment(
              value: VideoPart.full,
              label: Text(strings.videoFull),
            ),
          ],
          // O'z varianti tanlanganda hech biri belgilanmaydi.
          emptySelectionAllowed: true,
          selected: {if (_part != VideoPart.ownLine) _part},
          onSelectionChanged: enabled
              ? (value) {
                  if (value.isNotEmpty) _change(() => _part = value.first);
                }
              : null,
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: enabled ? _editLine : null,
          icon: const Icon(Icons.edit_outlined),
          label: Text(
            _line.isEmpty ? strings.videoOwnLine : strings.videoEditLine,
          ),
        ),
        const SizedBox(height: 12),
        if (_part == VideoPart.ownLine)
          Text(lineText(_line), style: text.bodyLarge),
        if (_part == VideoPart.moment)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final move in _moments)
                ChoiceChip(
                  label: Text('${move.label} ${move.glyph!.symbol}'.trim()),
                  selected: move.ply == _moment,
                  onSelected: enabled
                      ? (_) => _change(() => _moment = move.ply)
                      : null,
                ),
            ],
          ),
        if (_part == VideoPart.range) ...[
          Text(
            strings.videoFromTo(
              _moves[_range.start.round() - 1].label,
              _moves[_range.end.round() - 1].label,
            ),
            style: text.bodyLarge,
          ),
          RangeSlider(
            min: 1,
            max: _moves.length.toDouble(),
            divisions: _moves.length > 1 ? _moves.length - 1 : null,
            values: _range,
            onChanged: enabled && _moves.length > 1
                ? (value) => _change(() => _range = value)
                : null,
          ),
        ],
        const SizedBox(height: 8),
        SegmentedButton<VideoFormat>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: VideoFormat.vertical,
              icon: const Icon(Icons.crop_portrait),
              label: Text(strings.videoVertical),
            ),
            ButtonSegment(
              value: VideoFormat.square,
              icon: const Icon(Icons.crop_square),
              label: Text(strings.videoSquare),
            ),
          ],
          selected: {_format},
          onSelectionChanged: enabled
              ? (value) => _change(() => _format = value.first)
              : null,
        ),
        if (_part != VideoPart.ownLine)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.videoNames),
            value: _showsNames,
            onChanged: enabled
                ? (value) => _change(() => _showsNames = value)
                : null,
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.videoWithSound),
          subtitle: Text(strings.videoSoundHint),
          value: _withSound,
          onChanged: enabled
              ? (value) => _change(() => _withSound = value)
              : null,
        ),
        if (_scene case final scene?)
          Text(
            strings.videoLength(scene.script.duration.round()),
            style: text.bodySmall,
          ),
      ],
    );
  }

  Widget _buildActions() {
    final strings = context.strings;
    if (_progress case final progress?) {
      return Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strings.videoCreating((progress * 100).floor())),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: progress),
              ],
            ),
          ),
          const SizedBox(width: 10),
          TextButton(
            onPressed: _cancelled
                ? null
                : () => setState(() => _cancelled = true),
            child: Text(strings.cancel),
          ),
        ],
      );
    }
    final path = _path;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?) ...[
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 8),
        ],
        if (path == null)
          FilledButton.icon(
            onPressed: _scene == null ? null : _create,
            icon: const Icon(Icons.movie_creation_outlined),
            label: Text(strings.videoCreate),
          )
        else if (Platform.isWindows) ...[
          Text(strings.videoInDownloads),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => PlatformVideoEncoder.reveal(path),
            icon: const Icon(Icons.folder_open),
            label: Text(strings.videoReveal),
          ),
        ] else
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _save(path),
                  icon: const Icon(Icons.download),
                  label: Text(strings.videoSave),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => PlatformVideoEncoder.share(path),
                  icon: const Icon(Icons.share),
                  label: Text(strings.videoShare),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
