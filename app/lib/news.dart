import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'app_settings.dart';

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
  News(this._settings, {this.server = _server, http.Client? client})
    : _http = client ?? http.Client();

  /// Yig'ishda `--dart-define=SERVER_URL=https://...` bilan beriladi. Usiz
  /// yangiliklar butunlay o'chiq: hech narsa so'ralmaydi va yuborilmaydi.
  static const _server = String.fromEnvironment('SERVER_URL');

  static const _channel = MethodChannel('patzer2gm/news');
  static const _timeout = Duration(seconds: 20);
  static const _checkEvery = Duration(minutes: 30);

  final AppSettings _settings;
  final String server;
  final http.Client _http;
  Timer? _timer;
  String? _token;
  String? _language;

  bool get isEnabled => server.isNotEmpty;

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
      await _http
          .put(
            Uri.parse('$server/api/devices'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'token': token,
              'platform': Platform.operatingSystem,
              'language': language,
            }),
          )
          .timeout(_timeout);
    } on Exception catch (e) {
      debugPrint("Serverga yozib bo'lmadi: $e");
    }
  }

  /// Yangilari birinchi. [after] berilsa, faqat undan keyingilari.
  Future<List<NewsPost>> load({int after = 0}) async {
    final response = await _http
        .get(
          Uri.parse('$server/api/posts').replace(
            queryParameters: {
              'language': _settings.language.name,
              'after': '$after',
            },
          ),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw HttpException('Yangiliklar: ${response.statusCode}');
    }
    final json = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    return [
      for (final post in json) NewsPost.fromJson(post as Map<String, dynamic>),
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
