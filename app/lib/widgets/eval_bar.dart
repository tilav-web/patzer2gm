import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

/// Doska yonidagi ustun: oq qismi oqlarning yutish ehtimoli.
class EvalBar extends StatelessWidget {
  const EvalBar({
    super.key,
    required this.score,
    required this.orientation,
    required this.height,
    required this.width,
  });

  final Score? score;
  final Side orientation;
  final double height;
  final double width;

  @override
  Widget build(BuildContext context) {
    final white = score == null ? 50.0 : winPercent(score!, Side.white);
    return Tooltip(
      message: score == null
          ? context.strings.calculating
          : context.strings.whiteWinChance(white.round()),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(width / 2),
        child: Container(
          width: width,
          height: height,
          color: const Color(0xFF3A3A3A),
          alignment: orientation == Side.white
              ? Alignment.bottomCenter
              : Alignment.topCenter,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: height * white / 100,
            color: const Color(0xFFF2F2F2),
          ),
        ),
      ),
    );
  }
}
