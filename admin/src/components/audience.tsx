import { TriangleAlert } from "lucide-react"

import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert"
import type { Stats } from "@/lib/api"

/** Post nechta qurilmaga borishi. */
export function Audience({ stats }: { stats: Stats }) {
  const missing = [
    !stats.android_ready && "Android",
    !stats.ios_ready && "iPhone",
  ].filter(Boolean)
  return (
    <>
      <dl className="grid grid-cols-3 divide-x rounded-xl border bg-card py-3 text-center">
        {[
          ["iPhone", stats.ios],
          ["Android", stats.android],
          ["Windows", stats.windows],
        ].map(([name, count]) => (
          <div key={name} className="flex flex-col-reverse">
            <dt className="text-sm text-muted-foreground">{name}</dt>
            <dd className="text-2xl font-bold tabular-nums">{count}</dd>
          </div>
        ))}
      </dl>
      {missing.length > 0 && (
        <Alert>
          <TriangleAlert />
          <AlertTitle>{missing.join(" va ")} uchun kalit yo'q</AlertTitle>
          <AlertDescription>
            Bu qurilmalarga bildirishnoma bormaydi, postni faqat ilovada
            o'qishadi. Kalitlar serverdagi .env faylida sozlanadi.
          </AlertDescription>
        </Alert>
      )}
    </>
  )
}
