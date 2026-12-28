import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { useTheme } from "next-themes"
import { type FormEvent, useState } from "react"
import { toast } from "sonner"

import { Confirm } from "@/components/confirm"
import { Page } from "@/components/layout"
import { Loaded } from "@/components/list"
import { Button } from "@/components/ui/button"
import { Card, CardContent } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs"
import { api } from "@/lib/api"
import { browserName, formatTime } from "@/lib/format"

/** Serverdagi MIN_PASSWORD bilan bir xil: server/src/auth.rs */
const minPassword = 12

export function SettingsPage() {
  return (
    <Page title="Sozlamalar">
      <div className="grid items-start gap-6 lg:grid-cols-2">
        <PasswordForm />
        <Sessions />
        <Appearance />
      </div>
    </Page>
  )
}

function PasswordForm() {
  const [error, setError] = useState("")
  const client = useQueryClient()
  const change = useMutation({
    mutationFn: (input: { current: string; next: string }) =>
      api.changePassword(input.current, input.next),
    onSuccess: () => {
      toast.success("Parol almashdi, boshqa joylardan chiqarildi")
      void client.invalidateQueries({ queryKey: ["sessions"] })
      void client.invalidateQueries({ queryKey: ["audit"] })
    },
  })

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const form = event.currentTarget
    const data = new FormData(form)
    const next = String(data.get("next"))
    if (next !== data.get("repeat")) return setError("Parollar bir xil emas")
    setError("")
    change.mutate(
      { current: String(data.get("current")), next },
      { onSuccess: () => form.reset() }
    )
  }

  return (
    <Card>
      <CardContent>
        <form className="grid gap-4" onSubmit={submit}>
          <h2 className="font-bold">Parolni almashtirish</h2>
          <div className="grid gap-2">
            <Label htmlFor="current">Hozirgi parol</Label>
            <Input
              id="current"
              name="current"
              type="password"
              autoComplete="current-password"
              required
            />
          </div>
          <div className="grid gap-2">
            <Label htmlFor="next">Yangi parol</Label>
            <Input
              id="next"
              name="next"
              type="password"
              autoComplete="new-password"
              minLength={minPassword}
              aria-describedby="next-hint"
              required
            />
            <p id="next-hint" className="text-sm text-muted-foreground">
              Kamida {minPassword} belgi.
            </p>
          </div>
          <div className="grid gap-2">
            <Label htmlFor="repeat">Yangi parol, yana bir marta</Label>
            <Input
              id="repeat"
              name="repeat"
              type="password"
              autoComplete="new-password"
              required
            />
          </div>
          {error && (
            <p role="alert" className="text-sm text-destructive">
              {error}
            </p>
          )}
          <Button type="submit" size="lg" disabled={change.isPending}>
            {change.isPending ? "Tekshirilmoqda…" : "Almashtirish"}
          </Button>
        </form>
      </CardContent>
    </Card>
  )
}

function Sessions() {
  const sessions = useQuery({ queryKey: ["sessions"], queryFn: api.sessions })
  const client = useQueryClient()
  const close = useMutation({
    mutationFn: api.closeSession,
    onSuccess: () => {
      toast.success("Sessiya yopildi")
      void client.invalidateQueries({ queryKey: ["audit"] })
      return client.invalidateQueries({ queryKey: ["sessions"] })
    },
  })
  return (
    <Card>
      <CardContent className="grid gap-4">
        <div>
          <h2 className="font-bold">Ochiq sessiyalar</h2>
          <p className="text-sm text-muted-foreground">
            Notanishi bo'lsa, uni yoping va parolni almashtiring.
          </p>
        </div>
        <Loaded query={sessions}>
          {(sessions) => (
            <ul className="divide-y">
              {sessions.map((session) => (
                <li key={session.id} className="flex items-center gap-3 py-3">
                  <div className="min-w-0 flex-1">
                    <p className="truncate font-medium">
                      {browserName(session.browser)}
                    </p>
                    <p className="text-sm text-muted-foreground">
                      {session.current
                        ? "Shu brauzer"
                        : `Oxirgi marta: ${formatTime(session.seen_at)}`}
                      , kirilgan: {formatTime(session.created_at)}
                    </p>
                  </div>
                  {!session.current && (
                    <Confirm
                      trigger={
                        <Button variant="outline" size="sm">
                          Yopish
                        </Button>
                      }
                      title="Sessiya yopilsinmi?"
                      description="U yerda panelga qaytadan kirish kerak bo'ladi."
                      action="Yopish"
                      onConfirm={() => close.mutate(session.id)}
                    />
                  )}
                </li>
              ))}
            </ul>
          )}
        </Loaded>
      </CardContent>
    </Card>
  )
}

function Appearance() {
  const { theme, setTheme } = useTheme()
  return (
    <Card>
      <CardContent className="grid gap-4">
        <h2 className="font-bold">Ko'rinish</h2>
        <Tabs value={theme} onValueChange={setTheme}>
          <TabsList className="w-full">
            <TabsTrigger value="system">Tizimdagidek</TabsTrigger>
            <TabsTrigger value="light">Yorug'</TabsTrigger>
            <TabsTrigger value="dark">Qorong'i</TabsTrigger>
          </TabsList>
        </Tabs>
      </CardContent>
    </Card>
  )
}
