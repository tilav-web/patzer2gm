import { Chess } from "chess.js"

import type { Puzzle } from "@/lib/api"
import type { Shown } from "@/lib/lessons"

/** Kalitlari Lichess'niki: server/src/puzzles.rs dagi THEMES. */
export const themeNames: Record<string, string> = {
  mateIn1: "Bir yurishda mat",
  mateIn2: "Ikki yurishda mat",
  mateIn3: "Uch yurishda mat",
  backRankMate: "Oxirgi qatorda mat",
  hangingPiece: "Himoyasiz dona",
  fork: "Vilka",
  pin: "Bog'lash",
  skewer: "Orqadagini olish",
  discoveredAttack: "Ochilgan hujum",
  deflection: "Chalg'itish",
  trappedPiece: "Tuzoqqa tushgan dona",
  promotion: "Piyodani aylantirish",
  sacrifice: "Qurbon",
}

/** Ilovadagi darajalar: PuzzleLevel. */
export const levels: Record<
  string,
  { name: string; min: number; max: number }
> = {
  easy: { name: "Oson", min: 0, max: 1099 },
  medium: { name: "O'rta", min: 1100, max: 1599 },
  hard: { name: "Qiyin", min: 1600, max: 9999 },
}

export const describeThemes = ({ themes }: Puzzle) =>
  themes.map((theme) => themeNames[theme] ?? theme).join(", ")

/** Boshlang'ich holat va har yurishdan keyingisi. */
export function playPuzzle({ fen, moves }: Puzzle): Shown[] {
  let chess = new Chess(fen)
  const line: Shown[] = [{ chess }]
  for (const uci of moves.split(" ")) {
    const number = `${chess.moveNumber()}${chess.turn() === "w" ? "." : "..."}`
    chess = new Chess(chess.fen())
    const move = chess.move({
      from: uci.slice(0, 2),
      to: uci.slice(2, 4),
      promotion: uci[4],
    })
    line.push({ chess, move, title: `${number} ${move.san}` })
  }
  return line
}
