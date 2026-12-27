import 'dart:io';

import 'package:flutter/services.dart';

import 'video_sound.dart';

/// Kadrlardan MP4 (H.264) fayl yasaydi.
abstract interface class VideoEncoder {
  /// [sound]: bir kanalli 16 bitli PCM, soniyasiga [soundRate], uzunligi
  /// videoga teng. `null` bo'lsa, video ovozsiz.
  Future<void> start(
    String path, {
    required int width,
    required int height,
    required int fps,
    Uint8List? sound,
  });

  /// [rgba] kadri ketma-ket [repeat] marta.
  Future<void> addFrame(Uint8List rgba, {int repeat = 1});
  Future<void> finish();

  /// Yarim faylni ham o'chiradi.
  Future<void> cancel();
}

/// Tizimning o'z kodlovchisi: Android'da MediaCodec, iPhone'da AVAssetWriter,
/// Windows'da Media Foundation.
class PlatformVideoEncoder implements VideoEncoder {
  const PlatformVideoEncoder();

  static const _channel = MethodChannel('patzer2gm/video');

  static bool get isSupported =>
      Platform.isAndroid || Platform.isIOS || Platform.isWindows;

  @override
  Future<void> start(
    String path, {
    required int width,
    required int height,
    required int fps,
    Uint8List? sound,
  }) => _channel.invokeMethod<void>('start', {
    'path': path,
    'width': width,
    'height': height,
    'fps': fps,
    'sound': sound,
    'soundRate': soundRate,
  });

  @override
  Future<void> addFrame(Uint8List rgba, {int repeat = 1}) =>
      _channel.invokeMethod<void>('frame', {'rgba': rgba, 'repeat': repeat});

  @override
  Future<void> finish() => _channel.invokeMethod<void>('finish');

  @override
  Future<void> cancel() => _channel.invokeMethod<void>('cancel');

  /// Telefonning "ulashish" oynasi.
  static Future<void> share(String path) =>
      _channel.invokeMethod<void>('share', path);

  /// Galereyaga saqlaydi. Eski Android'da (10 dan past) yoki iPhone'da ruxsat
  /// berilmasa `false`.
  static Future<bool> saveToGallery(String path) async =>
      await _channel.invokeMethod<bool>('save', path) ?? false;

  /// Windows'da faylni papkasida belgilab ochadi.
  static Future<void> reveal(String path) =>
      Process.start('explorer.exe', ['/select,', path]);
}
