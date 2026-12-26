import 'dart:typed_data';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patzer2gm/l10n/strings.dart';
import 'package:patzer2gm/video/video_encoder.dart';
import 'package:patzer2gm/video/video_export.dart';
import 'package:patzer2gm/video/video_painter.dart';
import 'package:patzer2gm/video/video_script.dart';
import 'package:patzer2gm/video/video_sound.dart';
import 'package:patzer2gm/widgets/game_board.dart';

class _FakeEncoder implements VideoEncoder {
  _FakeEncoder({this.failsAbove});

  /// Shundan keng kadrni qabul qilmaydi.
  final int? failsAbove;
  final starts = <(int, int)>[];
  final sounds = <int?>[];
  final repeats = <int>[];
  final sizes = <int>{};
  bool finished = false;
  int cancels = 0;

  @override
  Future<void> start(
    String path, {
    required int width,
    required int height,
    required int fps,
    Uint8List? sound,
  }) async {
    starts.add((width, height));
    sounds.add(sound?.length);
    if (failsAbove case final limit? when width > limit) {
      throw Exception('katta');
    }
  }

  @override
  Future<void> addFrame(Uint8List rgba, {int repeat = 1}) async {
    sizes.add(rgba.length);
    repeats.add(repeat);
  }

  @override
  Future<void> finish() async => finished = true;

  @override
  Future<void> cancel() async => cancels++;
}

List<VideoMove> _moves(
  List<String> sans, [
  Map<int, MoveGlyph> glyphs = const {},
]) {
  Position position = Chess.initial;
  return [
    for (final (i, san) in sans.indexed)
      () {
        final before = position;
        final move = position.parseSan(san)!;
        position = position.playUnchecked(move);
        return VideoMove(
          ply: i + 1,
          before: before,
          after: position,
          move: move,
          to: move.to,
          label: san,
          glyph: glyphs[i + 1],
          title: 'Sarlavha',
        );
      }(),
  ];
}

