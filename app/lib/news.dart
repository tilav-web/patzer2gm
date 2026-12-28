import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app_settings.dart';
import 'remote/server_api.dart';
import 'remote/telemetry.dart';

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
class News extends ChangeNotifier {
  News(this._settings, this._api, this._telemetry);

  static const _channel = MethodChannel('patzer2gm/news');
  static const _checkEvery = Duration(minutes: 30);

  final AppSettings _settings;
  final ServerApi _api;
  final Telemetry _telemetry;
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  String? _token;
  String? _language;

  /// Windows'da oxirgi ko'rsatilgan bildirishnomaning posti.
  int? _shown;

  /// Shu safar ko'rilgani yozilgan postlar.
  final _seen = <int>{};

  int _unread = 0;

  /// O'qilmagan yangiliklar soni.
  int get unread => _unread;

  bool get isEnabled => _api.isEnabled;

  /// [onOpen]: foydalanuvchi bildirishnomani bosdi.
  Future<void> start({required VoidCallback onOpen}) async {
    if (!isEnabled) return;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'open':
          _opened(call.arguments as String? ?? _shown?.toString());
          onOpen();
        // Ilova ochiq turganda bildirishnoma keldi.
        case 'arrived':
          await refreshUnread();
      }
    });
    _settings.addListener(_onSettings);
    _lifecycle = AppLifecycleListener(onShow: refreshUnread);
    unawaited(refreshUnread());
    if (Platform.isWindows) {
      _token = _settings.newsDevice ??= _randomToken();
      _timer = Timer.periodic(_checkEvery, (_) {
        checkNew();
        refreshUnread();
      });
      await Future.wait([_register(), checkNew()]);
      return;
    }
    try {
      // Ilovani bildirishnomaning o'zi ochgan bo'lishi mumkin.
      if (await _channel.invokeMethod<String>('launch') case final post?) {
        _opened(post);
        onOpen();
      }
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

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle?.dispose();
    _settings.removeListener(_onSettings);
    super.dispose();
  }

  // ---------- Kim ko'rgani ----------

  void _opened(String? post) {
    if (post != null) _telemetry.add(TelemetryEvent.newsOpened, detail: post);
  }

  /// Post ekranda ko'rindi. Server har odamni bir marta sanaydi.
  void seen(NewsPost post) {
    if (_seen.add(post.id)) {
      _telemetry.add(TelemetryEvent.newsSeen, detail: '${post.id}');
    }
  }

  // ---------- O'qilmaganlar ----------

  /// Internet bo'lmasa, eski son qoladi.
  Future<void> refreshUnread() async {
    try {
      final posts = await load(after: _settings.newsRead ?? 0);
      // Ilova endi o'rnatilgan: eski postlar yangilik emas. Javob kelguncha
      // sahifa ochilib, hammasi o'qilgan bo'lishi ham mumkin.
      final read = _settings.newsRead ??= posts.firstOrNull?.id ?? 0;
      _setUnread(posts.where((post) => post.id > read).length);
    } on Exception catch (e) {
      debugPrint("O'qilmaganlar sanalmadi: $e");
    }
  }

  /// Yangiliklar sahifasi ochildi. [posts]: yangisi birinchi.
  void markRead(List<NewsPost> posts) {
    _settings.newsRead = max(
      _settings.newsRead ?? 0,
      posts.firstOrNull?.id ?? 0,
    );
    _setUnread(0);
  }

  void _setUnread(int value) {
    if (_unread == value) return;
    _unread = value;
    notifyListeners();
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
      _shown = posts.first.id;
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
