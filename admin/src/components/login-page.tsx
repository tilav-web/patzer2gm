import { useState } from "react"

import { Logo } from "@/components/logo"
import { Button } from "@/components/ui/button"
import { Card, CardContent } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { type ApiError, api } from "@/lib/api"
import { queryClient, sessionQuery } from "@/lib/query"

export function LoginPage() {
  const [error, setError] = useState("")
  const [busy, setBusy] = useState(false)

  async function submit(form: FormData) {
    setBusy(true)
    setError("")
    try {
      queryClient.setQueryData(
        sessionQuery.queryKey,
        await api.login(
          String(form.get("login")).trim(),
          String(form.get("password"))
        )
      )
    } catch (error) {
      setError((error as ApiError).message)
      setBusy(false)
    }
  }

  return (
    <main className="grid min-h-svh place-items-center p-4">
      <Card className="w-full max-w-sm">
        <CardContent>
          <form
            className="grid gap-5"
            onSubmit={(event) => {
              event.preventDefault()
              void submit(new FormData(event.currentTarget))
            }}
          >
            <div className="flex items-center gap-3">
              <Logo className="size-12" />
              <div>
                <h1 className="text-lg font-bold">Patzer2GM</h1>
                <p className="text-sm text-muted-foreground">Admin panel</p>
              </div>
            </div>
            <div className="grid gap-2">
              <Label htmlFor="login">Login</Label>
              <Input
                id="login"
                name="login"
                autoComplete="username"
                autoCapitalize="none"
                autoFocus
                required
              />
            </div>
            <div className="grid gap-2">
              <Label htmlFor="password">Parol</Label>
              <Input
                id="password"
                name="password"
                type="password"
                autoComplete="current-password"
                required
              />
            </div>
            {error && (
              <p role="alert" className="text-sm text-destructive">
                {error}
              </p>
            )}
            <Button type="submit" size="lg" disabled={busy}>
              {busy ? "Tekshirilmoqda…" : "Kirish"}
            </Button>
          </form>
        </CardContent>
      </Card>
    </main>
  )
}
