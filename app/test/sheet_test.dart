import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/widgets/batch_sheet.dart';
import 'package:patzer2gm/widgets/factor_panel.dart';
import 'package:patzer2gm/widgets/legend_sheet.dart';

void main() {
  final sheets = <String, void Function(BuildContext)>{
    'belgilar': showLegend,
    'ustunlik': showAboutAdvantage,
    "o'yin tanlash": (c) => showBatchSheet(c, continuesInBackground: true),
  };
  for (final size in const [Size(320, 568), Size(393, 852), Size(1280, 720)]) {
    for (final MapEntry(key: name, value: show) in sheets.entries) {
      testWidgets('$name: ✕ va tepadan yopiladi, $size', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        // iPhone'dagi kamera o'rni.
        tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => show(context),
                child: const Text('och'),
              ),
            ),
          ),
        );
        for (final close in [
          () => tester.tap(find.widgetWithIcon(IconButton, Icons.close)),
          () => tester.tapAt(Offset(size.width / 2, 64)),
        ]) {
          await tester.tap(find.text('och'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final sheet = tester.getRect(find.byType(BottomSheet));
          expect(sheet.top, greaterThan(70));
          expect(
            tester.getRect(find.widgetWithIcon(IconButton, Icons.close)).bottom,
            lessThan(size.height),
          );
          await close();
          await tester.pumpAndSettle();
          expect(find.byType(BottomSheet), findsNothing);
        }
      });
    }
  }
}
