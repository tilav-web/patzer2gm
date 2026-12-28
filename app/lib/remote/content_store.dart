import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_store.dart';
import 'remote_config.dart';
import 'server_api.dart';

/// Panelda chop etiladigan kontent: oxirgi yuklangan nusxa, u bo'lmasa ilova
/// ichidagisi.
///
/// Yangisi butunligicha tekshirilgandan keyin almashadi. Server jim bo'lsa
/// yoki buzuq nusxa kelsa, eskisi qoladi.
abstract class ContentStore<T> extends ChangeNotifier {
  ContentStore(this.storage, this.api, this._config, this._content);

  /// Shu ilova o'qiy oladigan tuzilish. Serverdagi jufti: `FORMAT`.
  static const _format = 1;

  /// Saqlangan fayl, ilova ichidagi fayl va serverdagi nashr nomi.
  @protected
  String get name;

  /// Buzuq matnga [FormatException] beradi.
  @protected
  T parse(String text);

  @protected
  final TextStorage storage;
  @protected
  final ServerApi api;
  final RemoteConfig _config;
  T _content;
  String? _hash;
  bool _loading = false;

  T get content => _content;

  @mustCallSuper
  Future<void> load() async {
    try {
      final saved = await storage.read(name);
      if (saved != null) {
        _use(saved);
        return;
      }
    } on FileSystemException catch (e) {
      debugPrint("Kontent o'qilmadi: $e");
    } on FormatException catch (e) {
      debugPrint('$e');
    }
    final asset = 'assets/content/$name.json';
    _use(await rootBundle.loadString(asset, cache: false));
  }

  /// Nashr raqami masofaviy sozlamalar bilan keladi.
  @mustCallSuper
  void start() {
    _config.addListener(onConfig);
    unawaited(_update());
  }

  /// Sozlamalar serverdan yangilandi.
  @protected
  @mustCallSuper
  void onConfig() => unawaited(_update());

  void _use(String text) {
    _content = parse(text);
    _hash = _hashOf(text);
    notifyListeners();
  }

  static String _hashOf(String text) => '${sha256.convert(utf8.encode(text))}';

  Future<void> _update() async {
    final latest = _config.release(name);
    if (latest == null || latest.format != _format || latest.sha256 == _hash) {
      return;
    }
    if (_loading) return;
    _loading = true;
    try {
      final text = await api.getText('content/$name/${latest.version}');
      if (_hashOf(text) != latest.sha256) {
        throw const FormatException("Kontent to'liq kelmadi");
      }
      _use(text);
      await storage.write(name, text);
    } on Exception catch (e) {
      debugPrint('Kontent yangilanmadi: $e');
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _config.removeListener(onConfig);
    super.dispose();
  }
}
