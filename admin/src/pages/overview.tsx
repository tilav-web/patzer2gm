import { useQuery } from "@tanstack/react-query"
import { Link } from "react-router"

import { Audience } from "@/components/audience"
import { AuditList } from "@/components/audit-list"
import { Page } from "@/components/layout"
import { Empty, Loaded } from "@/components/list"
import { Button } from "@/components/ui/button"
import { api } from "@/lib/api"
import { formatTime } from "@/lib/format"
import { usePosts } from "@/pages/news/use-posts"
import { useAudit } from "@/pages/journal"

export function OverviewPage() {
  const stats = useQuery({ queryKey: ["stats"], queryFn: api.stats })
  const posts = usePosts()
  const audit = useAudit()
  return (
    <Page title="Umumiy">
      <section className="grid gap-3">
        <h2 className="font-bold">Bildirishnoma oladigan qurilmalar</h2>
        <Loaded query={stats}>
          {(stats) => (
            <>
              <Audience stats={stats} />
              <div className="flex flex-wrap gap-2">
                <Button asChild variant="outline">
                  <Link to="/crashes">
                    Ochiq xatoliklar: {stats.open_crashes}
                  </Link>
                </Button>
                <Button asChild variant="outline">
                  <Link to="/feedback">
                    Yangi fikrlar: {stats.new_feedback}
                  </Link>
                </Button>
              </div>
            </>
          )}
        </Loaded>
      </section>
      <div className="grid items-start gap-6 lg:grid-cols-2">
        <Section title="Oxirgi postlar" to="/news">
          <Loaded query={posts}>
            {(posts) =>
              posts.length === 0 ? (
                <Empty>Hali post yo'q.</Empty>
              ) : (
                <ul className="divide-y rounded-xl border bg-card">
                  {posts.slice(0, 5).map((post) => (
                    <li key={post.id} className="p-3">
                      <p className="truncate font-medium">
                        {post.texts.uz.title}
                      </p>
                      <p className="text-sm text-muted-foreground">
                        {formatTime(post.created_at)}, {post.delivered} ta
                        yetkazildi
                      </p>
                    </li>
                  ))}
                </ul>
              )
            }
          </Loaded>
        </Section>
        <Section title="Oxirgi o'zgarishlar" to="/journal">
          <Loaded query={audit}>
            {(entries) => <AuditList entries={entries.slice(0, 5)} />}
          </Loaded>
        </Section>
      </div>
    </Page>
  )
}

function Section(props: {
  title: string
  to: string
  children: React.ReactNode
}) {
  return (
    <section className="grid min-w-0 gap-3">
      <div className="flex items-center justify-between">
        <h2 className="font-bold">{props.title}</h2>
        <Button asChild variant="ghost" size="sm">
          <Link to={props.to}>Hammasi</Link>
        </Button>
      </div>
      {props.children}
    </section>
  )
}
