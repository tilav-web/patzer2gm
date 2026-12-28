import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../app_store.dart';
import '../l10n/language.dart';
import 'server_api.dart';

/// Yuborilishi mumkin bo'lgan voqealar, boshqasini server qabul qilmaydi:
/// server/src/telemetry.rs.
enum TelemetryEvent {
  open('open'),
  section('section'),
  analysisStarted('analysis_started'),
  analysisFinished('analysis_finished'),
  analysisStopped('analysis_stopped'),
  exerciseSolved('exercise_solved'),
  lessonStarted('lesson_started'),
  lessonFinished('lesson_finished'),
  lessonLeft('lesson_left'),
  unexpectedExit('unexpected_exit'),

  /// Yangilik ekranda ko'rindi va bildirishnomasi bosildi.
  newsSeen('news_seen'),
  newsOpened('news_opened');

  const TelemetryEvent(this.key);

  final String key;
}

enum FeedbackKind { problem, idea, other }

/// Statistika, xatoliklar va fikrlar.
///
/// Birinchi ikkitasi faqat foydalanuvchi rozi bo'lgandan keyin yuboriladi.
/// Username, o'yinlar va fayl manzillari hech qachon yuborilmaydi.
class Telemetry extends ChangeNotifier {
  Telemetry(
    this._storage,
    this._api,
    this._settings, {
    List<String> Function()? usernames,
    this.build = appBuild,
    String? platform,
  }) : _usernames = usernames ?? (() => const []),
       _platform = platform ?? Platform.operatingSystem;

  static const _name = 'telemetry';

  /// Statistikaga yangi narsa qo'shilsa oshiriladi: oldingi rozilik uni
  /// qamramaydi, shuning uchun qaytadan so'raladi (PRIVACY.md).
  static const _consent = 2;

  /// Ilova ochiq turganda bor fayl. Keyingi safar ham turgan bo'lsa, ilova
  /// yopilmagan, o'chib qolgan: dvijokning yiqilishi Dart'da ko'rinmaydi.
  static const _running = 'running';

  static const _sendAfter = Duration(seconds: 10);

  /// Shuncha vaqtdan keyin qaytilsa, bu yangi kirish.
  static const _newVisit = Duration(minutes: 30);
  static const _batchSize = 50;
  static const _maxQueue = 300;
  static const _maxCrashes = 10;

  final TextStorage _storage;
  final ServerApi _api;
  final AppSettings _settings;
  final List<String> Function() _usernames;
  final int build;
  final String _platform;

  bool? _allowed;

  /// Rozilikdan keyin yasaladigan tasodifiy belgi. Rozilik qaytarib olinsa,
  /// serverdagisi o'chirilguncha saqlanadi.
  String? _install;
  var _queue = <(Map<String, Object?>, DateTime)>[];
  Timer? _timer;
  Future<void>? _sending;
  final _crashes = <String>{};
  AppLifecycleListener? _lifecycle;
  DateTime? _left;

  bool get isEnabled => _api.isEnabled;
  bool get isAllowed => isEnabled && _allowed == true;

  /// Hali so'ralmagan.
  bool get shouldAsk => isEnabled && _allowed == null;

  /// Fikr bilan birga ketadigan ma'lumot, formada ham ko'rsatiladi.
  String get system {
    final text = '$_platform ${Platform.operatingSystemVersion}';
    return text.length > 100 ? text.substring(0, 100) : text;
  }

  AppLanguage get language => _settings.language;

  Future<void> load() async {
    if (!isEnabled) return;
    try {
      final text = await _storage.read(_name);
      if (text == null) return;
      final json = jsonDecode(text) as Map<String, dynamic>;
      _install = json['install'] as String?;
      final allowed = json['allowed'] as bool;
      // Rad etgan odam qayta bezovta qilinmaydi.
      _allowed = allowed && json['consent'] != _consent ? null : allowed;
    } on FileSystemException catch (e) {
      debugPrint("Statistika tanlovi o'qilmadi: $e");
    } on FormatException catch (e) {
      debugPrint('Statistika tanlovi buzilgan: $e');
    } on TypeError catch (e) {
      debugPrint('Statistika tanlovi buzilgan: $e');
    }
  }

