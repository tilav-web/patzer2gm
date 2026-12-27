import 'dart:async';
import 'dart:io' hide File;
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:patzer2gm/video/video_encoder.dart';
import 'package:patzer2gm/video/video_export.dart';
import 'package:patzer2gm/video/video_painter.dart';
import 'package:patzer2gm/video/video_script.dart';

const out = '/tmp/patzer';

class Spy implements VideoEncoder {
  Spy(this.name);
  final String name;
  final inner = const PlatformVideoEncoder();
  int frame = 0;
  int calls = 0;
  int starts = 0;
  @override
  Future<void> start(String path, {required int width, required int height, required int fps, Uint8List? sound}) {
    starts++;
    return inner.start(path, width: width, height: height, fps: fps, sound: sound);
  }
  @override
  Future<void> addFrame(Uint8List rgba, {int repeat = 1}) async {
    if (calls++ % 40 == 0) {
      io.File('$out/$name-$frame.rgba').writeAsBytesSync(rgba);
    }
    await inner.addFrame(rgba, repeat: repeat);
    frame += repeat;
  }
  @override
  Future<void> finish() => inner.finish();
  @override
  Future<void> cancel() => inner.cancel();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('video', (tester) async {
    await tester.runAsync(() async {
      Directory(out).createSync(recursive: true);
      Position position = Chess.initial;
      final moves = <VideoMove>[];
      for (final (i, san) in ['f3', 'e5', 'g4', 'Qh4#'].indexed) {
        final before = position;
        final move = position.parseSan(san)!;
        position = position.playUnchecked(move);
        moves.add(VideoMove(ply: i + 1, before: before, after: position, move: move, to: move.to, label: san, glyph: i == 3 ? MoveGlyph.brilliant : null, title: 'Sarlavha'));
      }
      final scene = VideoScene(script: VideoScript(moves, main: 4), start: moves.first.before, orientation: Side.black, white: 'Oq', black: 'Qora', slogan: 'Shior', images: await VideoImages.load());
      for (final (format, sound) in [(VideoFormat.vertical, true), (VideoFormat.square, false)]) {
        final spy = Spy(format.name);
        final path = '$out/${format.name}.mp4';
        // Eski fayl ustiga ham yozilishi kerak.
        io.File(path).writeAsStringSync('eski');
        final watch = Stopwatch()..start();
        await exportVideo(scene: scene, format: format, encoder: spy, path: path, onProgress: (_) {}, isCancelled: () => false, withSound: sound);
        print('NATIJA ${format.name}: ${spy.frame} kadr, kutilgan ${scene.script.frameCount}, ${watch.elapsedMilliseconds} ms');
        expect(spy.starts, 1, reason: "kichik o'lchamga tushmasin");
        expect(spy.frame, scene.script.frameCount);
      }
      var n = 0;
      await expectLater(exportVideo(scene: scene, format: VideoFormat.square, encoder: const PlatformVideoEncoder(), path: '$out/bekor.mp4', onProgress: (_) {}, isCancelled: () => n++ > 5), throwsA(isA<VideoCancelled>()));
      expect(io.File('$out/bekor.mp4').existsSync(), isFalse);
      const e = PlatformVideoEncoder();
      await expectLater(e.start('/yoq/papka/x.mp4', width: 1080, height: 1080, fps: 30), throwsA(anything));
      await e.cancel();
      try {
        final saved = await PlatformVideoEncoder.saveToGallery('$out/vertical.mp4').timeout(const Duration(seconds: 25));
        print('NATIJA galereya: $saved');
      } catch (x) {
        print('NATIJA galereya xato: $x');
      }
      await PlatformVideoEncoder.share('$out/vertical.mp4');
      print('NATIJA ulashish ochildi');
      await Future<void>.delayed(const Duration(seconds: 12));
    });
  }, timeout: const Timeout(Duration(minutes: 10)));
}
