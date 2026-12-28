import { Chessground } from "@lichess-org/chessground"
import type { Api } from "@lichess-org/chessground/api"
import "@lichess-org/chessground/assets/chessground.base.css"
import "@lichess-org/chessground/assets/chessground.brown.css"
import "@lichess-org/chessground/assets/chessground.cburnett.css"
import type { Key } from "@lichess-org/chessground/types"
import type { Chess, Move } from "chess.js"
import { type PointerEvent, useEffect, useRef, useState } from "react"

type Props = {
  chess: Chess
  lastMove?: Move
  side: "white" | "black"
  /** "e4d5" */
  arrows?: string[]
  /** Yurish tanlangan. Berilmasa, donalar qimirlamaydi. */
  onMove?: (from: string, to: string) => void
  /** Chiziq chizilgan yoki borining ustidan qayta chizilgan. */
  onArrow?: (arrow: string) => void
  /** Chap tugma ham chiziq chizadi: telefonda o'ng tugma yo'q. */
  drawing?: boolean
}

/** Doska. Chiziq o'ng tugma bilan sudrab, [drawing] da ikki katakka bosib
 * ham chiziladi. */
export function Board({
  chess,
  side,
  arrows = [],
  drawing = false,
  ...props
}: Props) {
  const element = useRef<HTMLDivElement>(null)
  const board = useRef<Api>(null)
  // Chiziq boshlangan katak.
  const [from, setFrom] = useState<Key>()
  const pressed = useRef<Key>(undefined)
  const { lastMove, onMove, onArrow } = props

  useEffect(() => {
    const created = Chessground(element.current!, {
      premovable: { enabled: false },
      drawable: { enabled: false },
      disableContextMenu: true,
      animation: { enabled: false },
    })
    board.current = created
    return () => created.destroy()
  }, [])

  // Bog'liqliksiz: rad etilgan yurishdan keyin ham dona joyiga qaytsin.
  useEffect(() => {
    const turn = chess.turn() === "w" ? "white" : "black"
    const dests = new Map<Key, Key[]>()
    if (onMove && !drawing) {
      for (const { from, to } of chess.moves({ verbose: true }))
        dests.set(from, [...(dests.get(from) ?? []), to])
    }
    board.current!.set({
      fen: chess.fen(),
      orientation: side,
      turnColor: turn,
      check: chess.isCheck(),
      lastMove: lastMove && [lastMove.from, lastMove.to],
      movable: {
        free: false,
        color: turn,
        dests,
        events: { after: (from, to) => onMove?.(from, to) },
      },
      highlight: {
        custom: new Map(drawing && from ? [[from, "arrow-from"]] : []),
      },
    })
    board.current!.setAutoShapes(
      arrows.map((arrow) => ({
        orig: arrow.slice(0, 2) as Key,
        dest: arrow.slice(2) as Key,
        brush: "blue",
      }))
    )
    // Birinchi holat darrov ko'rinadi, faqat keyingilari siljib o'tadi.
    board.current!.set({ animation: { enabled: true, duration: 150 } })
  })

  const keyAt = (event: PointerEvent) =>
    board.current!.getKeyAtDomPos([event.clientX, event.clientY])

  function press(event: PointerEvent) {
    pressed.current = event.button === 2 || drawing ? keyAt(event) : undefined
  }

  function release(event: PointerEvent) {
    const start = pressed.current
    const end = keyAt(event)
    pressed.current = undefined
    if (!start || !end) return
    if (start !== end) {
      setFrom(undefined)
      onArrow?.(start + end)
    } else if (drawing) {
      setFrom(from ? undefined : end)
      if (from && from !== end) onArrow?.(from + end)
    }
  }

  return (
    <div
      className={drawing ? "touch-none" : ""}
      onPointerDownCapture={press}
      onPointerUpCapture={release}
    >
      <div ref={element} className="aspect-square w-full" />
    </div>
  )
}
