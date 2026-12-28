import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { ArrowLeft, Trash2 } from "lucide-react"
import { type FormEvent, useState } from "react"
import { flushSync } from "react-dom"
import { Link, Navigate, useNavigate, useParams } from "react-router"
import { toast } from "sonner"

import { Choice } from "@/components/choice"
import { Confirm } from "@/components/confirm"
import { LanguageTabs } from "@/components/language-tabs"
import { Page } from "@/components/layout"
import { Loaded } from "@/components/list"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Textarea } from "@/components/ui/textarea"
import { UnsavedGuard } from "@/components/unsaved-guard"
import {
  type Language,
  type Lesson,
  type LessonEntry,
  type LocalText,
  api,
} from "@/lib/api"
import {
  goalNames,
  isTranslated,
  kinds,
  lessonName,
  newLesson,
  playLine,
} from "@/lib/lessons"
import { lessonsQuery } from "@/lib/query"
import { LessonBoard, StartFen } from "@/pages/lessons/lesson-board"

/** `/lessons/12` yoki `/lessons/new-opening`. */
export function LessonPage() {
  const id = useParams().id!
  const lessons = useQuery(lessonsQuery)
  const kind = kinds.find((kind) => id === `new-${kind}`)
  if (kind) return <Editor key={id} saved={newLesson(kind)} />
  return (
    <Loaded query={lessons}>
      {(list) => {
        const entry = list.lessons.find((entry) => entry.id === Number(id))
        if (!entry) return <Navigate to="/lessons" replace />
        return <Editor key={id} entry={entry} saved={entry.lesson} />
      }}
    </Loaded>
  )
}

/** Yurishlardan tashqari maydonlar. */
type TextField = "name" | "why" | "plan" | "careful" | "text"

