// Kichkina shaxmat dvijoki: boshqotirmadan chetga chiqqan odamga javob yuradi.
// Ikki yurish oldinni va undan keyingi olishlarni ko'radi. Kuchli emas, lekin
// bepul qo'yilgan donani oladi.
//
// Tezlik uchun chess.js ning ichki (_ bilan boshlangan) usullari ishlatiladi.
// lib/chess.js yangilansa, shu fayl ham tekshirilsin.

const VALUE = { p: 100, n: 320, b: 330, r: 500, q: 900, k: 0 };
const MATE = 100000;

/** Yurayotgan tomon foydasiga ball: donalar va ularning markazga yaqinligi. */
function evaluate(chess) {
  let score = 0;
  for (let i = 0; i < 128; i++) {
    if (i & 0x88) { i += 7; continue; }
    const piece = chess._board[i];
    if (!piece) continue;
    const center = 7 - Math.abs((i & 15) - 3.5) - Math.abs((i >> 4) - 3.5);
    const value = VALUE[piece.type] + (piece.type === "k" ? -center : center) * 3;
    score += piece.color === chess._turn ? value : -value;
  }
  return score;
}

const gain = (move) => (move.captured ? VALUE[move.captured] * 10 - VALUE[move.piece] : 0) + (move.promotion ? VALUE[move.promotion] : 0);

function search(chess, depth, alpha, beta) {
  if (depth <= 0) {
    const quiet = evaluate(chess);
    // Olishlar zanjiri cheklangan: telefonda ham javob darrov kelsin.
    if (quiet >= beta || depth < -3) return quiet;
    alpha = Math.max(alpha, quiet);
  }
  const all = chess._moves({ legal: true });
  if (!all.length) return chess.isCheck() ? -MATE - depth : 0;
  const moves = depth > 0 ? all : all.filter((move) => move.captured);
  moves.sort((a, b) => gain(b) - gain(a));
  for (const move of moves) {
    chess._makeMove(move);
    const score = -search(chess, depth - 1, -beta, -alpha);
    chess._undoMove();
    if (score >= beta) return score;
    alpha = Math.max(alpha, score);
  }
  return alpha;
}

/** Eng yaxshi javob: { from, to }. Yurish qolmagan bo'lsa, null. */
export function reply(chess) {
  let best = null;
  let alpha = -Infinity;
  const moves = chess._moves({ legal: true }).sort((a, b) => gain(b) - gain(a));
  for (const move of moves) {
    chess._makeMove(move);
    const score = -search(chess, 1, -Infinity, -alpha);
    chess._undoMove();
    if (score > alpha) [alpha, best] = [score, move];
  }
  const name = (i) => "abcdefgh"[i & 15] + (8 - (i >> 4));
  return best && { from: name(best.from), to: name(best.to) };
}
