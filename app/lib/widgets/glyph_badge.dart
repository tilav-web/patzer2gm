import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

Color glyphColor(MoveGlyph glyph) => switch (glyph) {
  MoveGlyph.brilliant => const Color(0xFF00796B),
  MoveGlyph.great => const Color(0xFF1565C0),
  MoveGlyph.best => const Color(0xFF2E7D32),
  MoveGlyph.excellent => const Color(0xFF4B7A29),
  MoveGlyph.good => const Color(0xFF546E7A),
  MoveGlyph.book => const Color(0xFF795548),
  MoveGlyph.miss => const Color(0xFFAD1457),
  MoveGlyph.interesting => const Color(0xFF7B1FA2),
  MoveGlyph.inaccuracy => const Color(0xFF8A6100),
  MoveGlyph.mistake => const Color(0xFFBF4A00),
  MoveGlyph.blunder => const Color(0xFFB71C1C),
};

/// Doskadagi chiziqlar va izohdagi ularning kaliti bir xil rangda.
const betterMoveColor = Color(0xFF2E7D32);
const replyMoveColor = Color(0xFF1565C0);
const playedMoveColor = Color(0xFFE65100);

/// Xatoning sababi: raqib nimaga hujum qilgani.
const dangerColor = Color(0xFFD32F2F);

/// Yurish g'oyasi: hujum, himoya yoki tahdid.
const ideaColor = Color(0xFFF0A000);

/// Shaxmat yozuvida belgisi yo'q baholar uchun. Chess.com nishonlariga
/// (yulduz, bosh barmoq, belgi, kitob, X) ataylab o'xshatilmagan: uning API
/// shartlari dizaynini ko'chirishni taqiqlaydi.
IconData? glyphIcon(MoveGlyph glyph) => switch (glyph) {
  MoveGlyph.best => Icons.emoji_events,
  MoveGlyph.excellent => Icons.keyboard_double_arrow_up,
  MoveGlyph.good => Icons.keyboard_arrow_up,
  MoveGlyph.book => Icons.school,
  MoveGlyph.miss => Icons.search_off,
  _ => null,
};

/// `??`, `!` kabi yurish belgisi. Ma'no rangdan tashqari belgining o'zida ham.
class GlyphBadge extends StatelessWidget {
  const GlyphBadge(this.glyph, {super.key, this.size = 22});

  final MoveGlyph glyph;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = glyphIcon(glyph);
    return Tooltip(
      message: context.strings.coach.glyphTitle(glyph),
      // Ro'yxat ustidan o'tayotganda qatorlarni to'sib turmasin.
      waitDuration: const Duration(milliseconds: 600),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: glyphColor(glyph),
          shape: BoxShape.circle,
        ),
        child: icon != null
            ? Icon(icon, size: size * 0.65, color: Colors.white)
            : Text(
                glyph.symbol,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.55,
                  height: 1,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }
}