  Future<void> start() async {
    if (!isEnabled) return;
    _lifecycle = AppLifecycleListener(onHide: _onHide, onShow: _onShow);
    if (_allowed == false) return _forget();
    if (!isAllowed) return;
    add(TelemetryEvent.open);
    if (!_tracksExit) return;
    try {
      if (await _storage.read(_running) != null) {
        add(TelemetryEvent.unexpectedExit);
      }
    } on FileSystemException catch (e) {
      debugPrint("Belgi o'qilmadi: $e");
    }
    await _markRunning(true);
  }

  /// Kompyuterda dvijok alohida dastur, u yiqilsa ham ilova ishlayveradi.
  bool get _tracksExit => _platform == 'android' || _platform == 'ios';

  /// Telefonda fondagi ilovani tizimning o'zi yopadi, bu yiqilish emas.
  void _onHide() {
    _left = DateTime.now();
    unawaited(_send());
    unawaited(_markRunning(false));
  }

  void _onShow() {
    final left = _left;
    if (left != null && DateTime.now().difference(left) > _newVisit) {
      add(TelemetryEvent.open);
    }
    unawaited(_markRunning(true));
  }

  Future<void> _markRunning(bool running) async {
    if (!_tracksExit) return;
    try {
      if (running && isAllowed) {
        await _storage.write(_running, '');
      } else {
        await _storage.delete(_running);
      }
    } on FileSystemException catch (e) {
      debugPrint('Belgi yozilmadi: $e');
    }
  }

  // ---------- Rozilik ----------

  Future<void> choose({required bool allowed}) async {
    if (_allowed == allowed) return;
    _allowed = allowed;
    if (allowed) {
      _install ??= _randomId();
      add(TelemetryEvent.open);
    } else {
      _timer?.cancel();
      _timer = null;
      _queue.clear();
    }
    notifyListeners();
    await _save();
    await _markRunning(allowed);
    if (!allowed) await _forget();
  }

  /// Serverdagisini o'chiradi. Internet bo'lmasa, ilova keyingi ochilganda
  /// yana urinadi.
  Future<void> _forget() async {
    // Yo'ldagi so'rov o'chirilganini qaytadan yozib qo'ymasin.
    await _sending;
    final install = _install;
    if (install == null) return;
    try {
      await _api.delete('installs/$install');
    } on Exception catch (e) {
      debugPrint("Statistika o'chirilmadi: $e");
      return;
    }
    if (_allowed != false) return;
    _install = null;
    await _save();
  }

  Future<void> _save() async {
    try {
      await _storage.write(
        _name,
        jsonEncode({
          'allowed': _allowed,
          'consent': _consent,
          'install': _install,
        }),
      );
    } on FileSystemException catch (e) {
      debugPrint('Statistika tanlovi saqlanmadi: $e');
    }
  }

