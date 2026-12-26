import 'dart:io';
import 'dart:typed_data';

import 'package:patzer2gm/strong_net.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final content = Uint8List.fromList(List.generate(300000, (i) => i * 7 % 256));
  late HttpServer server;
  late Directory directory;
  final ranges = <String?>[];
  var cutAt = content.length;

  setUp(() async {
    ranges.clear();
    cutAt = content.length;
    directory = await Directory.systemTemp.createTemp('strong_net');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final range = request.headers.value('range');
      ranges.add(range);
      final start = range == null
          ? 0
          : int.parse(RegExp(r'\d+').firstMatch(range)![0]!);
      final response = request.response
        ..statusCode = range == null ? 200 : 206
        ..contentLength = content.length - start;
      if (cutAt < content.length) {
        // Yuklash o'rtasida aloqa uziladi.
        final socket = await response.detachSocket();
        socket.add(content.sublist(start, cutAt));
        await socket.flush();
        socket.destroy();
      } else {
        response.add(content.sublist(start));
        await response.close();
      }
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await directory.delete(recursive: true);
  });

  StrongNet net({String? hash}) => StrongNet(
    directory: directory,
    sources: [Uri.parse('http://127.0.0.1:${server.port}/net')],
    size: content.length,
    sha256Hex: hash ?? '${sha256.convert(content)}',
  );

  test('uzilgan yuklash qolgan joyidan davom etadi', () async {
    cutAt = 100000;
    final first = net();
    await first.refresh();
    expect(await first.download(), isFalse);
    expect(first.error, isNotNull);
    expect(first.progress, inExclusiveRange(0, 1));

    cutAt = content.length;
    final second = net();
    await second.refresh();
    expect(await second.download(), isTrue);
    expect(ranges.last, startsWith('bytes='));
    expect(await File(second.path).readAsBytes(), content);

    await second.delete();
    expect(second.state, StrongNetState.absent);
    expect(directory.listSync(), isEmpty);
  });

  test("buzilgan fayl ishlatilmaydi, joy yetmasa yuklanmaydi", () async {
    final broken = net(hash: 'boshqa');
    await broken.refresh();
    expect(await broken.download(), isFalse);
    expect(broken.progress, 0);

    ranges.clear();
    final small = net();
    await small.refresh();
    expect(await small.download(freeBytes: 1000), isFalse);
    expect(small.error, contains('Joy yetarli emas'));
    expect(ranges, isEmpty);
  });
}