void main() {
  const mate = ['f3', 'e5', 'g4', 'Qh4#'];

  test("tanlangan yurish va yakuniy reklama vaqti", () {
    final script = VideoScript(_moves(mate), main: 3);
    expect(script.shots.map((s) => s.highlighted), [false, false, true, false]);
    expect(script.shots[2].hold, greaterThan(script.shots[1].hold * 3));
    expect(script.at(0).shot, isNull);
    expect(script.at(script.shots.last.end).outro, 0);
    expect(script.at(script.duration - 0.1).outro, 1);
    expect(script.duration, lessThan(12));
  });

  test(
    "to'liq o'yin: mat va muhimlari ta'kidlanadi, bir daqiqadan oshmaydi",
    () {
      final script = VideoScript(
        _moves(mate, {1: MoveGlyph.best, 3: MoveGlyph.blunder}),
      );
      expect(script.shots.map((s) => s.highlighted), [
        false,
        false,
        true,
        true,
      ]);

      final long = [
        for (var i = 0; i < 50; i++) ...['Nf3', 'Nf6', 'Ng1', 'Ng8'],
      ];
      final many = VideoScript(
        _moves(long, {for (var i = 1; i <= 200; i++) i: MoveGlyph.great}),
      );
      expect(many.shots.where((s) => s.highlighted), hasLength(8));
      expect(many.duration, lessThan(90));
      expect(
        VideoScript(_moves(long.take(80).toList())).duration,
        lessThan(60),
      );
    },
  );

  test("doskadagi o'zgarish: rokirovka, yo'l-yo'lakay olish, aylanish", () {
    ({int moving, int captured}) change(String fen, String uci) {
      final before = Chess.fromSetup(Setup.parseFen(fen));
      final after = before.playUnchecked(
        before.normalizeMove(Move.parse(uci)!),
      );
      final c = boardChange(before.board, after.board);
      return (moving: c.moving.length, captured: c.captured.length);
    }

    expect(change('4k3/8/8/8/8/8/8/4K2R w K - 0 1', 'e1g1'), (
      moving: 2,
      captured: 0,
    ));
    expect(change('4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1', 'e5d6'), (
      moving: 1,
      captured: 1,
    ));
    expect(change('1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1', 'a7b8q'), (
      moving: 1,
      captured: 1,
    ));
  });

  test("rokirovkada belgi shoh borgan katakda", () {
    final castling = Chess.fromSetup(
      Setup.parseFen('4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1'),
    );
    Square target(String uci) => shownTarget(castling, Move.parse(uci)!);
    expect(target('e1h1'), Square.g1);
    expect(target('e1g1'), Square.g1);
    expect(target('e1a1'), Square.c1);
    expect(target('h1h5'), Square.h5);
  });

  test('tovushlar dona tekkan paytda chiqadi', () {
    final script = VideoScript(
      _moves(['e4', 'd5', 'exd5'], {3: MoveGlyph.great}),
      main: 3,
    );
    final sounds = videoSounds(script);
    expect(sounds.map((s) => s.$2), [
      VideoSound.move,
      VideoSound.move,
      VideoSound.capture,
      VideoSound.great,
      VideoSound.outro,
    ]);
    final samples = renderSound(script).buffer.asInt16List();
    expect(samples.length, script.frameCount * 1470);
    int loudest(double from, double to) => samples
        .sublist((from * soundRate).round(), (to * soundRate).round())
        .fold(0, (a, b) => b.abs() > a ? b.abs() : a);
    final landing = sounds.first.$1;
    expect(loudest(0, landing - 0.01), 0);
    expect(loudest(landing, landing + 0.05), greaterThan(5000));
    expect(samples.every((s) => s.abs() < 32000), isTrue);
    expect(samples.last, 0);

    // Mat boshqa har qanday belgidan ustun, oddiy yurishda qo'shimcha yo'q.
    expect(
      videoSounds(VideoScript(_moves(mate, {4: MoveGlyph.brilliant})))
          .map((s) => s.$2)
          .skip(4),
      [VideoSound.mate, VideoSound.outro],
    );
    expect(
      videoSounds(
        VideoScript(_moves(['Nf3', 'Nf6', 'g3', 'g6', 'Bg2', 'Bg7', 'O-O'])),
      )[6].$2,
      VideoSound.castle,
    );
  });

  test("tomoshabinga aytilgan g'oyada \"siz\" yo'q", () {
    const coach = Strings();
    for (final kind in IdeaKind.values) {
      final text = coach.coach.idea(
        MoveIdea(
          kind,
          piece: Role.knight,
          targets: const [Role.rook, Role.queen],
          threat: Move.parse('e2e4')! as NormalMove,
          squares: (2, 8),
        ),
        mine: null,
      );
      expect(
        text.toLowerCase(),
        isNot(matches(RegExp(r"\bsiz|ngiz"))),
        reason: '$kind: $text',
      );
    }
  });

  group('eksport', () {
    late VideoScene scene;
    Future<void> prepare(WidgetTester tester) async {
      final moves = _moves(mate, {4: MoveGlyph.brilliant});
      scene = VideoScene(
        script: VideoScript(moves, main: 4),
        start: moves.first.before,
        orientation: Side.black,
        white: 'Oq',
        black: 'Qora',
        slogan: 'Shior',
        images: (await tester.runAsync(VideoImages.load))!,
      );
    }

    Future<void> export(_FakeEncoder encoder, {bool Function()? isCancelled}) =>
        exportVideo(
          scene: scene,
          format: VideoFormat.square,
          encoder: encoder,
          path: 'x.mp4',
          onProgress: (_) {},
          isCancelled: isCancelled ?? () => false,
        );

    testWidgets("harakatsiz kadr bir marta chiziladi", (tester) async {
      await prepare(tester);
      final encoder = _FakeEncoder();
      await tester.runAsync(() => export(encoder));
      expect(encoder.finished, isTrue);
      expect(encoder.sizes, {1080 * 1080 * 4});
      final total = encoder.repeats.reduce((a, b) => a + b);
      expect(total, scene.script.frameCount);
      expect(encoder.repeats.length, lessThan(total * 0.7));
    });

    testWidgets("katta o'lcham bo'lmasa, kichigi yasaladi", (tester) async {
      await prepare(tester);
      final encoder = _FakeEncoder(failsAbove: 720);
      await tester.runAsync(() => export(encoder));
      expect(encoder.starts, [(1080, 1080), (720, 720)]);
      final bytes = scene.script.frameCount * 1470 * 2;
      expect(encoder.sounds, [bytes, bytes]);
      expect(encoder.sizes, {720 * 720 * 4});
      expect(encoder.finished, isTrue);
    });

    testWidgets("bekor qilish", (tester) async {
      await prepare(tester);
      final encoder = _FakeEncoder();
      await tester.runAsync(
        () => expectLater(
          export(encoder, isCancelled: () => encoder.repeats.length > 3),
          throwsA(isA<VideoCancelled>()),
        ),
      );
      expect(encoder.finished, isFalse);
      expect(encoder.cancels, 1);
      expect(encoder.starts, hasLength(1));
    });
  });
}