  static String _randomId() {
    final random = Random.secure();
    return [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  // ---------- Voqealar ----------

  void add(TelemetryEvent event, {String? detail, int? value}) {
    if (!isAllowed) return;
    if (_queue.length >= _maxQueue) _queue.removeAt(0);
    _queue.add((
      {'name': event.key, 'detail': detail, 'value': value},
      DateTime.now(),
    ));
    _timer ??= Timer(_sendAfter, _send);
  }

  Future<void> _send() {
    _timer?.cancel();
    _timer = null;
    return _sending ??= _sendAll().whenComplete(() => _sending = null);
  }

  Future<void> _sendAll() async {
    while (_queue.isNotEmpty && isAllowed) {
      final batch = _queue.take(_batchSize).toList();
      _queue = _queue.sublist(batch.length);
      final now = DateTime.now();
      try {
        await _api.post('events', {
          'install': _installJson(),
          'events': [
            for (final (event, at) in batch)
              {...event, 'ago': now.difference(at).inSeconds.clamp(0, 1 << 30)},
          ],
        });
      } on ServerRefused catch (e) {
        // Qayta yuborilsa ham javob o'zgarmaydi.
        debugPrint('Voqealar qabul qilinmadi: $e');
      } on Exception catch (e) {
        debugPrint('Voqealar yuborilmadi: $e');
        // Keyingi voqea yoki ilovadan chiqish yana yuborib ko'radi.
        if (isAllowed) _queue = [...batch, ..._queue];
        return;
      }
    }
  }

  Map<String, Object?> _installJson() => {
    'id': _install,
    'platform': _platform,
    'build': build,
    'language': language.name,
  };

  // ---------- Xatoliklar ----------

  /// Bir xil xatolik bir marta yuboriladi: u har kadrda takrorlanishi mumkin.
  Future<void> addCrash(Object error, StackTrace? stack) async {
    if (!isAllowed) return;
    final trace = _cut('${stack ?? ''}', 6000);
    final kind = _cut('${error.runtimeType}', 100);
    final isNew = _crashes.add('$kind\n${_cut(trace, 300)}');
    if (!isNew || _crashes.length > _maxCrashes) return;
    try {
      await _api.post('crashes', {
        'install': _installJson(),
        'os': system,
        'kind': kind,
        'message': _cut(_clean(_describe(error)), 1000),
        'stack': _cut(_clean(trace), 6000),
      });
    } on Exception catch (e) {
      debugPrint('Xatolik yuborilmadi: $e');
    }
  }

  static String _cut(String text, int length) =>
      text.length > length ? text.substring(0, length) : text;

  /// Bu xatolar matniga o'yinning bir qismi yoki fayl manzili tushadi.
  static String _describe(Object error) => switch (error) {
    FormatException(:final message) => message,
    FileSystemException(:final message, :final osError) =>
      '$message ${osError ?? ''}',
    _ => '$error',
  };

  static final _link = RegExp(r'(https?://[^/\s]+)/\S*');
  static final _home = RegExp(r'([\\/](?:Users|home)[\\/])[^\\/\s]+');

  /// Havolalarda va papka nomlarida username bo'lishi mumkin.
  String _clean(String text) {
    var result = text
        .replaceAllMapped(_link, (match) => '${match[1]}/…')
        .replaceAllMapped(_home, (match) => '${match[1]}…');
    for (final name in _usernames()) {
      result = result.replaceAll(
        RegExp(RegExp.escape(name), caseSensitive: false),
        '…',
      );
    }
    return result;
  }

  // ---------- Fikrlar ----------

  /// Foydalanuvchi o'zi yuboradi, shuning uchun statistikaga rozilik kerak
  /// emas va uning belgisi ham qo'shilmaydi.
  Future<void> sendFeedback({
    required FeedbackKind kind,
    required String text,
    required String contact,
  }) => _api.post('feedback', {
    'kind': kind.name,
    'text': text,
    'contact': contact,
    'platform': _platform,
    'build': build,
    'language': language.name,
    'os': system,
  });

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle?.dispose();
    super.dispose();
  }
}

/// Bitta darsga kirish: tugatildimi yoki qaysi qadamda chiqib ketildi.
class LessonVisit {
  LessonVisit(this._telemetry, this._lesson) {
    _telemetry.add(TelemetryEvent.lessonStarted, detail: _lesson);
  }

  final Telemetry _telemetry;
  final String _lesson;
  bool _finished = false;

  void finish() {
    if (_finished) return;
    _finished = true;
    _telemetry.add(TelemetryEvent.lessonFinished, detail: _lesson);
  }

  void leave({required int step}) {
    if (_finished) return;
    _telemetry.add(TelemetryEvent.lessonLeft, detail: _lesson, value: step);
  }
}
