import { LogOut } from "lucide-react"
import { useCallback, useEffect, useState } from "react"
import { toast } from "sonner"

import { Audience } from "@/components/audience"
import { Composer } from "@/components/composer"
import { Logo } from "@/components/logo"
import { PostCard } from "@/components/post-card"
import { Button } from "@/components/ui/button"
import { type ApiError, type Post, type Stats, api, pageSize } from "@/lib/api"

type Props = { login: string; onSignedOut: () => void }

export function Dashboard({ login, onSignedOut }: Props) {
  const [stats, setStats] = useState<Stats | null>(null)
  const [posts, setPosts] = useState<Post[] | null>(null)
  const [hasMore, setHasMore] = useState(false)

  const showError = useCallback(
    (error: ApiError) => {
      if (error.status === 401) onSignedOut()
      else toast.error(error.message)
    },
    [onSignedOut]
  )

  /** Birinchi sahifani yangilaydi, pastdagi eski postlar joyida qoladi. */
  const refresh = useCallback(async () => {
    try {
      const [stats, latest] = await Promise.all([api.stats(), api.posts()])
      const oldest = latest.at(-1)?.id ?? 0
      setStats(stats)
      setPosts((old) => [
        ...latest,
        ...(latest.length === pageSize ? (old ?? []) : []).filter(
          (post) => post.id < oldest
        ),
      ])
      setHasMore((old) => old || latest.length === pageSize)
    } catch (error) {
      showError(error as ApiError)
    }
  }, [showError])

  useEffect(() => {
    // Natija serverdan kelgach yoziladi, effekt ichida darhol emas.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    void refresh()
  }, [refresh])

  // Yuborilayotgan post bor ekan, soni ko'z oldida o'sib tursin.
  const sending = posts?.some((post) => !post.finished) ?? false
  useEffect(() => {
    if (!sending) return
    const timer = setInterval(() => void refresh(), 1500)
    return () => clearInterval(timer)
  }, [sending, refresh])

  async function loadMore() {
    try {
      const older = await api.posts(posts!.at(-1)!.id)
      setPosts([...posts!, ...older])
      setHasMore(older.length === pageSize)
    } catch (error) {
      showError(error as ApiError)
    }
  }

  async function remove(id: number) {
    try {
      await api.deletePost(id)
      setPosts((old) => old!.filter((post) => post.id !== id))
      toast.success("Post o'chirildi")
    } catch (error) {
      showError(error as ApiError)
    }
  }

  async function logout() {
    try {
      await api.logout()
      onSignedOut()
    } catch (error) {
      showError(error as ApiError)
    }
  }

  return (
    <div className="mx-auto max-w-6xl p-4 md:p-6">
      <header className="mb-6 flex items-center gap-3">
        <Logo className="size-10" />
        <h1 className="flex-1 text-lg font-bold">Patzer2GM</h1>
        <span className="hidden text-sm text-muted-foreground sm:inline">
          {login}
        </span>
        <Button variant="ghost" onClick={logout}>
          <LogOut /> Chiqish
        </Button>
      </header>

      <div className="grid items-start gap-6 lg:grid-cols-[minmax(0,26rem)_minmax(0,1fr)]">
        <div className="grid gap-4 lg:sticky lg:top-6">
          {stats && <Audience stats={stats} />}
          <Composer stats={stats} onSent={refresh} onError={showError} />
        </div>
        <section aria-label="Postlar" className="grid gap-4">
          {posts?.length === 0 && (
            <p className="rounded-xl border border-dashed p-10 text-center text-muted-foreground">
              Hali post yo'q. Birinchisini yozing: u ilova o'rnatilgan hamma
              qurilmaga boradi.
            </p>
          )}
          {posts?.map((post) => (
            <PostCard key={post.id} post={post} onDelete={remove} />
          ))}
          {hasMore && (
            <Button variant="outline" onClick={loadMore}>
              Oldingi postlar
            </Button>
          )}
        </section>
      </div>
    </div>
  )
}
