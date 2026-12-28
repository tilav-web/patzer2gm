import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { type FormEvent, type ReactNode, useState } from "react"
import { toast } from "sonner"

import { Confirm } from "@/components/confirm"
import { Loaded } from "@/components/list"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { type ReleaseKind, api } from "@/lib/api"
import { formatTime } from "@/lib/format"

type Props = {
  kind: ReleaseKind
  /** Ilovadagi nashr. */
  version: number
  /** Undan keyin nima o'zgargani. Bo'lmasa, chop etadigan narsa ham yo'q. */
  changes: ReactNode
  /** Chop etishga nima xalaqit beryapti. */
  problems?: ReactNode
}

/** Chop etish: nima o'zgargani, nima yetishmayotgani va eski nashrlar. */
export function Releases({ kind, version, changes, problems }: Props) {
  const [note, setNote] = useState("")
  const refresh = useRefresh(kind)
  const publish = useMutation({
    mutationFn: () => api.publish(kind, note),
    onSuccess: async ({ version }) => {
      setNote("")
      toast.success(`${version}-nashr chiqdi`)
      await refresh()
    },
  })

  function submit(event: FormEvent) {
    event.preventDefault()
    publish.mutate()
  }

  return (
    <Card>
      <CardHeader className="flex flex-wrap items-center justify-between gap-3">
        <CardTitle>
          <h2>Ilovada: {version}-nashr</h2>
        </CardTitle>
        <History kind={kind} current={version} />
      </CardHeader>
      <CardContent className="grid gap-4">
        {!changes && (
          <p className="text-muted-foreground">
            Qoralama ilovadagi nashr bilan bir xil.
          </p>
        )}
        {changes}
        {changes && problems}
        {changes && !problems && (
          <form className="flex flex-wrap items-end gap-3" onSubmit={submit}>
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
      </CardContent>
    </Card>
  )
}

function useRefresh(kind: ReleaseKind) {
  const client = useQueryClient()
  return () =>
    Promise.all(
      [kind, "releases", "audit"].map((name) =>
        client.invalidateQueries({ queryKey: [name] })
      )
    )
}

function History({ kind, current }: { kind: ReleaseKind; current: number }) {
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
        <HistoryList
          kind={kind}
          current={current}
          onRestored={() => setOpen(false)}
        />
      </DialogContent>
    </Dialog>
  )
}

function HistoryList(props: {
  kind: ReleaseKind
  current: number
  onRestored: () => void
}) {
  const { kind } = props
  const refresh = useRefresh(kind)
  const releases = useQuery({
    queryKey: ["releases", kind],
    queryFn: () => api.releases(kind),
  })
  const restore = useMutation({
    mutationFn: (version: number) => api.restore(kind, version),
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
                  description="Hamma foydalanuvchida shu nashrdagi holat bo'ladi."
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
