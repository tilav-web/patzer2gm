import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../screens/game_screen.dart';
import '../theme.dart';

/// O'yinni ochadi: kompyuterda ro'yxat ustidagi ichki oynada, telefonda
/// to'liq ekranda.
Future<void> openGame(
  BuildContext context, {
  required ChessGame game,
  required Side userSide,
  required AppServices services,
}) {
  final navigator = Navigator.of(context);
  Widget screen({VoidCallback? onClose}) => GameScreen(
    game: game,
    userSide: userSide,
    services: services,
    onClose: onClose,
  );
  if (defaultTargetPlatform != TargetPlatform.windows) {
    return navigator.push(MaterialPageRoute<void>(builder: (_) => screen()));
  }
  return showDialog<void>(
    context: context,
    // Tasodifiy bosish ketayotgan video yoki mashqni yopib qo'ymasin.
    barrierDismissible: false,
    builder: (_) => _GameWindow(child: screen(onClose: navigator.pop)),
  );
}

/// Ichki oyna. O'yindan ochilgan mashq va video ham shu oynada qoladi.
class _GameWindow extends StatelessWidget {
  const _GameWindow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Tor oynada har piksel kerak: chetlarida joy qoldirilmaydi.
      final wide = box.maxWidth >= wideBreakpoint;
      return Padding(
        padding: EdgeInsets.all(wide ? 24 : 0),
        child: Material(
          clipBehavior: Clip.antiAlias,
          elevation: 12,
          borderRadius: BorderRadius.circular(wide ? 16 : 0),
          child: ScaffoldMessenger(
            child: Navigator(
              onGenerateRoute: (_) =>
                  MaterialPageRoute<void>(builder: (_) => child),
            ),
          ),
        ),
      );
    },
  );
}
