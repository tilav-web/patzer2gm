import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { ChevronDown, ChevronUp } from "lucide-react"
import { useState } from "react"

import { Page } from "@/components/layout"
import { Empty, Loaded } from "@/components/list"
import { Button } from "@/components/ui/button"
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs"
import { type CrashGroup, api, platformNames } from "@/lib/api"
import { formatTime } from "@/lib/format"

export function CrashesPage() {
  const crashes = useQuery({ queryKey: ["crashes"], queryFn: api.crashes })
  return (
    <Page title="Xatoliklar">
      <p className="text-sm text-muted-foreground">
        Statistikaga rozi bo'lganlarning ilovasidan keladi, bir xillari bitta
        qatorda. «Tuzatildi» deyilgani keyingi versiyada qaytsa, o'zi yana
        ochiladi.
      </p>
      <Loaded query={crashes}>
        {(groups) => {
          const open = groups.filter((group) => !group.fixed)
          const fixed = groups.filter((group) => group.fixed)
          return (
            <Tabs defaultValue="open">
              <TabsList>
                <TabsTrigger value="open">Ochiq ({open.length})</TabsTrigger>
                <TabsTrigger value="fixed">
                  Tuzatilgan ({fixed.length})
                </TabsTrigger>
              </TabsList>
              <TabsContent value="open" className="pt-2">
                <Groups groups={open} empty="Ochiq xatolik yo'q." />
              </TabsContent>
              <TabsContent value="fixed" className="pt-2">
                <Groups groups={fixed} empty="Tuzatilgani hali yo'q." />
              </TabsContent>
            </Tabs>
          )
        }}
      </Loaded>
    </Page>
  )
}

function Groups({ groups, empty }: { groups: CrashGroup[]; empty: string }) {
  if (groups.length === 0) return <Empty>{empty}</Empty>
  return (
    <ul className="divide-y rounded-xl border bg-card">
      {groups.map((group) => (
        <Group key={group.id} group={group} />
      ))}
    </ul>
  )
}

function Group({ group }: { group: CrashGroup }) {
  const [open, setOpen] = useState(false)
  const client = useQueryClient()
  const mark = useMutation({
    mutationFn: () => api.markCrash(group.id, !group.fixed),
    onSuccess: () =>
      Promise.all(
        ["crashes", "stats", "audit"].map((name) =>
          client.invalidateQueries({ queryKey: [name] })
        )
      ),
  })
  return (
    <li className="grid gap-3 p-4">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div className="min-w-0 flex-1 basis-64">
          <h2 className="font-medium break-words">{group.title}</h2>
          <p className="text-sm text-muted-foreground">
            {group.count} marta, {group.users} odamda.{" "}
            {group.platforms.map((name) => platformNames[name]).join(", ")}.
            Oxirgisi {formatTime(group.last_at)}, birinchisi{" "}
            {formatTime(group.first_at)}
          </p>
        </div>
        <div className="flex gap-2">
          <Button
            size="sm"
            variant="ghost"
            aria-expanded={open}
            onClick={() => setOpen(!open)}
          >
            {open ? <ChevronUp /> : <ChevronDown />} Tafsiloti
          </Button>
          <Button
            size="sm"
            variant="outline"
            disabled={mark.isPending}
            onClick={() => mark.mutate()}
          >
            {group.fixed ? "Qayta ochish" : "Tuzatildi"}
          </Button>
        </div>
      </div>
      {open && <Reports id={group.id} />}
    </li>
  )
}

function Reports({ id }: { id: number }) {
  const reports = useQuery({
    queryKey: ["crashes", id],
    queryFn: () => api.crashReports(id),
  })
  return (
    <Loaded query={reports}>
      {(reports) => (
        <ul className="grid min-w-0 gap-2">
          {reports.map((report, index) => (
            <li key={report.id}>
              <details open={index === 0} className="rounded-lg bg-muted p-3">
                <summary className="cursor-pointer text-sm">
                  {platformNames[report.platform]}, {report.build}-yig'ish,{" "}
                  {formatTime(report.at)}
                </summary>
                <p className="mt-2 text-sm text-muted-foreground">
                  {report.os}
                </p>
                <pre className="mt-2 max-h-96 overflow-auto text-xs">
                  {report.message}
                  {"\n\n"}
                  {report.stack}
                </pre>
              </details>
            </li>
          ))}
        </ul>
      )}
    </Loaded>
  )
}
