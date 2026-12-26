import 'dart:ui' as ui;

import 'video_encoder.dart';
import 'video_painter.dart';
import 'video_script.dart';
import 'video_sound.dart';

/// Foydalanuvchi videoni bekor qildi.
class VideoCancelled implements Exception {
  const VideoCancelled();
}

/// [scene] ni [path] ga MP4 qilib yozadi. [onProgress] 0..1.
///
/// Kodlovchi to'liq o'lchamni qabul qilmasa, kichikroqda qayta urinadi.
Future<void> exportVideo({
  required VideoScene scene,
  required VideoFormat format,
  required VideoEncoder encoder,
  required String path,
  required void Function(double progress) onProgress,
  required bool Function() isCancelled,
  bool withSound = true,
}) async {
  final sound = withSound ? renderSound(scene.script) : null;
  try {
    await encoder.start(
      path,
      width: format.width,
      height: format.height,
      fps: VideoScript.fps,
      sound: sound,
    );
    await _write(scene, format, 1, encoder, onProgress, isCancelled);
  } on VideoCancelled {
    await encoder.cancel();
    rethrow;
  } on Exception {
    await encoder.cancel();
    // 720 piksel: deyarli har qanday qurilma uddalaydi.
    const scale = 2 / 3;
    try {
      await encoder.start(
        path,
        width: (format.width * scale).round(),
        height: (format.height * scale).round(),
        fps: VideoScript.fps,
        sound: sound,
      );
      await _write(scene, format, scale, encoder, onProgress, isCancelled);
    } on Object {
      await encoder.cancel();
      rethrow;
    }
  }
}

Future<void> _write(
  VideoScene scene,
  VideoFormat format,
  double scale,
  VideoEncoder encoder,
  void Function(double) onProgress,
  bool Function() isCancelled,
) async {
  final script = scene.script;
  final count = script.frameCount;
  for (var i = 0; i < count;) {
    if (isCancelled()) throw const VideoCancelled();
    final moment = script.at(i / VideoScript.fps);
    // Harakatsiz kadr bir marta chiziladi.
    var next = i + 1;
    while (next < count && script.at(next / VideoScript.fps) == moment) {
      next++;
    }
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)..scale(scale);
    paintMoment(canvas, scene, format, moment);
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (format.width * scale).round(),
      (format.height * scale).round(),
    );
    final data = await image.toByteData();
    image.dispose();
    picture.dispose();
    await encoder.addFrame(data!.buffer.asUint8List(), repeat: next - i);
    i = next;
    onProgress(i / count);
  }
  if (isCancelled()) throw const VideoCancelled();
  await encoder.finish();
}
