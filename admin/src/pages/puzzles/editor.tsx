import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { ArrowLeft, ExternalLink } from "lucide-react"
import { type FormEvent, useState } from "react"
import { useNavigate, useParams } from "react-router"
import { toast } from "sonner"

import { Board } from "@/components/board"
import { LanguageTabs } from "@/components/language-tabs"
import { Page } from "@/components/layout"
import { Loaded } from "@/components/list"
import { StepButtons } from "@/components/step-buttons"
import { TextInput } from "@/components/text-input"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Switch } from "@/components/ui/switch"
import { UnsavedGuard } from "@/components/unsaved-guard"
import {
  type Language,
  type LocalText,
  type PuzzleDraft,
  type PuzzleEntry,
  api,
  languages,
} from "@/lib/api"
import { describeThemes, playPuzzle } from "@/lib/puzzles"

export function PuzzlePage() {
  const id = useParams().id!
  const navigate = useNavigate()
  const puzzle = useQuery({
    queryKey: ["puzzles", id],
    queryFn: () => api.puzzle(id),
  })
  return (
    <Page
      title={`Boshqotirma ${id}`}
      action={
        <Button variant="ghost" onClick={() => void navigate(-1)}>
          <ArrowLeft /> Orqaga
        </Button>
      }
    >
      <Loaded query={puzzle}>
        {(entry) => <Editor key={id} entry={entry} />}
      </Loaded>
    </Page>
  )
}

const blank: LocalText = { uz: "", ru: "", en: "" }
/** Hech narsa yozilmagan bo'lsa, ilova o'zi izohlaydi. */
const orNothing = (text: LocalText | null) =>
  text && languages.some((language) => text[language].trim()) ? text : null

function Editor({ entry }: { entry: PuzzleEntry }) {
  const { puzzle } = entry
  const [draft, setDraft] = useState<PuzzleDraft>()
  const [step, setStep] = useState(1)
  const [language, setLanguage] = useState<Language>("uz")
  const client = useQueryClient()
  const saved: PuzzleDraft = {
    hidden: entry.hidden,
    hint: puzzle.hint ?? null,
    why: puzzle.why ?? null,
  }
  const value = draft ?? saved
  const save = useMutation({
    mutationFn: (draft: PuzzleDraft) =>
      api.savePuzzle(puzzle.id, {
        hidden: draft.hidden,
        hint: orNothing(draft.hint),
        why: orNothing(draft.why),
      }),
    onSuccess: async (_, sent) => {
      toast.success("Qoralama saqlandi")
      void client.invalidateQueries({ queryKey: ["audit"] })
      void client.invalidateQueries({ queryKey: ["daily"] })
      await client.invalidateQueries({ queryKey: ["puzzles"] })
      // Saqlanayotganda yozilgani yo'qolmasin.
      setDraft((now) => (now === sent ? undefined : now))
    },
  })
  const line = playPuzzle(puzzle)
  const shown = line[step]

  function submit(event: FormEvent) {
    event.preventDefault()
    save.mutate(value)
  }

  const field = (name: "hint" | "why", label: string, hint: string) => {
    const text = value[name] ?? blank
    return (
      <TextInput
        id={name}
        label={label}
        hint={hint}
        limit={400}
        value={text[language]}
        onChange={(written) =>
          setDraft({ ...value, [name]: { ...text, [language]: written } })
        }
      />
    )
  }

  return (
    <div className="grid items-start gap-6 lg:grid-cols-2">
      <div className="mx-auto grid w-full max-w-xl min-w-0 gap-3">
        <Board
          chess={shown.chess}
          lastMove={shown.move}
          side={line[1].chess.turn() === "w" ? "white" : "black"}
        />
        <StepButtons
          label="Yechim"
          titles={["Boshi", ...line.slice(1).map(({ title }) => title!)]}
          step={step}
          onStep={setStep}
        />
        <p className="text-sm text-muted-foreground">
          Birinchi yurishni raqib qiladi, keyin foydalanuvchi topadi.
        </p>
      </div>
      <div className="grid gap-6">
        <p>
          Reyting {puzzle.rating}. {describeThemes(puzzle)}.{" "}
          <a
            className="underline"
            href={`https://lichess.org/training/${puzzle.id}`}
            target="_blank"
            rel="noreferrer"
          >
            Lichess'da <ExternalLink className="inline size-3" />
          </a>
        </p>
        <form className="grid gap-5" onSubmit={submit}>
          <div className="flex items-center gap-3">
            <Switch
              id="shown"
              checked={!value.hidden}
              onCheckedChange={(shown) =>
                setDraft({ ...value, hidden: !shown })
              }
            />
            <Label htmlFor="shown">Ilovada ko'rinsin</Label>
          </div>
          <LanguageTabs
            value={language}
            onChange={setLanguage}
            isDone={(language) =>
              !!value.hint?.[language].trim() && !!value.why?.[language].trim()
            }
          >
            {() => (
              <>
                {field(
                  "hint",
                  "Maslahat",
                  "Bo'sh bo'lsa, qaysi dona yurishi aytiladi"
                )}
                {field(
                  "why",
                  "Yechimning sababi",
                  "Bo'sh bo'lsa, ilova o'zi izohlaydi"
                )}
              </>
            )}
          </LanguageTabs>
          <Button
            type="submit"
            className="justify-self-start"
            disabled={!draft || save.isPending}
          >
            {save.isPending ? "Saqlanmoqda…" : "Qoralamani saqlash"}
          </Button>
        </form>
        {!entry.hidden && <DayForm id={puzzle.id} />}
      </div>
      <UnsavedGuard when={!!draft} />
    </div>
  )
}

/** Shu boshqotirmani kun boshqotirmasi qilish. */
function DayForm({ id }: { id: string }) {
  const [day, setDay] = useState("")
  const client = useQueryClient()
  const set = useMutation({
    mutationFn: () => api.setDaily(day, id),
    onSuccess: () => {
      toast.success("Kun belgilandi")
      setDay("")
      void client.invalidateQueries({ queryKey: ["audit"] })
      return client.invalidateQueries({ queryKey: ["daily"] })
    },
  })
  return (
    <form
      className="flex flex-wrap items-end gap-3 border-t pt-5"
      onSubmit={(event) => {
        event.preventDefault()
        set.mutate()
      }}
    >
      <div className="grid gap-2">
        <Label htmlFor="day">Kun boshqotirmasi qilish</Label>
        <Input
          id="day"
          type="date"
          required
          value={day}
          onChange={(event) => setDay(event.target.value)}
        />
      </div>
      <Button type="submit" variant="outline" disabled={set.isPending}>
        Belgilash
      </Button>
    </form>
  )
}
