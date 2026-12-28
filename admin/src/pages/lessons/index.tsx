import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { ArrowDown, ArrowUp, Plus } from "lucide-react"
import { Link } from "react-router"

import { Page } from "@/components/layout"
import { Empty, Loaded } from "@/components/list"
import { Button } from "@/components/ui/button"
import { Switch } from "@/components/ui/switch"
import { type Lesson, type LessonEntry, api } from "@/lib/api"
import { kindNames, kinds, lessonName } from "@/lib/lessons"
import { lessonsQuery } from "@/lib/query"
import { LessonReleases } from "@/pages/lessons/releases"

export function LessonsPage() {
  const lessons = useQuery(lessonsQuery)
  return (
    <Page title="Darslar">
      <p className="text-sm text-muted-foreground">
        O'zgarishlar bu yerda qoralama bo'lib turadi. Ilovaga chop etilgandan
        keyin, foydalanuvchi uni ochganda boradi.
      </p>
      <Loaded query={lessons}>
        {(list) => (
          <>
            <LessonReleases list={list} />
            {kinds.map((kind) => (
              <Kind key={kind} kind={kind} all={list.lessons} />
            ))}
          </>
        )}
      </Loaded>
    </Page>
  )
}

function Kind({ kind, all }: { kind: Lesson["kind"]; all: LessonEntry[] }) {
  const client = useQueryClient()
  const order = useMutation({
    mutationFn: api.orderLessons,
    onSuccess: () => client.invalidateQueries(lessonsQuery),
  })
  const entries = all.filter(({ lesson }) => lesson.kind === kind)

  function swap(first: LessonEntry, second: LessonEntry) {
    const ids = all.map(({ id }) =>
      id === first.id ? second.id : id === second.id ? first.id : id
    )
    order.mutate(ids)
  }

  return (
    <section className="grid gap-3">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h2 className="font-bold">{kindNames[kind]}</h2>
        <Button asChild size="sm" variant="outline">
          <Link to={`/lessons/new-${kind}`}>
            <Plus /> Qo'shish
          </Link>
        </Button>
      </div>
      {entries.length === 0 ? (
        <Empty>Hali yo'q.</Empty>
      ) : (
        <ul className="divide-y rounded-xl border bg-card">
          {entries.map((entry, index) => (
            <Row
              key={entry.id}
              entry={entry}
              moving={order.isPending}
              onUp={index > 0 && (() => swap(entries[index - 1], entry))}
              onDown={
                index + 1 < entries.length &&
                (() => swap(entry, entries[index + 1]))
              }
            />
          ))}
        </ul>
      )}
    </section>
  )
}

const stateNames = {
  same: null,
  new: "Yangi",
  changed: "O'zgargan",
  removed: "Ilovadan olinadi",
}

function Row({
  entry,
  moving,
  onUp,
  onDown,
}: {
  entry: LessonEntry
  moving: boolean
  onUp: false | (() => void)
  onDown: false | (() => void)
}) {
  const client = useQueryClient()
  const hide = useMutation({
    mutationFn: (hidden: boolean) =>
      api.saveLesson(entry.id, { ...entry, hidden }),
    onSuccess: () => {
      void client.invalidateQueries({ queryKey: ["audit"] })
      return client.invalidateQueries(lessonsQuery)
    },
  })
  const name = lessonName(entry.lesson)
  const notes = [
    stateNames[entry.state],
    entry.missing.length > 0 && "To'liq emas",
  ].filter(Boolean)
  return (
    <li className="flex items-center gap-1 p-2 sm:gap-2 sm:px-4">
      <Link
        to={`/lessons/${entry.id}`}
        className="flex min-w-0 flex-1 flex-wrap items-center gap-x-3 rounded-md p-2 font-medium hover:underline"
      >
        <span className={entry.hidden ? "text-muted-foreground" : ""}>
          {name}
        </span>
        {notes.map((note) => (
          <span
            key={note as string}
            className="rounded-full bg-muted px-2 py-0.5 text-xs text-muted-foreground"
          >
            {note}
          </span>
        ))}
      </Link>
      <Button
        size="icon"
        variant="ghost"
        aria-label={`Yuqoriga: ${name}`}
        disabled={!onUp || moving}
        onClick={onUp || undefined}
      >
        <ArrowUp />
      </Button>
      <Button
        size="icon"
        variant="ghost"
        aria-label={`Pastga: ${name}`}
        disabled={!onDown || moving}
        onClick={onDown || undefined}
      >
        <ArrowDown />
      </Button>
      <Switch
        aria-label={`Ilovada ko'rinsin: ${name}`}
        title="Ilovada ko'rinsin"
        checked={hide.isPending ? !hide.variables : !entry.hidden}
        disabled={hide.isPending}
        onCheckedChange={(shown) => hide.mutate(!shown)}
      />
    </li>
  )
}
