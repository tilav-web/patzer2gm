import { useEffect, useState } from "react"

import { Dashboard } from "@/components/dashboard"
import { LoginPage } from "@/components/login-page"
import { Button } from "@/components/ui/button"
import { ApiError, api } from "@/lib/api"

type Session = "loading" | "out" | "failed" | { login: string }

export default function App() {
  const [session, setSession] = useState<Session>("loading")
  const [attempt, setAttempt] = useState(0)

  useEffect(() => {
    api
      .me()
      .then(setSession, (error: ApiError) =>
        setSession(error.status === 401 ? "out" : "failed")
      )
  }, [attempt])

  if (session === "loading") return null
  if (session === "failed") {
    return (
      <main className="grid min-h-svh place-content-center justify-items-center gap-4 p-6">
        <p>Serverga ulanib bo'lmadi.</p>
        <Button onClick={() => setAttempt(attempt + 1)}>Qayta urinish</Button>
      </main>
    )
  }
  if (session === "out") return <LoginPage onLogin={setSession} />
  return (
    <Dashboard login={session.login} onSignedOut={() => setSession("out")} />
  )
}
