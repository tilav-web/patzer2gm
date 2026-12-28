import { Chess, type PieceSymbol } from "chess.js"
import { ExternalLink, PencilLine, Trash2, X } from "lucide-react"
import { useState } from "react"

import { Board } from "@/components/board"
import { Confirm } from "@/components/confirm"
import { Button } from "@/components/ui/button"
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import type { Lesson, LessonStep } from "@/lib/api"
import { newStep, playLine } from "@/lib/lessons"

const promotions: [PieceSymbol, string][] = [
  ["q", "Farzin"],
  ["r", "Rux"],
  ["b", "Fil"],
  ["n", "Ot"],
]

type Props = {
  lesson: Lesson
  step: number
  onStep: (step: number) => void
  onChange: (lesson: Lesson) => void
}

/** Doska va darsning yurishlari. Doskada qilingan yurish darsga qo'shiladi. */
export function LessonBoard({ lesson, step, onStep, onChange }: Props) {
  const [drawing, setDrawing] = useState(false)
  const [promotion, setPromotion] = useState<{ from: string; to: string }>()
  // O'rniga qo'yilsa, keyingi yurishlar o'chadigan yurish.
  const [replacement, setReplacement] = useState<string>()

  const line = playLine(lesson)
  const moves = lesson.kind === "rule" ? [] : lesson.moves
  const shown = line[Math.min(step, line.length - 1)]
  const isPlan = lesson.kind !== "rule" && step === line.length
  // Chiziqlar qoidada holatning o'zida, darsda yurishdan keyin bo'ladi.
  const current = moves[step - 1]
  const arrows = lesson.kind === "rule" ? lesson.arrows : current?.arrows
  const side =
    lesson.kind === "opening"
      ? lesson.side
      : lesson.kind === "endgame" && line[0].chess.turn() === "b"
        ? "black"
        : "white"

  const setMoves = (moves: LessonStep[]) =>
    onChange({ ...lesson, moves } as Lesson)

  function setArrows(arrows: string[]) {
    if (lesson.kind === "rule") onChange({ ...lesson, arrows })
    else
      setMoves(
        moves.map((move) => (move === current ? { ...move, arrows } : move))
      )
  }

  function toggleArrow(arrow: string) {
    if (!arrows) return
    // Darsda chiziq donadan boshlanadi, serverda ham shunday tekshiriladi.
    if (lesson.kind !== "rule" && !shown.chess.get(arrow.slice(0, 2) as "a1"))
      return
    setArrows(
      arrows.includes(arrow)
        ? arrows.filter((item) => item !== arrow)
        : [...arrows, arrow]
    )
  }

  function play(from: string, to: string, piece?: PieceSymbol) {
    const options = shown.chess
      .moves({ verbose: true })
      .filter((move) => move.from === from && move.to === to)
    if (options.length > 1 && !piece) {
      setPromotion({ from, to })
      return
    }
    const { san } = options.find((move) => move.promotion === piece)!
    if (moves[step]?.san === san) onStep(step + 1)
    else if (moves[step]) setReplacement(san)
    else add(san)
  }

  function add(san: string) {
    setMoves([...moves.slice(0, step), newStep(lesson, shown.chess, san)])
    onStep(step + 1)
  }

  function cut() {
    setMoves(moves.slice(0, step - 1))
    onStep(step - 1)
  }

  return (
    <div className="mx-auto grid w-full max-w-xl min-w-0 gap-3">
      <Board
        chess={shown.chess}
        lastMove={shown.move}
        side={side}
        arrows={isPlan ? [] : (arrows ?? [])}
        drawing={drawing && !!arrows}
        onArrow={toggleArrow}
        onMove={lesson.kind === "rule" || isPlan ? undefined : play}
      />
      {lesson.kind !== "rule" && (
        <div
          role="group"
          aria-label="Darsning qadamlari"
          className="flex flex-wrap gap-1"
        >
          {["Boshi", ...line.slice(1).map(({ title }) => title!), "Yakuni"].map(
            (title, index) => (
              <Button
                key={index}
                type="button"
                size="sm"
                variant={index === step ? "default" : "outline"}
                aria-pressed={index === step}
                onClick={() => onStep(index)}
              >
                {title}
              </Button>
            )
          )}
        </div>
      )}
      <div className="flex flex-wrap items-center gap-2">
        {arrows && (
          <Button
            type="button"
            size="sm"
            variant={drawing ? "default" : "outline"}
            aria-pressed={drawing}
            onClick={() => setDrawing(!drawing)}
          >
            <PencilLine /> Chiziq chizish
          </Button>
        )}
        {arrows?.map((arrow) => (
          <Button
            key={arrow}
            type="button"
            size="sm"
            variant="secondary"
            aria-label={`Chiziqni o'chirish: ${arrow.slice(0, 2)} dan ${arrow.slice(2)} ga`}
            onClick={() => toggleArrow(arrow)}
          >
            {arrow.slice(0, 2)}→{arrow.slice(2)} <X />
          </Button>
        ))}
        {current &&
          (step === moves.length ? (
            <Button type="button" size="sm" variant="ghost" onClick={cut}>
              <Trash2 /> Yurishni o'chirish
            </Button>
          ) : (
            <Confirm
              trigger={
                <Button type="button" size="sm" variant="ghost">
                  <Trash2 /> Shu yurishdan boshlab o'chirish
                </Button>
              }
              title={`${moves.length - step + 1} ta yurish o'chirilsinmi?`}
              description={`${shown.title} va undan keyingi hamma yurish izohlari bilan o'chadi.`}
              action="O'chirish"
              destructive
              onConfirm={cut}
            />
          ))}
      </div>
      <p className="text-sm text-muted-foreground">
        {drawing && arrows
          ? "Boshlanadigan katakni, keyin tugaydiganini bosing. Borini qayta chizsangiz, o'chadi."
          : lesson.kind === "rule"
            ? "Chiziqni o'ng tugma bilan sudrab ham chizsa bo'ladi."
            : "Doskada yurilgan yurish darsga qo'shiladi. Chiziq yurishdan keyin, o'ng tugma bilan sudrab ham chiziladi."}
      </p>

      <Dialog
        open={!!promotion}
        onOpenChange={(open) => !open && setPromotion(undefined)}
      >
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Piyoda nimaga aylanadi?</DialogTitle>
            <DialogDescription className="sr-only">
              Donani tanlang
            </DialogDescription>
          </DialogHeader>
          <div className="grid grid-cols-2 gap-2">
            {promotions.map(([piece, name]) => (
              <Button
                key={piece}
                type="button"
                variant="outline"
                onClick={() => {
                  setPromotion(undefined)
                  play(promotion!.from, promotion!.to, piece)
                }}
              >
                {name}
              </Button>
            ))}
          </div>
        </DialogContent>
      </Dialog>
      <Confirm
        open={!!replacement}
        onOpenChange={(open) => !open && setReplacement(undefined)}
        title={`Yurish ${replacement} ga almashsinmi?`}
        description={`Shu joydan keyingi ${moves.length - step} ta yurish izohlari bilan o'chadi.`}
        action="Almashtirish"
        destructive
        onConfirm={() => add(replacement!)}
      />
    </div>
  )
}

