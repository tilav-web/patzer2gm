import { useMutation, useQueryClient } from "@tanstack/react-query"
import { Check, Trash2 } from "lucide-react"
import { useState } from "react"

import { Confirm } from "@/components/confirm"
import { Page } from "@/components/layout"
import { Empty, Loaded, MoreButton, useList } from "@/components/list"
import { Button } from "@/components/ui/button"
import { Label } from "@/components/ui/label"
import { Textarea } from "@/components/ui/textarea"
import { UnsavedGuard } from "@/components/unsaved-guard"
import {
  type Feedback,
  type FeedbackMark,
  api,
  languageNames,
  platformNames,
} from "@/lib/api"
import { formatTime } from "@/lib/format"

const kindNames: Record<Feedback["kind"], string> = {
  problem: "Muammo",
  idea: "Taklif",
  other: "Boshqa",
}

export function FeedbackPage() {
  // Serverdagi PAGE_SIZE bilan bir xil: server/src/feedback.rs
  const feedback = useList("feedback", 30, api.feedback)
  // Hali saqlanmagan izohlar.
  const [notes, setNotes] = useState<Record<number, string>>({})
  const client = useQueryClient()
  const refresh = () =>
    Promise.all(
      ["feedback", "stats", "audit"].map((name) =>
        client.invalidateQueries({ queryKey: [name] })
      )
    )
  function setNote(id: number, text?: string) {
    setNotes((old) => {
      const next = { ...old }
      if (text === undefined) delete next[id]
      else next[id] = text
      return next
    })
  }
  function forget(id: number) {
    setNote(id)
    return refresh()
  }
  const mark = useMutation({
    mutationFn: ({ id, ...mark }: FeedbackMark & { id: number }) =>
      api.markFeedback(id, mark),
    onSuccess: (_, { id }) => forget(id),
  })
  const remove = useMutation({
    mutationFn: api.deleteFeedback,
    onSuccess: (_, id) => forget(id),
  })
  return (
    <Page title="Fikrlar">
      <UnsavedGuard when={Object.keys(notes).length > 0} />
      <Loaded query={feedback}>
        {(items) =>
          items.length === 0 ? (
            <Empty>Hali hech kim yozmagan.</Empty>
          ) : (
            <ul className="grid gap-4">
              {items.map((item) => (
                <Item
                  key={item.id}
                  item={item}
                  note={notes[item.id]}
                  busy={mark.isPending}
                  onNote={(text) =>
                    setNote(item.id, text === item.note ? undefined : text)
                  }
                  onMark={(change) => mark.mutate({ id: item.id, ...change })}
                  onDelete={() => remove.mutate(item.id)}
                />
              ))}
            </ul>
          )
        }
      </Loaded>
      <MoreButton query={feedback} />
    </Page>
  )
}

function Item(props: {
  item: Feedback
  /** Saqlanmagan izoh. */
  note: string | undefined
  busy: boolean
  onNote: (text: string) => void
  onMark: (mark: FeedbackMark) => void
  onDelete: () => void
}) {
  const { item } = props
  const note = props.note ?? item.note
  return (
    <li className="grid gap-3 rounded-xl border bg-card p-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="font-medium">
          {kindNames[item.kind]}
          {!item.done && (
            <span className="ml-2 rounded-md bg-primary px-2 py-0.5 text-xs text-primary-foreground">
              Yangi
            </span>
          )}
        </h2>
        <p className="text-sm text-muted-foreground">
          {formatTime(item.at)}, {platformNames[item.platform]}, {item.build}
          -yig'ish, {languageNames[item.language].toLowerCase()}
        </p>
      </div>
      <p className="break-words whitespace-pre-wrap">{item.text}</p>
      <p className="text-sm break-words text-muted-foreground">
        {item.contact ? `Aloqa: ${item.contact}. ` : "Aloqa qoldirmagan. "}
        Tizim: {item.os}
      </p>
      <div className="grid gap-2">
        <Label htmlFor={`note-${item.id}`}>Ichki izoh</Label>
        <Textarea
          id={`note-${item.id}`}
          maxLength={2000}
          value={note}
          onChange={(event) => props.onNote(event.target.value)}
        />
      </div>
      <div className="flex flex-wrap gap-2">
        <Button
          size="sm"
          variant={item.done ? "outline" : "default"}
          disabled={props.busy}
          onClick={() => props.onMark({ done: !item.done, note })}
        >
          {item.done ? (
            "Yangi deb belgilash"
          ) : (
            <>
              <Check /> Ko'rib chiqildi
            </>
          )}
        </Button>
        {props.note !== undefined && (
          <Button
            size="sm"
            variant="outline"
            disabled={props.busy}
            onClick={() => props.onMark({ done: item.done, note })}
          >
            Izohni saqlash
          </Button>
        )}
        <Confirm
          trigger={
            <Button
              size="icon-sm"
              variant="ghost"
              className="ml-auto"
              aria-label="O'chirish"
            >
              <Trash2 />
            </Button>
          }
          title="Xabar o'chirilsinmi?"
          description="Matni va aloqa ma'lumoti butunlay o'chadi."
          action="O'chirish"
          destructive
          onConfirm={props.onDelete}
        />
      </div>
    </li>
  )
}
