import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { Shuffle } from "lucide-react"
import { Link } from "react-router"

import { Loaded } from "@/components/list"
import { Button } from "@/components/ui/button"
import { api } from "@/lib/api"
import { formatDay } from "@/lib/format"
import { describeThemes } from "@/lib/puzzles"

/** Kun taqvimi: bugundan boshlab. */
export function Daily() {
  const client = useQueryClient()
  const days = useQuery({ queryKey: ["daily"], queryFn: api.daily })
  const shuffle = useMutation({
    mutationFn: (day: string) => api.setDaily(day, null),
    onSuccess: () => {
      void client.invalidateQueries({ queryKey: ["audit"] })
      return client.invalidateQueries({ queryKey: ["daily"] })
    },
  })
  return (
    <section className="grid gap-3">
      <div>
        <h2 className="font-bold">Kun boshqotirmasi</h2>
        <p className="text-sm text-muted-foreground">
          Server o'zi tanlaydi. O'zingiz tanlash uchun boshqotirmani oching va
          kunini belgilang. Sana server vaqti bo'yicha (UTC).
        </p>
      </div>
      <Loaded query={days}>
        {(days) => (
          <ul className="max-h-80 divide-y overflow-y-auto rounded-xl border bg-card">
            {days.map(({ day, puzzle }, index) => (
              <li key={day} className="flex items-center gap-3 px-4 py-2">
                <span className="w-24 tabular-nums">
                  {index === 0 ? "Bugun" : formatDay(day)}
                </span>
                <Link
                  to={`/puzzles/${puzzle.id}`}
                  className="min-w-0 flex-1 hover:underline"
                >
                  <span className="font-medium">{puzzle.id}</span>,{" "}
                  {puzzle.rating}
                  <span className="block text-sm text-muted-foreground">
                    {describeThemes(puzzle)}
                  </span>
                </Link>
                {index > 0 && (
                  <Button
                    size="icon"
                    variant="ghost"
                    aria-label={`Boshqasini tanlash: ${formatDay(day)}`}
                    title="Boshqasini tanlash"
                    disabled={shuffle.isPending}
                    onClick={() => shuffle.mutate(day)}
                  >
                    <Shuffle />
                  </Button>
                )}
              </li>
            ))}
          </ul>
        )}
      </Loaded>
    </section>
  )
}