/** Endshpil yoki qoidaning boshlang'ich holati. */
export function StartFen({
  lesson,
  onChange,
}: {
  lesson: Exclude<Lesson, { kind: "opening" }>
  onChange: (lesson: Lesson) => void
}) {
  const [fen, setFen] = useState(lesson.fen)
  const [asking, setAsking] = useState(false)
  const [error, setError] = useState("")
  const dependent =
    lesson.kind === "rule" ? lesson.arrows.length : lesson.moves.length

  const place = () =>
    onChange({
      ...lesson,
      fen: fen.trim(),
      ...(lesson.kind === "rule" ? { arrows: [] } : { moves: [] }),
    } as Lesson)

  function check() {
    try {
      new Chess(fen.trim())
    } catch {
      setError("Bunday holat bo'lmaydi")
      return
    }
    setError("")
    if (dependent) setAsking(true)
    else place()
  }

  return (
    <div className="grid gap-2">
      <Label htmlFor="fen">Boshlang'ich holat (FEN)</Label>
      <div className="flex gap-2">
        <Input
          id="fen"
          value={fen}
          aria-invalid={!!error}
          aria-describedby="fen-hint"
          onChange={(event) => setFen(event.target.value)}
        />
        <Button
          type="button"
          variant="outline"
          disabled={fen.trim() === lesson.fen}
          onClick={check}
        >
          Qo'yish
        </Button>
      </div>
      <p id="fen-hint" className="text-sm text-muted-foreground">
        {error && <span className="text-destructive">{error}. </span>}
        Holatni{" "}
        <a
          className="underline"
          href={`https://lichess.org/editor/${lesson.fen.replaceAll(" ", "_")}`}
          target="_blank"
          rel="noreferrer"
        >
          Lichess muharririda <ExternalLink className="inline size-3" />
        </a>{" "}
        terib, FEN qatorini shu yerga qo'ying.
      </p>
      <Confirm
        open={asking}
        onOpenChange={setAsking}
        title="Holat almashsinmi?"
        description={
          lesson.kind === "rule"
            ? "Chiziqlar o'chadi."
            : "Darsning hamma yurishi izohlari bilan o'chadi."
        }
        action="Almashtirish"
        destructive
        onConfirm={place}
      />
    </div>
  )
}
