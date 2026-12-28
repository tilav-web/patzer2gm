import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { type FormEvent, useState } from "react"
import { toast } from "sonner"

import { Confirm } from "@/components/confirm"
import { Loaded } from "@/components/list"
import { Button } from "@/components/ui/button"
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { type LessonList, api } from "@/lib/api"
import { formatTime } from "@/lib/format"
import { lessonName } from "@/lib/lessons"

/** Chop etish: nima o'zgargani, nima yetishmayotgani va eski nashrlar. */
export function Releases({ list }: { list: LessonList }) {
  const [note, setNote] = useState("")
  const refresh = useRefresh()
  const publish = useMutation({
    mutationFn: () => api.publishLessons(note),
    onSuccess: async ({ version }) => {
      setNote("")
      toast.success(`${version}-nashr chiqdi`)
      await refresh()
    },
  })
  const named = (state: string) =>
    list.lessons
      .filter((entry) => entry.state === state)
      .map(({ lesson }) => lessonName(lesson))
  const changes = [
    { title: "Yangi", names: named("new") },
    { title: "O'zgargan", names: named("changed") },
    {
      title: "Ilovadan olinadi",
      names: [...named("removed"), ...list.removed],
    },
  ].filter(({ names }) => names.length > 0)
  const incomplete = list.lessons.filter(
    ({ hidden, missing }) => !hidden && missing.length > 0
  )
  const hasChanges = changes.length > 0 || list.reordered

  function submit(event: FormEvent) {
    event.preventDefault()
    publish.mutate()
  }

  return (
    <Card>
      <CardHeader className="flex flex-wrap items-center justify-between gap-3">
        <CardTitle>
          <h2>Ilovada: {list.version}-nashr</h2>
        </CardTitle>
        <History current={list.version} />
      </CardHeader>
      <CardContent className="grid gap-4">
        {!hasChanges && (
          <p className="text-muted-foreground">
            Qoralama ilovadagi darslar bilan bir xil.
          </p>
        )}
        {hasChanges && (
          <>
            <ul className="grid gap-1">
              {changes.map(({ title, names }) => (
                <li key={title}>
                  <span className="font-medium">{title}:</span>{" "}
                  {names.join(", ")}
                </li>
              ))}
              {list.reordered && <li>Darslarning tartibi almashgan</li>}
            </ul>
            {incomplete.length > 0 ? (
              <div role="status">
                <p className="font-medium text-destructive">
                  Chop etishdan oldin to'ldiring yoki yashirib qo'ying:
                </p>
                <ul className="list-inside list-disc">
                  {incomplete.map(({ id, lesson, missing }) => (
                    <li key={id}>
                      {lessonName(lesson)}: {missing[0]}
                      {missing.length > 1 &&
                        ` va yana ${missing.length - 1} ta`}
                    </li>
                  ))}
                </ul>
              </div>
            ) : (
              <form
                className="flex flex-wrap items-end gap-3"
                onSubmit={submit}
              >
                <div className="grid min-w-0 flex-1 basis-64 gap-2">
                  <Label htmlFor="note">Nima o'zgardi (shart emas)</Label>
                  <Input
                    id="note"
                    maxLength={200}
                    value={note}
                    onChange={(event) => setNote(event.target.value)}
                  />
                </div>
                <Button type="submit" disabled={publish.isPending}>
                  {publish.isPending ? "Chop etilmoqda…" : "Chop etish"}
                </Button>
              </form>
            )}
          </>
        )}
      </CardContent>
    </Card>
  )
}

function useRefresh() {
  const client = useQueryClient()
  return () =>
    Promise.all(
      ["lessons", "releases", "audit"].map((name) =>
        client.invalidateQueries({ queryKey: [name] })
      )
    )
}

function History({ current }: { current: number }) {
  const [open, setOpen] = useState(false)
  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger asChild>
        <Button size="sm" variant="outline">
          Eski nashrlar
        </Button>
      </DialogTrigger>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>Nashrlar</DialogTitle>
          <DialogDescription>
            Qaytarilgan nashr ilovaga yangi raqam bilan chiqadi. Qoralama
            o'zgarmaydi.
          </DialogDescription>
        </DialogHeader>
        <HistoryList current={current} onRestored={() => setOpen(false)} />
      </DialogContent>
    </Dialog>
  )
}

function HistoryList(props: { current: number; onRestored: () => void }) {
  const refresh = useRefresh()
  const releases = useQuery({
    queryKey: ["releases"],
    queryFn: api.lessonReleases,
  })
  const restore = useMutation({
    mutationFn: api.restoreLessons,
    onSuccess: async (_, version) => {
      toast.success(`${version}-nashr qaytarildi`)
      props.onRestored()
      await refresh()
    },
  })
  return (
    <Loaded query={releases}>
      {(releases) => (
        <ul className="max-h-96 divide-y overflow-y-auto">
          {releases.map(({ version, note, created_at }) => (
            <li
              key={version}
              className="flex items-center justify-between gap-3 py-3"
            >
              <div className="min-w-0">
                <p className="font-medium break-words">
                  {version}-nashr{note && `: ${note}`}
                </p>
                <p className="text-sm text-muted-foreground">
                  {formatTime(created_at)}
                </p>
              </div>
              {version === props.current ? (
                <span className="text-sm text-muted-foreground">Ilovada</span>
              ) : (
                <Confirm
                  trigger={
                    <Button
                      size="sm"
                      variant="outline"
                      disabled={restore.isPending}
                    >
                      Qaytarish
                    </Button>
                  }
                  title={`${version}-nashr qaytarilsinmi?`}
                  description="Hamma foydalanuvchida shu nashrdagi darslar bo'ladi."
                  action="Qaytarish"
                  onConfirm={() => restore.mutate(version)}
                />
              )}
            </li>
          ))}
        </ul>
      )}
    </Loaded>
  )
}
