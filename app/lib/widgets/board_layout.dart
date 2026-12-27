import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Doska va uning izohi: keng oynada yonma-yon, telefonda ustma-ust.
class BoardLayout extends StatelessWidget {
  const BoardLayout({
    super.key,
    required this.top,
    required this.board,
    required this.info,
    required this.actions,
  });

  /// Nechtadan nechtasi qilingani.
  final Widget top;
  final Widget Function(double size) board;

  /// Sig'masa, o'zi suriladi.
  final Widget info;
  final Widget actions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const padding = 12.0;
      final wide =
          box.maxWidth >= wideBreakpoint || box.maxWidth > box.maxHeight * 1.2;
      final panelWidth = (box.maxWidth * 0.38).clamp(280.0, 460.0);
      final size = wide
          ? math.min(
              box.maxWidth - panelWidth - 4 * padding,
              box.maxHeight - 2 * padding,
            )
          : math.min(box.maxWidth - 2 * padding, box.maxHeight * 0.58);
      final text = SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: SizedBox(width: double.infinity, child: info),
      );
      if (wide) {
        return Padding(
          padding: const EdgeInsets.all(padding),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              board(size),
              const SizedBox(width: 2 * padding),
              SizedBox(
                width: panelWidth,
                child: Column(
                  children: [
                    top,
                    Expanded(child: text),
                    actions,
                  ],
                ),
              ),
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(padding, padding, padding, 8),
        child: Column(
          children: [
            top,
            const SizedBox(height: 10),
            board(size),
            Expanded(child: text),
            actions,
          ],
        ),
      );
    },
  );
}
