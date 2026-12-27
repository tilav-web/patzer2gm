import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patzer2gm/background_work.dart';
import 'package:patzer2gm/l10n/strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('patzer2gm/background');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  const minute = Duration(minutes: 1);

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'load' ? true : null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<void> pressStop() => messenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(const MethodCall('stop')),
    (_) {},
  );

  test("oxirgi ish ko'rsatiladi, tugagach oldingisi qaytadi", () async {
    final work = BackgroundWork(() => const Strings());
    await work.load();
    expect(work.continues, isTrue);
    calls.clear();

    final stopped = <String>[];
    final batch = work.begin(
      title: 'batch',
      time: minute,
      onStop: () => stopped.add('batch'),
      asks: true,
    );
    expect(calls.map((c) => c.method), ['ask', 'show']);
    final game = work.begin(
      title: 'game',
      time: minute,
      onStop: () => stopped.add('game'),
    );
    await pressStop();
    game.end((title: 'tayyor', text: '', done: true));
    expect(calls.last.method, 'show');
    expect((calls.last.arguments as Map)['title'], 'batch');
    await pressStop();
    expect(stopped, ['game', 'batch']);

    batch.end((title: 'tayyor', text: 'matn', done: true));
    expect(calls.last.method, 'end');
    expect(calls.last.arguments, {
      'title': 'tayyor',
      'text': 'matn',
      'done': true,
    });
    final count = calls.length;
    batch.end();
    await pressStop();
    expect(calls, hasLength(count));
    expect(stopped, hasLength(2));
  });

  test('tez-tez yangilanish yuborilmaydi', () async {
    final work = BackgroundWork(() => const Strings());
    await work.load();
    final job = work.begin(title: 'a', time: minute, onStop: () {});
    final count = calls.length;
    for (var i = 0; i < 50; i++) {
      job.update(time: minute, progress: i / 50);
    }
    expect(calls, hasLength(count));
  });

  test("qurilmada bu imkoniyat bo'lmasa, chaqiruv yuborilmaydi", () async {
    messenger.setMockMethodCallHandler(channel, null);
    final work = BackgroundWork(() => const Strings());
    await work.load();
    expect(work.continues, isFalse);
    work.begin(title: 'a', time: minute, onStop: () {}, asks: true).end();
  });
}
