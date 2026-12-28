import { keepPreviousData, useQuery } from "@tanstack/react-query"
import { type FormEvent } from "react"
import { Link, useNavigate, useSearchParams } from "react-router"

import { Choice } from "@/components/choice"
import { Page } from "@/components/layout"
import { Empty, Loaded } from "@/components/list"
import { Releases } from "@/components/releases"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { type PuzzleChanges, type PuzzleEntry, api } from "@/lib/api"
import { describeThemes, levels, themeNames } from "@/lib/puzzles"
import { Daily } from "@/pages/puzzles/daily"

export function PuzzlesPage() {
  const changes = useQuery({
    queryKey: ["puzzles", "changes"],
    queryFn: api.puzzleChanges,
  })
  return (
    <Page title="Boshqotirmalar">
      <p className="text-sm text-muted-foreground">
        Lichess'ning ochiq bazasidan olingan. O'zgarishlar ilovaga chop
        etilgandan keyin boradi, kun boshqotirmasi esa darhol.
      </p>
      <Loaded query={changes}>
        {(changes) => (
          <Releases
            kind="puzzles"
            version={changes.version}
            changes={describeChanges(changes)}
          />
        )}
      </Loaded>
      <Daily />
      <Search />
    </Page>
  )
}

function describeChanges({ added, changed, removed }: PuzzleChanges) {
  const parts = [
    added > 0 && `Yangi: ${added} ta`,
    changed > 0 && `O'zgargan: ${changed} ta`,
    removed > 0 && `Ilovadan olinadi: ${removed} ta`,
  ].filter(Boolean)
  return parts.length > 0 && <p>{parts.join(". ")}</p>
}

/** Qidiruv manzil qatorida turadi: boshqotirmadan qaytilganda yo'qolmaydi. */
function Search() {
  const [params, setParams] = useSearchParams()
  const navigate = useNavigate()
  const theme = params.get("theme") ?? ""
  const level = params.get("level") ?? "all"
  const page = Number(params.get("page") ?? 0)
  const set = (name: string, value: string) =>
    setParams((old) => {
      const next = new URLSearchParams(old)
      if (value) next.set(name, value)
      else next.delete(name)
      if (name !== "page") next.delete("page")
      return next
    })
  const puzzles = useQuery({
    queryKey: ["puzzles", "list", theme, level, page],
    queryFn: () => api.puzzles({ theme, ...levels[level], page }),
    placeholderData: keepPreviousData,
  })

  function open(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const id = String(new FormData(event.currentTarget).get("id")).trim()
    void navigate(`/puzzles/${encodeURIComponent(id)}`)
  }

  return (
    <section className="grid gap-3">
      <h2 className="font-bold">Hammasi</h2>
      <div className="flex flex-wrap items-center gap-3">
        <select
          aria-label="Mavzu"
          className="h-8 rounded-lg border border-input bg-transparent px-2"
          value={theme}
          onChange={(event) => set("theme", event.target.value)}
        >
          <option value="">Hamma mavzular</option>
          {Object.entries(themeNames).map(([key, name]) => (
            <option key={key} value={key}>
              {name}
            </option>
          ))}
        </select>
        <Choice
          label="Daraja"
          value={level}
          options={{
            all: "Hammasi",
            ...Object.fromEntries(
              Object.entries(levels).map(([key, { name }]) => [key, name])
            ),
          }}
          onChange={(value) => set("level", value === "all" ? "" : value)}
        />
        <form className="flex gap-2" onSubmit={open}>
          <Input
            name="id"
            required
            aria-label="Lichess raqami"
            placeholder="Raqami: 5OLru"
            className="w-36"
          />
          <Button type="submit" variant="outline">
            Ochish
          </Button>
        </form>
      </div>
      <Loaded query={puzzles}>
        {({ puzzles, total, page_size }) => {
          if (total === 0) return <Empty>Bunday boshqotirma yo'q.</Empty>
          const pages = Math.ceil(total / page_size)
          return (
            <>
              <ul className="divide-y rounded-xl border bg-card">
                {puzzles.map((entry) => (
                  <Row key={entry.puzzle.id} entry={entry} />
                ))}
              </ul>
              <div className="flex flex-wrap items-center justify-between gap-3">
                <p className="text-sm text-muted-foreground">
                  Jami {total} ta, {page + 1}/{pages}-sahifa
                </p>
                <div className="flex gap-2">
                  <Button
                    variant="outline"
                    disabled={page === 0}
                    onClick={() => set("page", String(page - 1))}
                  >
                    Oldingi
                  </Button>
                  <Button
                    variant="outline"
                    disabled={page + 1 >= pages}
                    onClick={() => set("page", String(page + 1))}
                  >
                    Keyingi
                  </Button>
                </div>
              </div>
            </>
          )
        }}
      </Loaded>
    </section>
  )
}

function Row({ entry: { hidden, puzzle } }: { entry: PuzzleEntry }) {
  return (
    <li>
      <Link
        to={`/puzzles/${puzzle.id}`}
        className="flex flex-wrap items-center gap-x-4 gap-y-1 px-4 py-3 hover:bg-accent"
      >
        <span className="w-14 font-medium">{puzzle.id}</span>
        <span className="w-12 tabular-nums">{puzzle.rating}</span>
        <span className="min-w-0 flex-1 basis-48 text-sm text-muted-foreground">
          {describeThemes(puzzle)}
        </span>
        {(puzzle.hint || puzzle.why) && <span className="text-sm">Izohli</span>}
        {hidden && <span className="text-sm">Yashirilgan</span>}
      </Link>
    </li>
  )
}
