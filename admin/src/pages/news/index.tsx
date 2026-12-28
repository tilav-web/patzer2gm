import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { toast } from "sonner"

import { Audience } from "@/components/audience"
import { Page } from "@/components/layout"
import { Empty, Loaded, MoreButton } from "@/components/list"
import { api } from "@/lib/api"
import { Composer } from "@/pages/news/composer"
import { PostCard } from "@/pages/news/post-card"
import { usePosts } from "@/pages/news/use-posts"

export function NewsPage() {
  const stats = useQuery({ queryKey: ["stats"], queryFn: api.stats })
  const posts = usePosts()
  const client = useQueryClient()
  const remove = useMutation({
    mutationFn: api.deletePost,
    onSuccess: () => {
      toast.success("Post o'chirildi")
      return client.invalidateQueries()
    },
  })
  return (
    <Page title="Yangiliklar">
      <div className="grid items-start gap-6 xl:grid-cols-[minmax(0,26rem)_minmax(0,1fr)]">
        <div className="grid gap-4">
          {stats.data && <Audience stats={stats.data} />}
          <Composer stats={stats.data} />
        </div>
        <section aria-label="Postlar" className="grid gap-4">
          <p className="text-sm text-muted-foreground">
            Ko'rganlar va bosganlar faqat statistikaga rozi bo'lganlardan
            sanaladi, haqiqiy son bundan ko'p. Post chiqqanidan 90 kun o'tgach
            bu sonlar ko'rsatilmaydi.
          </p>
          <Loaded query={posts}>
            {(posts) =>
              posts.length === 0 ? (
                <Empty>
                  Hali post yo'q. Birinchisini yozing: u ilova o'rnatilgan hamma
                  qurilmaga boradi.
                </Empty>
              ) : (
                posts.map((post) => (
                  <PostCard
                    key={post.id}
                    post={post}
                    onDelete={() => remove.mutate(post.id)}
                  />
                ))
              )
            }
          </Loaded>
          <MoreButton query={posts} />
        </section>
      </div>
    </Page>
  )
}
