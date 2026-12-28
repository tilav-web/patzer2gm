import { Chess, type Move } from "chess.js"

import {
  type Language,
  type Lesson,
  type LessonStep,
  type LocalText,
} from "@/lib/api"

export const kindNames: Record<Lesson["kind"], string> = {
  opening: "Debyutlar",
  endgame: "Endshpillar",
  rule: "O'yin boshi qoidalari",
}
export const kinds = Object.keys(kindNames) as Lesson["kind"][]

export const goalNames = {
  mate: "Mat qilish",
  win: "Yutish",
  draw: "Durang qilish",
}

/** Yangi endshpil shu holatdan boshlanadi: shohlarning o'zi. */
const bareKings = "4k3/8/8/8/8/8/8/4K3 w - - 0 1"
export const startFen = new Chess().fen()

const blank = (): LocalText => ({ uz: "", ru: "", en: "" })

export function newLesson(kind: Lesson["kind"]): Lesson {
  const common = { id: "", name: blank() }
  switch (kind) {
    case "opening":
      return {
        ...common,
        kind,
        side: "white",
        why: blank(),
        plan: blank(),
        careful: blank(),
        moves: [],
      }
    case "endgame":
      return {
        ...common,
        kind,
        goal: "win",
        fen: bareKings,
        why: blank(),
        careful: blank(),
        moves: [],
      }
    case "rule":
      return { ...common, kind, fen: startFen, arrows: [], text: blank() }
  }
}

export const lessonName = ({ id, name }: Lesson) => name.uz.trim() || id

/** Doskadagi bitta holat. */
export type Shown = {
  chess: Chess
  /** Shu holatga olib kelgan yurish. */
  move?: Move
  /** `3. Bc4` */
  title?: string
}

/** Boshlang'ich holat va har yurishdan keyingisi. */
export function playLine(lesson: Lesson): Shown[] {
  let chess = new Chess(lesson.kind === "opening" ? startFen : lesson.fen)
  const line: Shown[] = [{ chess }]
  if (lesson.kind === "rule") return line
  for (const { san } of lesson.moves) {
    const title = `${chess.moveNumber()}${chess.turn() === "w" ? "." : "..."} ${san}`
    chess = new Chess(chess.fen())
    const move = chess.move(san)
    line.push({ chess, move, title })
  }
  return line
}

/** Endshpilda raqib yurishini ilovaning o'zi aytib beradi. */
export function newStep(lesson: Lesson, before: Chess, san: string) {
  const own =
    lesson.kind === "opening" ||
    before.turn() === playLine(lesson)[0].chess.turn()
  return { san, arrows: [], text: own ? blank() : null } satisfies LessonStep
}

/** Shu tildagi hamma matni yozilganmi. */
export function isTranslated(lesson: Lesson, language: Language) {
  const texts =
    lesson.kind === "rule"
      ? [lesson.text]
      : [
          lesson.why,
          lesson.careful,
          ...(lesson.kind === "opening" ? [lesson.plan] : []),
          ...lesson.moves.flatMap(({ text }) => text ?? []),
        ]
  return [lesson.name, ...texts].every((text) => text[language].trim())
}
