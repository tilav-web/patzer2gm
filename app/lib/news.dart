import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_settings.dart';
import 'remote/server_api.dart';

/// Admin yozgan post, foydalanuvchi tilida.
class NewsPost {
  const NewsPost({
    required this.id,
    required this.date,
    required this.title,
    required this.text,
    this.image,
  });

  factory NewsPost.fromJson(Map<String, dynamic> json) => NewsPost(
    id: json['id'] as int,
    date: DateTime.fromMillisecondsSinceEpoch(
      (json['created_at'] as int) * 1000,
    ),
    title: json['title'] as String,
    text: json['text'] as String,
    image: json['image'] as String?,
  );

  final int id;
  final DateTime date;
  final String title;
  final String text;
  final String? image;
}

/// Yangiliklar va ular haqidagi bildirishnomalar.
///
/// Telefonda tizim bergan token serverga yuboriladi, bildirishnomani Google va
/// Apple yetkazadi, ilova yopiq bo'lsa ham. Windows'da bunday xizmat faqat
/// Microsoft Store ilovalariga bor, shuning uchun ilova ochiqligida o'zi
/// so'rab turadi.
class News {
  News(this._settings, this._api);

  static const _channel = MethodChannel('patzer2gm/news');
  static const _checkEvery = Duration(minutes: 30);

  final AppSettings _settings;
  final ServerApi _api;
  Timer? _timer;
  String? _token;
  String? _language;

  bool get isEnabled => _api.isEnabled;

  /// [onOpen]: foydalanuvchi bildirishnomani bosdi.
  Future<void> start({required VoidCallback onOpen}) async {
    if (!isEnabled) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open') onOpen();
    });
    _settings.addListener(_onSettings);
    if (Platform.isWindows) {
      _token = _settings.newsDevice ??= _randomToken();
      _timer = Timer.periodic(_checkEvery, (_) => checkNew());
      await Future.wait([_register(), checkNew()]);
      return;
    }
    try {
      // Ilovani bildirishnomaning o'zi ochgan bo'lishi mumkin.
      if (await _channel.invokeMethod<bool>('launch') ?? false) onOpen();
      // Birinchi marta tizim ruxsat so'raydi.
      _token = await _channel.invokeMethod<String>('register', {
        'channel': _settings.language.strings.news,
      });
    } on PlatformException catch (e) {
      debugPrint('Token olinmadi: $e');
    } on MissingPluginException {
      return;
    }
    await _register();
  }

  void dispose() {
    _timer?.cancel();
    _settings.removeListener(_onSettings);
  }

  /// Til almashsa, bildirishnomalar ham o'sha tilda kelsin.
  void _onSettings() {
    if (_settings.language.name != _language) unawaited(_register());
  }

  /// Bo'lmasa, ilova keyingi ochilganda yana urinadi.
  Future<void> _register() async {
    final token = _token;
    if (token == null) return;
    final language = _language = _settings.language.name;
    try {
      await _api.put('devices', {
        'token': token,
        'platform': Platform.operatingSystem,
        'language': language,
      });
    } on Exception catch (e) {
      debugPrint("Serverga yozib bo'lmadi: $e");
    }
  }

  /// Yangilari birinchi. [after] berilsa, faqat undan keyingilari.
  Future<List<NewsPost>> load({int after = 0}) async {
    final json = await _api.get('posts', {
      'language': _settings.language.name,
      'after': '$after',
    });
    return [
      for (final post in json! as List<dynamic>)
        NewsPost.fromJson(post as Map<String, dynamic>),
    ];
  }

  /// Windows'da yangi post chiqqan bo'lsa, bildirishnoma ko'rsatadi.
  @visibleForTesting
  Future<void> checkNew() async {
    try {
      final seen = _settings.newsSeen;
      final posts = await load(after: seen ?? 0);
      // Ilova endi o'rnatilgan: eski postlar yangilik emas.
      if (posts.isEmpty) {
        _settings.newsSeen ??= 0;
        return;
      }
      _settings.newsSeen = posts.first.id;
      if (seen == null) return;
      // Bir nechta bo'lsa ham faqat oxirgisi, qolgani sahifada.
      await _channel.invokeMethod<void>('show', {
        'title': posts.first.title,
        'text': posts.first.text,
      });
    } on Exception catch (e) {
      debugPrint("Yangilik tekshirilmadi: $e");
    }
  }

  static String _randomToken() {
    final random = Random.secure();
    return [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }
}
