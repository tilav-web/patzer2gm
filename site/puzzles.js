// Birinchi ekrandagi boshqotirmalar, osonidan boshlab. Ikkinchisidan boshqa
// hammasi Lichess'ning ochiq bazasidan (CC0).
//
// line: siz, raqib, siz... goal: "mate" bir yurishda mat, "win" dona yutish.
export const PUZZLES = [
  {
    fen: "r1b2kn1/pp1p1p1Q/4p1p1/6N1/2n1P3/8/PqP2PPP/5RK1 w - - 0 17",
    line: "h7f7",
    goal: "mate",
    hint: {
      uz: "Ot f7 katagini qo'riqlab turibdi. Farzin u yerga bora oladimi?",
      ru: "Конь защищает поле f7. Может ли ферзь туда попасть?",
      en: "The knight guards the f7 square. Can the queen get there?",
    },
    why: {
      uz: "Farzin shohning yonida turibdi, lekin shoh uni ololmaydi: ot himoya qilyapti.",
      ru: "Ферзь стоит рядом с королём, но взять его нельзя: ферзя защищает конь.",
      en: "The queen stands next to the king, but the king cannot take it: the knight protects it.",
    },
  },
  {
    fen: "r4rk1/pb3pp1/1pqp3p/2p2N2/2P5/5P2/PP2Q1PP/R3R1K1 w - - 0 1",
    line: "f5e7 g8h8 e7c6",
    goal: "win",
    hint: {
      uz: "Ot bitta yurishda shohga ham, farzinga ham hujum qila oladi.",
      ru: "Конь может одним ходом напасть и на короля, и на ферзя.",
      en: "The knight can attack the king and the queen in one move.",
    },
    why: {
      uz: "Bu vilka: ot birdan shohga ham, farzinga ham hujum qildi. Shoh qochdi, siz farzinni oldingiz.",
      ru: "Это вилка: конь напал сразу на короля и ферзя. Король ушёл, и вы забрали ферзя.",
      en: "This is a fork: the knight attacked the king and the queen at once. The king moved away and you took the queen.",
    },
  },
  {
    fen: "2Rn2k1/2r2ppp/6b1/1p6/pP2p3/P7/5P1P/6K1 w - - 0 39",
    line: "c8d8",
    goal: "mate",
    hint: {
      uz: "Qora shohning oldini o'z piyodalari to'sgan. Ruxga qarang.",
      ru: "Чёрного короля заперли собственные пешки. Посмотрите на ладью.",
      en: "The black king is shut in by its own pawns. Look at the rook.",
    },
    why: {
      uz: "Rux oxirgi qatorda shoh berdi. Shoh qocholmaydi: oldida o'zining piyodalari turibdi.",
      ru: "Ладья дала шах по последней горизонтали. Королю некуда уйти: мешают его же пешки.",
      en: "The rook gives check along the last rank. The king cannot escape: its own pawns are in the way.",
    },
  },
  {
    fen: "8/R7/8/p4pkp/P7/3K1P2/6rP/8 w - - 0 43",
    line: "a7g7 g5f4 g7g2",
    goal: "win",
    hint: {
      uz: "Qora shoh va qora rux bitta vertikalda turibdi. Ruxingiz bilan shoh bering.",
      ru: "Чёрные король и ладья стоят на одной вертикали. Дайте шах ладьёй.",
      en: "The black king and rook stand on the same file. Give check with your rook.",
    },
    why: {
      uz: "Shoh chetga chiqishga majbur bo'ldi, uning orqasidagi rux esa himoyasiz qoldi.",
      ru: "Королю пришлось отойти, а ладья за ним осталась без защиты.",
      en: "The king had to step aside, and the rook behind it was left without protection.",
    },
  },
  {
    fen: "6rk/p5pp/7N/q7/2P5/3R3P/n4PP1/6K1 w - - 0 35",
    line: "h6f7",
    goal: "mate",
    hint: {
      uz: "Qora shohning atrofida bo'sh katak yo'q. Ot sakrab shoh bera oladi.",
      ru: "Вокруг чёрного короля нет свободных полей. Конь может прыгнуть и дать шах.",
      en: "The black king has no free squares around it. The knight can jump and give check.",
    },
    why: {
      uz: "Shohni o'zining rux va piyodalari qamab qo'ygan. Otning shohini esa to'sib bo'lmaydi.",
      ru: "Короля заперли его же ладья и пешки, а от шаха конём нельзя закрыться.",
      en: "The king is boxed in by its own rook and pawns, and a knight's check cannot be blocked.",
    },
  },
  {
    fen: "r4rk1/pp2p1bp/3pNnp1/q3n3/4P1P1/2N1BP2/PPPQ4/R3KB1R b KQ - 0 13",
    line: "e5f3 e1d1 f3d2",
    goal: "win",
    hint: {
      uz: "Bu safar siz qoralarsiz. e5 dagi ot bilan oq shoh va farzinga birdan hujum qiling.",
      ru: "Теперь вы играете чёрными. Нападите конём с e5 сразу на белых короля и ферзя.",
      en: "This time you play Black. Use the e5 knight to attack the white king and queen together.",
    },
    why: {
      uz: "Yana vilka: ot piyodani olib, shohga ham, farzinga ham hujum qildi.",
      ru: "Снова вилка: конь взял пешку и напал и на короля, и на ферзя.",
      en: "Another fork: the knight took a pawn and attacked both the king and the queen.",
    },
  },
  {
    fen: "r3r1k1/pp2pp1p/6pB/2pP4/4PR2/1P1q4/6PP/Q5K1 w - - 2 19",
    line: "a1g7",
    goal: "mate",
    hint: {
      uz: "Fil g7 katagini qo'riqlab turibdi. Farzin u yerga uzoqdan ham bora oladi.",
      ru: "Слон защищает поле g7. Ферзь может попасть туда издалека.",
      en: "The bishop guards the g7 square. The queen can reach it from far away.",
    },
    why: {
      uz: "Farzin butun doskani kesib o'tib mat qildi. Shoh uni ololmaydi: fil himoya qilyapti.",
      ru: "Ферзь пересёк всю доску и поставил мат. Взять его нельзя: ферзя защищает слон.",
      en: "The queen crossed the whole board and gave mate. The king cannot take it: the bishop protects it.",
    },
  },
];
