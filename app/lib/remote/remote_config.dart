import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import '../app_store.dart';
import '../l10n/language.dart';
import 'server_api.dart';

/// Serverdan o'chirib qo'yish mumkin bo'lgan funksiyalar. Nomlari serverdagi
/// `features` jadvalidagi kalitlar bilan bir xil.
enum Feature {
  coach,
  friends,
  video,
  endgames,
  strongEngine,
  pgnImport,
  puzzles,
}

/// Do'kondagi yangi versiya.
class AppUpdate {
  const AppUpdate({
    required this.build,
    required this.isRequired,
    required this.url,
    required this.messages,
  });

  final int build;

  /// Hozirgi versiya endi ishlatilmaydi.
  final bool isRequired;
  final Uri url;

  /// Admin yozgan matn, hamma tilda bo'lmasligi mumkin.
  final Map<AppLanguage, String> messages;
}

/// Serverda chop etilgan oxirgi nusxa.
typedef ContentRelease = ({int version, int format, String sha256});

/// Masofaviy sozlamalar: funksiyalar va versiya.
///
/// Oxirgi olingan nusxa saqlanadi va ishga tushganda darhol ishlaydi, yangisi
/// fonda so'raladi. Server jim bo'lsa yoki tushunarsiz javob bersa, ilova
/// bundan bexabar ishlayveradi: hech narsa olinmaguncha hammasi yoqiq.
class RemoteConfig extends ChangeNotifier {
  RemoteConfig(
    this._storage,
    this._api, {
    String? platform,
    int build = appBuild,
    this._fromStore = isStoreBuild,
  }) : _platform = platform ?? Platform.operatingSystem,
       _current = build;

  static const _name = 'remote_config';

  static const _checkEvery = Duration(hours: 6);

  final TextStorage _storage;
  final ServerApi _api;
  final String _platform;
  final int _current;

  /// Serverdagi Windows havolasi saytdagi o'rnatuvchiga olib boradi: do'kondan
  /// o'rnatgan odamda ilova ikkita bo'lib qolardi.
  final bool _fromStore;

  Map<Feature, _Rule> _rules = const {};
  AppUpdate? _update;
  Map<String, ContentRelease> _releases = const {};

  /// Shu qurilmaning tasodifiy raqami, hech qayerga yuborilmaydi. Foiz bo'yicha
  /// yoqilgan funksiya har ochilganda goh chiqib, goh yo'qolmasin.
  int _seed = Random().nextInt(1 << 32);
  DateTime? _checked;
  AppLifecycleListener? _lifecycle;

  /// Yangi versiya chiqqan bo'lsa.
  AppUpdate? get update => _update;

  /// Kontentning oxirgi nashri. [name]: "lessons" yoki "puzzles".
  ContentRelease? release(String name) => _releases[name];

  bool isOn(Feature feature) {
    final rule = _rules[feature];
    if (rule == null) return true;
    if (!rule.enabled || (_current != 0 && _current < rule.minBuild)) {
      return false;
    }
    // Har funksiyaga boshqa odamlar tushsin.
    final hash = sha256.convert(utf8.encode('$_seed:${feature.name}')).bytes;
    return ((hash[0] << 8) | hash[1]) % 100 < rule.percent;
  }

  /// Saqlangan nusxani o'qiydi.
  Future<void> load() async {
    if (!_api.isEnabled) return;
    try {
      final text = await _storage.read(_name);
      if (text == null) return;
      final json = jsonDecode(text) as Map<String, dynamic>;
      _seed = json['seed'] as int;
      _apply(json['config']);
    } on FileSystemException catch (e) {
      debugPrint("Sozlamalar o'qilmadi: $e");
    } on FormatException catch (e) {
      debugPrint('Sozlamalar buzilgan: $e');
    } on TypeError catch (e) {
      debugPrint('Sozlamalar buzilgan: $e');
    }
  }

  /// Yangisini so'raydi, keyin ilovaga qaytilganda ham: telefonda u kunlab
  /// yopilmasligi mumkin.
  Future<void> start() async {
    if (!_api.isEnabled) return;
    _lifecycle ??= AppLifecycleListener(
      onResume: () {
        final checked = _checked;
        if (checked == null ||
            DateTime.now().difference(checked) > _checkEvery) {
          unawaited(refresh());
        }
      },
    );
    await refresh();
  }

  Future<void> refresh() async {
    try {
      final config = await _api.get('config', {'platform': _platform});
      _apply(config);
      _checked = DateTime.now();
      notifyListeners();
      await _storage.write(
        _name,
        jsonEncode({'seed': _seed, 'config': config}),
      );
    } on Exception catch (e) {
      debugPrint('Sozlamalar yangilanmadi: $e');
    } on TypeError catch (e) {
      debugPrint('Sozlamalar tushunarsiz: $e');
    }
  }

  /// Avval hammasi o'qiladi, keyin birdan almashadi: yarim tushunarli javob
  /// ishlab turganini buzmasin.
  void _apply(Object? config) {
    final json = config as Map<String, dynamic>;
    final features = json['features'] as Map<String, dynamic>;
    final rules = {
      for (final feature in Feature.values)
        if (features[feature.name] case final Map<String, dynamic> rule)
          feature: _Rule.fromJson(rule),
    };
    final update = _readUpdate(json['release'] as Map<String, dynamic>?);
    final releases = _readReleases(json['content'] as Map<String, dynamic>?);
    _rules = rules;
    _update = update;
    _releases = releases;
  }

  static Map<String, ContentRelease> _readReleases(
    Map<String, dynamic>? json,
  ) => {
    for (final MapEntry(:key, :value) in (json ?? const {}).entries)
      key: (
        version: value['version'] as int,
        format: value['format'] as int,
        sha256: value['sha256'] as String,
      ),
  };

  AppUpdate? _readUpdate(Map<String, dynamic>? json) {
    if (json == null || _current == 0 || _fromStore) return null;
    final latest = json['latest'] as int, minimum = json['minimum'] as int;
    if (_current >= latest) return null;
    final messages = json['message'] as Map<String, dynamic>;
    return AppUpdate(
      build: latest,
      isRequired: _current < minimum,
      url: Uri.parse(json['url'] as String),
      messages: {
        for (final language in AppLanguage.values)
          if (messages[language.name] case final String text) language: text,
      },
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }
}

class _Rule {
  const _Rule(this.enabled, this.minBuild, this.percent);

  _Rule.fromJson(Map<String, dynamic> json)
    : this(
        json['enabled'] as bool,
        json['min_build'] as int,
        json['percent'] as int,
      );

  final bool enabled;
  final int minBuild;
  final int percent;
}
