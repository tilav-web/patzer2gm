import 'dart:math' as math;
import 'dart:typed_data';

import 'package:analysis_core/analysis_core.dart';

import 'video_script.dart';

/// Videodagi tovushlar. Hammasi shu yerda hisoblab yasaladi, shuning uchun
/// begona fayl va litsenziya kerak emas.
enum VideoSound { move, capture, castle, great, brilliant, error, mate, outro }

/// Ovoz namunalari, soniyasiga.
const soundRate = 44100;

/// Qaysi soniyada qaysi tovush chiqishi.
List<(double, VideoSound)> videoSounds(VideoScript script) => [
  for (final shot in script.shots) ...[
    // Dona katakka tekkan payt.
    (shot.start + shot.slide, _landing(shot.move)),
    if (shot.highlighted)
      if (_accent(shot.move) case final accent?)
        (shot.start + shot.slide + _accentDelay, accent),
  ],
  (script.outroStart + _accentDelay, VideoSound.outro),
];

/// Belgi chiqishi bilan bir vaqtga to'g'ri keladi.
const _accentDelay = 0.12;

VideoSound _landing(VideoMove move) {
  if (move.label.contains('O-O')) return VideoSound.castle;
  return move.after.board.occupied.size < move.before.board.occupied.size
      ? VideoSound.capture
      : VideoSound.move;
}

VideoSound? _accent(VideoMove move) => move.after.isCheckmate
    ? VideoSound.mate
    : switch (move.glyph) {
        MoveGlyph.brilliant => VideoSound.brilliant,
        MoveGlyph.great => VideoSound.great,
        final glyph? when glyph.isError => VideoSound.error,
        _ => null,
      };

/// Butun video ovozi: bir kanalli 16 bitli PCM, soniyasiga [soundRate].
/// Uzunligi kadrlar soniga aniq teng.
Uint8List renderSound(VideoScript script) {
  final mix = Float64List(script.frameCount * soundRate ~/ VideoScript.fps);
  final ready = <VideoSound, Float64List>{};
  for (final (time, sound) in videoSounds(script)) {
    final samples = ready[sound] ??= _synthesize(sound);
    final start = (time * soundRate).round();
    final count = math.min(samples.length, mix.length - start);
    for (var i = 0; i < count; i++) {
      mix[start + i] += samples[i];
    }
  }
  // Oxiri "chirt" etib uzilmasin.
  final fade = math.min(soundRate ~/ 5, mix.length);
  for (var i = 0; i < fade; i++) {
    mix[mix.length - 1 - i] *= i / fade;
  }
  final result = ByteData(mix.length * 2);
  for (var i = 0; i < mix.length; i++) {
    // Tovushlar ustma-ust tushsa ham buzilmaydi.
    final value = _tanh(mix[i]);
    result.setInt16(i * 2, (value * 32000).round(), Endian.little);
  }
  return result.buffer.asUint8List();
}

double _tanh(double x) => 1 - 2 / (math.exp(2 * x) + 1);

Float64List _synthesize(VideoSound sound) {
  switch (sound) {
    case VideoSound.move:
      return _track(0.3, (t) => _knock(t, 0, 0.75, 1));
    case VideoSound.capture:
      // Dona donaga, keyin taxtaga tegadi.
      return _track(0.35, (t) {
        _knock(t, 0, 0.6, 1.5);
        _knock(t, 0.05, 0.95, 0.9);
      });
    case VideoSound.castle:
      return _track(0.45, (t) {
        _knock(t, 0, 0.7, 1);
        _knock(t, 0.13, 0.65, 1.12);
      });
    case VideoSound.great:
      return _track(1.3, (t) {
        _bell(t, 0, 783.99, 0.2);
        _bell(t, 0.09, 1174.66, 0.22);
      });
    case VideoSound.brilliant:
      return _track(1.8, (t) {
        _bell(t, 0, 783.99, 0.18);
        _bell(t, 0.08, 987.77, 0.18);
        _bell(t, 0.16, 1174.66, 0.2);
        _bell(t, 0.24, 1567.98, 0.24);
      });
    case VideoSound.error:
      return _track(0.9, (t) {
        _hum(t, 0, 311.13, 0.28);
        _hum(t, 0.16, 233.08, 0.32);
      });
    case VideoSound.mate:
      return _track(1.9, (t) {
        for (final (i, note) in const [392.0, 523.25, 659.26, 783.99].indexed) {
          _bell(t, i * 0.02, note, 0.2);
        }
        _hum(t, 0, 130.81, 0.35);
      });
    case VideoSound.outro:
      return _track(1.6, (t) {
        for (final (i, note) in const [392.0, 493.88, 587.33, 783.99].indexed) {
          _bell(t, i * 0.1, note, 0.2);
        }
        _hum(t, 0, 196, 0.2);
      });
  }
}

Float64List _track(double seconds, void Function(Float64List) fill) {
  final track = Float64List((seconds * soundRate).round());
  fill(track);
  // Har bir tovush sokin tugaydi.
  final fade = track.length ~/ 5;
  for (var i = 0; i < fade; i++) {
    track[track.length - 1 - i] *= i / fade;
  }
  return track;
}

void _add(Float64List track, double at, double Function(double time) wave) {
  final start = (at * soundRate).round();
  for (var i = start; i < track.length; i++) {
    track[i] += wave((i - start) / soundRate);
  }
}

/// Yog'och donaning taxtaga tegishi. [pitch] kattaroq bo'lsa, ingichkaroq.
void _knock(Float64List track, double at, double volume, double pitch) {
  final random = math.Random(7);
  var noise = 0.0;
  _add(track, at, (t) {
    noise += 0.35 * (random.nextDouble() * 2 - 1 - noise);
    double body(double hertz, double decay) =>
        math.sin(2 * math.pi * hertz * pitch * t) * math.exp(-t / decay);
    final attack = math.min(1.0, t / 0.0008);
    return volume *
        attack *
        (0.55 * body(235, 0.035) +
            0.4 * body(610, 0.018) +
            0.2 * body(1480, 0.008) +
            0.9 * noise * math.exp(-t / 0.006));
  });
}

/// Tiniq jarang.
void _bell(Float64List track, double at, double hertz, double volume) =>
    _add(track, at, (t) {
      double part(double ratio, double level, double decay) =>
          level *
          math.sin(2 * math.pi * hertz * ratio * t) *
          math.exp(-t / decay);
      return volume *
          math.min(1, t / 0.003) *
          (part(1, 1, 0.45) + part(2, 0.35, 0.25) + part(3.01, 0.12, 0.12));
    });

/// Past va yumshoq ohang.
void _hum(Float64List track, double at, double hertz, double volume) =>
    _add(track, at, (t) {
      double part(double ratio, double level) =>
          level * math.sin(2 * math.pi * hertz * ratio * t);
      return volume *
          math.min(1, t / 0.012) *
          math.exp(-t / 0.22) *
          (part(1, 1) + part(2, 0.4) + part(3, 0.2));
    });