function Editor({ entry, saved }: { entry?: LessonEntry; saved: Lesson }) {
  const [draft, setDraft] = useState<Lesson>()
  // 0: boshlang'ich holat, oxirgi yurishdan keyingisi: yakuniy matnlar.
  const [step, setStep] = useState(0)
  const [language, setLanguage] = useState<Language>("uz")
  const client = useQueryClient()
  const navigate = useNavigate()
  const lesson = draft ?? saved

  const refresh = () => {
    void client.invalidateQueries({ queryKey: ["audit"] })
    return client.invalidateQueries(lessonsQuery)
  }
  /** Saqlanmagan narsa qolmadi: ogohlantirish chiqmasin. */
  const leave = (path: string) => {
    flushSync(() => setDraft(undefined))
    void navigate(path, { replace: true })
  }
  const save = useMutation({
    mutationFn: async (lesson: Lesson) => {
      if (entry) await api.saveLesson(entry.id, { ...entry, lesson })
      // Yangisi chop etishga tayyor bo'lguncha yashirin turadi.
      else return (await api.createLesson({ hidden: true, lesson })).id
    },
    onSuccess: async (id, sent) => {
      toast.success("Qoralama saqlandi")
      await refresh()
      if (id) leave(`/lessons/${id}`)
      // Saqlanayotganda yozilgani yo'qolmasin.
      else setDraft((now) => (now === sent ? undefined : now))
    },
  })
  const remove = useMutation({
    mutationFn: () => api.deleteLesson(entry!.id),
    onSuccess: async () => {
      toast.success("O'chirildi")
      leave("/lessons")
      await refresh()
    },
  })

  function submit(event: FormEvent) {
    event.preventDefault()
    save.mutate(lesson)
  }

  const field = (name: TextField, label: string, hint?: string) => {
    const text = (lesson as unknown as Record<TextField, LocalText>)[name]
    return (
      <TextInput
        key={name}
        id={name}
        label={label}
        hint={hint}
        short={name === "name"}
        value={text[language]}
        onChange={(value) =>
          setDraft({
            ...lesson,
            [name]: { ...text, [language]: value },
          } as Lesson)
        }
      />
    )
  }

  const moves = lesson.kind === "rule" ? [] : lesson.moves
  const isPlan = lesson.kind !== "rule" && step === moves.length + 1
  const move = moves[step - 1]

  return (
    <Page
      title={lessonName(lesson) || "Yangi dars"}
      action={
        <Button asChild variant="ghost">
          <Link to="/lessons">
            <ArrowLeft /> Darslar
          </Link>
        </Button>
      }
    >
      <form className="grid items-start gap-6 lg:grid-cols-2" onSubmit={submit}>
        <LessonBoard
          lesson={lesson}
          step={step}
          onStep={setStep}
          onChange={setDraft}
        />
        <div className="grid gap-5">
          {!entry && (
            <div className="grid gap-2">
              <Label htmlFor="slug">Kalit</Label>
              <Input
                id="slug"
                required
                pattern="[a-z][a-zA-Z0-9]{1,39}"
                title="Lotin harflari va raqam, kichik harfdan boshlansin"
                placeholder="viennaGame"
                value={lesson.id}
                onChange={(event) =>
                  setDraft({ ...lesson, id: event.target.value })
                }
              />
              <p className="text-sm text-muted-foreground">
                Foydalanuvchining «o'rganildi» belgisi shu nom bilan saqlanadi,
                keyin o'zgartirib bo'lmaydi.
              </p>
            </div>
          )}
          {lesson.kind === "opening" && (
            <Choice
              label="Foydalanuvchi rangi"
              value={lesson.side}
              options={{ white: "Oqlar bilan", black: "Qoralar bilan" }}
              onChange={(side) =>
                setDraft({ ...lesson, side: side as typeof lesson.side })
              }
            />
          )}
          {lesson.kind === "endgame" && (
            <Choice
              label="Maqsad"
              value={lesson.goal}
              options={goalNames}
              onChange={(goal) =>
                setDraft({ ...lesson, goal: goal as typeof lesson.goal })
              }
            />
          )}
          {lesson.kind !== "opening" && step === 0 && (
            <StartFen
              key={lesson.fen}
              lesson={lesson}
              onChange={(lesson) => setDraft(lesson)}
            />
          )}
          <LanguageTabs
            value={language}
            onChange={setLanguage}
            isDone={(language) => isTranslated(lesson, language)}
          >
            {() => (
              <>
                {step === 0 && field("name", "Nomi")}
                {lesson.kind === "rule" && field("text", "Matni")}
                {step === 0 &&
                  lesson.kind === "opening" &&
                  field("why", "Nega shunday boshlanadi")}
                {step === 0 &&
                  lesson.kind === "endgame" &&
                  field("why", "Asosiy g'oya", "Qachon kerak bo'lishi ham")}
                {move?.text && (
                  <TextInput
                    key={step}
                    id="move"
                    label={`${playLine(lesson)[step].title} yurishining izohi`}
                    value={move.text[language]}
                    onChange={(value) =>
                      setDraft({
                        ...lesson,
                        moves: moves.map((item) =>
                          item === move
                            ? {
                                ...move,
                                text: { ...move.text!, [language]: value },
                              }
                            : item
                        ),
                      } as Lesson)
                    }
                  />
                )}
                {move && !move.text && (
                  <p className="text-muted-foreground">
                    Raqibning yurishi: uni ilovaning o'zi aytib beradi.
                  </p>
                )}
                {isPlan &&
                  lesson.kind === "opening" &&
                  field("plan", "Keyingi reja")}
                {isPlan && field("careful", "Ko'p uchraydigan xato")}
              </>
            )}
          </LanguageTabs>
          {lesson.kind === "endgame" && (
            <p className="text-sm text-muted-foreground">
              Server faqat yurishlar qoidaligini tekshiradi. Holat haqiqatan
              yutuqmi yoki durangmi, chop etgach ilovada mashqini o'ynab
              ko'ring.
            </p>
          )}
          {entry && !draft && entry.missing.length > 0 && (
            <div className="rounded-xl border p-4">
              <h2 className="font-medium">Chop etish uchun yetishmaydi</h2>
              <ul className="max-h-48 list-inside list-disc overflow-y-auto text-sm">
                {entry.missing.map((item) => (
                  <li key={item}>{item}</li>
                ))}
              </ul>
            </div>
          )}
          <div className="flex flex-wrap gap-3">
            <Button type="submit" disabled={!draft || save.isPending}>
              {save.isPending ? "Saqlanmoqda…" : "Qoralamani saqlash"}
            </Button>
            {draft && entry && (
              <Button
                type="button"
                variant="outline"
                onClick={() => {
                  setDraft(undefined)
                  setStep(0)
                }}
              >
                O'zgarishni bekor qilish
              </Button>
            )}
            {entry && (
              <Confirm
                trigger={
                  <Button
                    type="button"
                    variant="ghost"
                    className="ml-auto text-destructive"
                    disabled={remove.isPending}
                  >
                    <Trash2 /> O'chirish
                  </Button>
                }
                title={`«${lessonName(lesson)}» o'chirilsinmi?`}
                description="Qoralamadan butunlay o'chadi, ilovadan keyingi nashrda yo'qoladi. Vaqtincha kerak bo'lmasa, ro'yxatda yashirib qo'ying."
                action="O'chirish"
                destructive
                onConfirm={() => remove.mutate()}
              />
            )}
          </div>
        </div>
      </form>
      <UnsavedGuard when={!!draft} />
    </Page>
  )
}

function TextInput(props: {
  id: string
  label: string
  hint?: string
  /** Bir qatorli. */
  short?: boolean
  value: string
  onChange: (value: string) => void
}) {
  // Chegaralar: server/src/lessons.rs
  const limit = props.short ? 60 : 600
  const common = {
    id: props.id,
    value: props.value,
    maxLength: limit,
    "aria-describedby": `${props.id}-hint`,
  }
  return (
    <div className="grid gap-2">
      <Label htmlFor={props.id}>{props.label}</Label>
      {props.short ? (
        <Input
          {...common}
          onChange={(event) => props.onChange(event.target.value)}
        />
      ) : (
        <Textarea
          {...common}
          rows={5}
          onChange={(event) => props.onChange(event.target.value)}
        />
      )}
      <p id={`${props.id}-hint`} className="text-sm text-muted-foreground">
        {props.hint && `${props.hint}. `}
        {props.value.length}/{limit}
      </p>
    </div>
  )
}
