import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_store.dart';
import '../lessons.dart';
import 'remote_config.dart';
import 'server_api.dart';

/// Darslar: oxirgi yuklangan nusxa, u bo'lmasa ilova ichidagisi.
///
/// Yangisi butunligicha tekshirilgandan keyin almashadi. Server jim bo'lsa
/// yoki buzuq nusxa kelsa, eskisi qoladi.
class LessonStore extends ChangeNotifier {
  LessonStore(
    this._storage,
    this._api,
    this._config, {
    this._lessons = const Lessons(),
  });

  static const _name = 'lessons';
  static const _asset = 'assets/content/lessons.json';

  /// Shu ilova o'qiy oladigan tuzilish. Serverdagi jufti: src/lessons.rs.
  static const _format = 1;

  final TextStorage _storage;
  final ServerApi _api;
  final RemoteConfig _config;
  Lessons _lessons;
  String? _hash;
  bool _loading = false;

  Lessons get lessons => _lessons;

  Future<void> load() async {
    try {
      final saved = await _storage.read(_name);
      if (saved != null) {
        _use(saved);
        return;
      }
    } on FileSystemException catch (e) {
      debugPrint("Darslar o'qilmadi: $e");
    } on FormatException catch (e) {
      debugPrint('$e');
    }
    _use(await rootBundle.loadString(_asset, cache: false));
  }

  /// Nashr raqami masofaviy sozlamalar bilan keladi.
  void start() {
    _config.addListener(_check);
    _check();
  }

  void _use(String text) {
    _lessons = Lessons.parse(text);
    _hash = _hashOf(text);
    notifyListeners();
  }

  static String _hashOf(String text) => '${sha256.convert(utf8.encode(text))}';

  Future<void> _check() async {
    final latest = _config.lessons;
    if (latest == null || latest.format != _format || latest.sha256 == _hash) {
      return;
    }
    if (_loading) return;
    _loading = true;
    try {
      final text = await _api.getText('content/lessons/${latest.version}');
      if (_hashOf(text) != latest.sha256) {
        throw const FormatException("Darslar to'liq kelmadi");
      }
      _use(text);
      await _storage.write(_name, text);
    } on Exception catch (e) {
      debugPrint('Darslar yangilanmadi: $e');
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _config.removeListener(_check);
    super.dispose();
  }
}
