import 'package:dartchess/dartchess.dart';
import 'package:chessground/chessground.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/l10n/language.dart';
import 'package:patzer2gm/l10n/strings.dart';
import 'package:patzer2gm/openings/lesson_controller.dart';
import 'package:patzer2gm/screens/opening_lesson_screen.dart';
import 'package:patzer2gm/screens/openings_screen.dart';
import 'package:patzer2gm/strong_net.dart';
import 'package:patzer2gm/theme.dart';

import 'bundled_lessons.dart';

void main() {
  test('har debyutning yurishlari qoidali, chiziqlari haqiqiy', () {
    for (final lesson in bundled.openings) {
      final steps = lesson.steps;
      expect(steps.length, inInclusiveRange(10, 18), reason: lesson.id);
      for (final step in steps) {
        for (final (from, to) in step.arrows) {
          final piece = step.after.board.pieceAt(from);
          expect(piece, isNotNull, reason: '${lesson.id} ${step.title}');
          final reached = attacks(
            piece!,
            from,
            step.after.board.occupied,
          ).has(to);
          final moves = piece.role == Role.pawn && from.file == to.file;
          final next = step.after.copyWith(turn: piece.color, epSquare: null);
          expect(
            reached || moves || next.isLegal(NormalMove(from: from, to: to)),
            isTrue,
            reason: '${lesson.id} ${step.title} ${from.name}${to.name}',
          );
        }
      }
    }
    for (final rule in bundled.rules) {
      expect(() => Chess.fromSetup(Setup.parseFen(rule.fen)), returnsNormally);
      expect(rule.arrows, isNotEmpty);
    }
  });

  test('har tilda hamma darsning har yurishi izohlangan', () {
    for (final language in AppLanguage.values) {
      final strings = language.strings;
      for (final rule in bundled.rules) {
        expect(rule.name.of(strings).trim(), isNotEmpty);
        expect(rule.text.of(strings).trim(), isNotEmpty);
      }
      for (final lesson in bundled.openings) {
        for (final part in [
          lesson.name,
          lesson.why,
          lesson.plan,
          lesson.careful,
          for (final step in lesson.steps) step.text!,
        ]) {
          expect(part.of(strings).trim(), isNotEmpty, reason: lesson.id);
        }
      }
    }
  });

  test("dars: noto'g'ri yurish qabul qilinmaydi, raqib o'zi yuradi", () async {
    final c = LessonController(opening('caroKann'))..startPractice();
    addTearDown(c.dispose);
    // Oqlar birinchi yuradi, foydalanuvchi qoralarda.
    expect(c.isMyTurn, isFalse);
    await Future<void>.delayed(LessonController.replyDelay * 1.2);
    expect(c.isMyTurn, isTrue);
    c.play(Move.parse('e7e5')!);
    expect(c.isWrong, isTrue);
    expect(c.index, 1);
    c.showHint();
    expect(c.isWrong, isFalse);
    c.play(c.step.move);
    expect(c.index, 2);
    expect(c.isMyTurn, isFalse);
  });

  test("o'rganilgan debyutlar saqlanadi", () async {
    final storage = MemoryStorage();
    AppSettings(storage).addLearnedOpening('london');
    await Future<void>.delayed(Duration.zero);
    final again = AppSettings(storage);
    await again.load();
    expect(again.learnedOpenings, {'london'});
  });

  Future<AppSettings> open(
    WidgetTester tester,
    Widget Function(AppServices) of,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = AppSettings(MemoryStorage());
    final services = AppServices(
      clients: const [],
      engineFactory: ({netPath, gentle = false}) async => null,
      store: AppStore(MemoryStorage()),
      strongNet: StrongNet(
        directory: null,
        sources: const [],
        size: 1,
        sha256Hex: '',
      ),
      readDevice: () async => const DeviceStatus(),
      settings: settings,
      lessons: bundledStore(),
    );
    await tester.pumpWidget(
      MaterialApp(theme: buildTheme(Brightness.light), home: of(services)),
    );
    return settings;
  }

  testWidgets("darsni o'qib, o'zi o'ynab, o'rganildi belgisini oladi", (
    tester,
  ) async {
    final settings = await open(tester, (s) => OpeningsScreen(services: s));
    const strings = Strings();
    final lesson = opening('italian');
    final name = lesson.name.of(strings);
    await tester.ensureVisible(find.text(name));
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
    expect(find.text(lesson.why.of(strings)), findsOneWidget);
    await tester.tap(find.text(strings.startLesson));
    await tester.pumpAndSettle();
    for (final step in lesson.steps) {
      expect(find.text(step.text!.of(strings)), findsOneWidget);
      await tester.tap(find.text(strings.next));
      await tester.pumpAndSettle();
    }
    expect(find.text(lesson.careful.of(strings)), findsOneWidget);
    await tester.tap(find.text(strings.tryYourself));
    await tester.pumpAndSettle();
    for (final (i, step) in lesson.steps.indexed) {
      if (i.isOdd) continue;
      tester.widget<Chessboard>(find.byType(Chessboard)).onMove!(step.move);
      await tester.pump(LessonController.replyDelay * 1.1);
      await tester.pumpAndSettle();
    }
    expect(find.text(strings.openingDone), findsOneWidget);
    expect(settings.learnedOpenings, {lesson.id});
    await tester.tap(find.text(strings.finish));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('qoidalar bittalab ochiladi', (tester) async {
    await open(tester, (s) => OpeningsScreen(services: s));
    const strings = Strings();
    await tester.tap(find.text(strings.openingRulesOpen));
    await tester.pumpAndSettle();
    for (final rule in bundled.rules) {
      expect(find.text(rule.text.of(strings)), findsOneWidget);
      await tester.tap(
        find.text(rule == bundled.rules.last ? strings.finish : strings.next),
      );
      await tester.pumpAndSettle();
    }
    expect(find.text(strings.withWhite), findsOneWidget);
  });

  testWidgets('dars ekrani keng oynada ham sig\'adi', (tester) async {
    await open(
      tester,
      (s) => OpeningLessonScreen(lesson: opening('sicilian'), services: s),
    );
    for (final size in const [Size(320, 568), Size(1280, 800)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
