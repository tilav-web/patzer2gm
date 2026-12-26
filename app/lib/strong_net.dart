import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'formatting.dart';

enum StrongNetState {
  /// Bu qurilmaga kerak emas: kompyuterda kuchli dvijok ilova ichida.
  unsupported,
  absent,
  downloading,
  ready,
}

sealed class StrongNetError {
  const StrongNetError();
}

/// Qurilmada joy yetmaydi, baytlarda.
class NoSpaceError extends StrongNetError {
  const NoSpaceError({required this.needed, required this.free});

  final int needed;
  final int free;
}

/// Faylni yozib bo'lmadi.
class NotSavedError extends StrongNetError {
  const NotSavedError();
}

/// Tarmoq uzildi yoki fayl buzilgan.
class DownloadError extends StrongNetError {
  const DownloadError();
}

/// Telefondagi kuchli dvijok uchun Stockfish neyron tarmog'i.
///
/// Uzilgan yuklash qolgan joyidan davom etadi, tayyor fayl esa SHA-256
/// bo'yicha tekshiriladi.
class StrongNet extends ChangeNotifier {
  StrongNet({
    required this.directory,
    required this.sources,
    required this.size,
    required this.sha256Hex,
  });

  /// `multistockfish` paketidagi dvijok aynan shu tarmoqni talab qiladi.
  static const _name = 'nn-1a298aa575a0.nnue';

  static Future<StrongNet> open() async {
    final supported = Platform.isAndroid || Platform.isIOS;
    final net = StrongNet(
      directory: supported
          ? Directory('${(await getApplicationSupportDirectory()).path}/engine')
          : null,
      sources: [
        Uri.parse(
          'https://media.githubusercontent.com/media/'
          'official-stockfish/networks/master/$_name',
        ),
        Uri.parse('https://data.stockfishchess.org/nn/$_name'),
      ],
      size: 98511183,
      sha256Hex:
          '1a298aa575a085434d29027978dc36867fe9c5bcea9376654b7a8eba1e52dfc2',
    );
    await net.refresh();
    return net;
  }

  static const _stallTimeout = Duration(seconds: 30);

  final Directory? directory;
  final List<Uri> sources;
  final int size;
  final String sha256Hex;

  StrongNetState _state = StrongNetState.unsupported;
  int _received = 0;
  StrongNetError? _error;
  bool _cancelled = false;

  StrongNetState get state => _state;
  bool get isReady => _state == StrongNetState.ready;

  /// Yuklangan qism, 0..1. Uzilgan yuklashdan qolgani ham hisobga olinadi.
  double get progress => _received / size;
  StrongNetError? get error => _error;
  String get path => _file.path;

  File get _file => File('${directory!.path}/$_name');
  File get _part => File('${directory!.path}/$_name.part');

  Future<void> refresh() async {
    if (directory == null) return;
    final ready = await _file.exists() && await _file.length() == size;
    _received = ready
        ? size
        : await _part.exists()
        ? await _part.length()
        : 0;
    _state = ready ? StrongNetState.ready : StrongNetState.absent;
    notifyListeners();
  }

  /// Muvaffaqiyatli tugasa `true`. Aks holda sabab [error] da; bekor
  /// qilinganda u ham `null`.
  Future<bool> download({int? freeBytes}) async {
    if (_state != StrongNetState.absent) return isReady;
    // Yuklangandan keyin ham telefonda joy qolsin.
    final needed = size - _received + lowStorageBytes;
    if (freeBytes != null && freeBytes < needed) {
      _error = NoSpaceError(needed: needed, free: freeBytes);
      notifyListeners();
      return false;
    }
    _state = StrongNetState.downloading;
    _error = null;
    _cancelled = false;
    notifyListeners();
    try {
      await directory!.create(recursive: true);
      if (_received != size) await _fetchFromAny();
      if (!_cancelled) await _verify();
    } on FileSystemException {
      _error = const NotSavedError();
    } on Exception {
      _error = const DownloadError();
    }
    await refresh();
    return isReady;
  }

  /// Yuklangan qismi saqlanib qoladi.
  void cancel() => _cancelled = true;

  Future<void> delete() async {
    if (_state == StrongNetState.downloading || directory == null) return;
    for (final file in [_file, _part]) {
      if (await file.exists()) await file.delete();
    }
    _error = null;
    await refresh();
  }

  Future<void> _fetchFromAny() async {
    for (final source in sources) {
      try {
        return await _fetch(source);
      } on FileSystemException {
        rethrow;
      } on Exception {
        if (_cancelled || source == sources.last) rethrow;
      }
    }
  }

  Future<void> _fetch(Uri source) async {
    final client = HttpClient()
      ..connectionTimeout = _stallTimeout
      ..autoUncompress = false;
    IOSink? sink;
    try {
      _received = await _part.exists() ? await _part.length() : 0;
      final request = await client.getUrl(source);
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      if (_received > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$_received-');
      }
      final response = await request.close().timeout(_stallTimeout);
      final resumed = response.statusCode == HttpStatus.partialContent;
      if (!resumed && response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}', uri: source);
      }
      // Server qismini bera olmasa, boshidan yuklanadi.
      if (!resumed) _received = 0;
      sink = _part.openWrite(mode: resumed ? FileMode.append : FileMode.write);
      var shown = -1;
      await for (final chunk in response.timeout(_stallTimeout)) {
        if (_cancelled) return;
        sink.add(chunk);
        _received += chunk.length;
        // Sekin diskda xotira to'lib ketmasin, ekran esa foizda yangilansin.
        final percent = _received * 100 ~/ size;
        if (percent != shown) {
          shown = percent;
          await sink.flush();
          notifyListeners();
        }
      }
    } finally {
      client.close(force: true);
      await sink?.close();
    }
  }

  Future<void> _verify() async {
    final digest = await sha256.bind(_part.openRead()).first;
    if ('$digest' != sha256Hex) {
      await _part.delete();
      throw const FormatException('Fayl buzilgan');
    }
    await _part.rename(_file.path);
  }
}
