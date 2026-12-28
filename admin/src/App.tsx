import { useQuery } from "@tanstack/react-query"
import { Navigate, RouterProvider, createBrowserRouter } from "react-router"

import { Layout } from "@/components/layout"
import { LoginPage } from "@/components/login-page"
import { Button } from "@/components/ui/button"
import { sessionQuery } from "@/lib/query"
import { AppPage } from "@/pages/app"
import { CrashesPage } from "@/pages/crashes"
import { FeedbackPage } from "@/pages/feedback"
import { JournalPage } from "@/pages/journal"
import { LessonsPage } from "@/pages/lessons"
import { LessonPage } from "@/pages/lessons/editor"
import { MediaPage } from "@/pages/media"
import { NewsPage } from "@/pages/news"
import { OverviewPage } from "@/pages/overview"
import { PuzzlesPage } from "@/pages/puzzles"
import { PuzzlePage } from "@/pages/puzzles/editor"
import { SettingsPage } from "@/pages/settings"
import { StatisticsPage } from "@/pages/statistics"

const router = createBrowserRouter([
  {
    Component: Root,
    children: [
      { index: true, Component: OverviewPage },
      { path: "news", Component: NewsPage },
      { path: "app", Component: AppPage },
      { path: "statistics", Component: StatisticsPage },
      { path: "crashes", Component: CrashesPage },
      { path: "feedback", Component: FeedbackPage },
      { path: "lessons", Component: LessonsPage },
      { path: "lessons/:id", Component: LessonPage },
      { path: "puzzles", Component: PuzzlesPage },
      { path: "puzzles/:id", Component: PuzzlePage },
      { path: "media", Component: MediaPage },
      { path: "journal", Component: JournalPage },
      { path: "settings", Component: SettingsPage },
      { path: "*", element: <Navigate to="/" replace /> },
    ],
  },
])

export default function App() {
  return <RouterProvider router={router} />
}

/** Kirmagan odamga har qanday manzilda kirish sahifasi ko'rinadi. */
function Root() {
  const session = useQuery(sessionQuery)
  if (session.data) return <Layout login={session.data.login} />
  if (session.data === null) return <LoginPage />
  if (session.isPending) return null
  return (
    <main className="grid min-h-svh place-content-center justify-items-center gap-4 p-6">
      <p>{session.error?.message}</p>
      <Button onClick={() => void session.refetch()}>Qayta urinish</Button>
    </main>
  )
}
