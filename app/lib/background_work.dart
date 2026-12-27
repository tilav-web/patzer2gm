import 'dart:async';

import 'package:flutter/services.dart';

import 'l10n/strings.dart';

/// Ish tugaganda ilova ochiq bo'lmasa chiqadigan bildirishnoma.
/// [done]: ish oxirigacha bajarildi.
typedef BackgroundNote = ({String title, String text, bool done});

/// Ilovadan chiqilganda ham tahlilni davom ettiradi va borishini ko'rsatadi:
/// Android'da bildirishnomada, iPhone'da Dynamic Island va qulflangan ekranda.
///
/// Eski iPhone'larda (iOS 26 gacha) tizim uzoq hisoblashga ruxsat bermaydi:
/// tahlil to'xtatiladi va shu haqda bildirishnoma chiqadi. Kompyuterda bularning
/// keragi yo'q, chaqiruvlar hech narsa qilmaydi.
class BackgroundWork {
  BackgroundWork(this._strings);

  static const _channel = MethodChannel('patzer2gm/background');

  final Strings Function() _strings;

  /// Oxirgi boshlangani ko'rsatiladi. Dvijok bitta, shuning uchun aynan u
  /// ishlayotgan bo'ladi.
  final _jobs = <BackgroundJob>[];
  bool _enabled = false;
  bool _continues = false;

  /// Ilovadan chiqilsa ham tahlil davom etadimi.
  bool get continues => _continues;

  Future<void> load() async {
    try {
      _continues = await _channel.invokeMethod<bool>('load') ?? false;
      _enabled = true;
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'stop') _jobs.lastOrNull?._onStop();
    });
  }

  /// [asks]: ishni foydalanuvchi tugma bilan boshladi, bildirishnomaga ruxsat
  /// so'rash o'rinli.
  BackgroundJob begin({
    required String title,
    required Duration time,
    required void Function() onStop,
    bool asks = false,
  }) {
    final job = BackgroundJob._(this, title, time, onStop);
    _jobs.add(job);
    if (asks) _invoke('ask');
    _show(job);
    return job;
  }

  void _show(BackgroundJob job) {
    if (_jobs.lastOrNull != job) return;
    final strings = _strings();
    _invoke('show', {
      'title': job._title,
      'text': strings.workLeft(job._time),
      'progress': (job._progress * 1000).round(),
      'seconds': job._time.inSeconds,
      'stop': strings.stop,
      'channel': strings.workChannel,
      'pausedTitle': strings.workPaused,
      'pausedText': strings.workPausedText,
    });
  }

  void _end(BackgroundJob job, BackgroundNote? note) {
    if (!_jobs.remove(job)) return;
    final next = _jobs.lastOrNull;
    if (next != null) return _show(next);
    _invoke('end', {
      'title': note?.title,
      'text': note?.text,
      'done': note?.done ?? false,
    });
  }

  /// Ko'rsatib bo'lmasa ham tahlil davom etaveradi.
  Future<void> _invoke(String method, [Object? arguments]) async {
    if (!_enabled) return;
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on PlatformException {
      // Yuqoridagi sabab.
    }
  }
}

/// Bitta davomli ish.
class BackgroundJob {
  BackgroundJob._(this._work, this._title, this._time, this._onStop);

  /// Bildirishnoma bundan tez-tez yangilansa, tizim uni tashlab yuboradi.
  static const _interval = Duration(seconds: 1);

  final BackgroundWork _work;
  final void Function() _onStop;
  final _sinceShown = Stopwatch()..start();
  String _title;
  Duration _time;
  double _progress = 0;

  void update({
    String? title,
    required Duration time,
    required double progress,
  }) {
    _title = title ?? _title;
    _time = time;
    _progress = progress.clamp(0, 1);
    if (_sinceShown.elapsed < _interval) return;
    _sinceShown.reset();
    _work._show(this);
  }

  /// Takror chaqirilsa zarari yo'q.
  void end([BackgroundNote? note]) => _work._end(this, note);
}
