import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import 'glyph_badge.dart';

/// Belgilar va chiziqlar nimani bildirishini tushuntiradi.
Future<void> showLegend(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (context) => const _Legend(),
);

String _meaning(MoveGlyph glyph) => switch (glyph) {
  MoveGlyph.brilliant => 'Dona qurbon qilib topilgan eng kuchli yurish',
  MoveGlyph.great => 'Pozitsiyadagi yagona yaxshi yurish',
  MoveGlyph.best => 'Kompyuter ham shunday yurardi',
  MoveGlyph.excellent => 'Eng yaxshisidan deyarli qolishmaydi',
  MoveGlyph.good => 'Yaxshi, lekin kuchliroq yurish bor edi',
  MoveGlyph.interesting => 'Dona evaziga tavakkal, lekin xato emas',
  MoveGlyph.book => "Ko'pchilik biladigan debyut yurishi",
  MoveGlyph.inaccuracy => 'Kichik xato, ahvol biroz yomonlashdi',
  MoveGlyph.miss => 'Raqib xatosidan yoki matdan foydalanilmadi',
  MoveGlyph.mistake => 'Ahvolni sezilarli yomonlashtirgan yurish',
  MoveGlyph.blunder => "O'yin natijasini o'zgartirishi mumkin bo'lgan xato",
};

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget row(Widget leading, String title, String meaning) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 40, child: Center(child: leading)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall),
                Text(meaning, style: text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bu nimani bildiradi?', style: text.titleLarge),
            const SizedBox(height: 8),
            row(
              const Icon(Icons.arrow_forward, color: ideaColor, size: 30),
              'Oltin chiziq',
              "Yurish g'oyasi: nimaga hujum qiladi yoki nimani himoya qiladi",
            ),
            row(
              const Icon(Icons.arrow_forward, color: betterMoveColor, size: 30),
              'Yashil chiziq',
              "Shu yurish o'rniga yaxshiroq bo'lgan yurish",
            ),
            row(
              const Icon(Icons.arrow_forward, color: replyMoveColor, size: 30),
              "Ko'k chiziq",
              'Bu yurishga eng yaxshi javob',
            ),
            row(
              const Icon(Icons.arrow_forward, color: playedMoveColor, size: 30),
              "To'q sariq chiziq",
              "O'yinda siz aslida qilgan yurish",
            ),
            const Divider(),
            for (final glyph in MoveGlyph.values)
              row(GlyphBadge(glyph, size: 28), glyph.title, _meaning(glyph)),
          ],
        ),
      ),
    );
  }
}
