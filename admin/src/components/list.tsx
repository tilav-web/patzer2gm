import {
  type UseInfiniteQueryResult,
  type UseQueryResult,
  useInfiniteQuery,
} from "@tanstack/react-query"
import type { ReactNode } from "react"

import { Button } from "@/components/ui/button"
import { Skeleton } from "@/components/ui/skeleton"

/** Sahifalab yuklanadigan ro'yxat. [size]: serverdagi bir sahifa hajmi. */
export function useList<T extends { id: number }>(
  name: string,
  size: number,
  load: (before: number | null) => Promise<T[]>,
  options?: { refetchInterval?: (items: T[]) => number | false }
) {
  return useInfiniteQuery({
    queryKey: [name],
    queryFn: ({ pageParam }) => load(pageParam),
    initialPageParam: null as number | null,
    getNextPageParam: (page) =>
      page.length === size ? page.at(-1)!.id : undefined,
    select: (data) => data.pages.flat(),
    refetchInterval: ({ state }) =>
      options?.refetchInterval?.(state.data?.pages.flat() ?? []) ?? false,
  })
}

/** Ma'lumot kelguncha kutish, kelmasa qayta urinish tugmasi. */
export function Loaded<T>({
  query,
  children,
}: {
  query: UseQueryResult<T> | UseInfiniteQueryResult<T>
  children: (data: T) => ReactNode
}) {
  if (query.data !== undefined) return children(query.data)
  if (query.isError) {
    return (
      <div className="grid justify-items-center gap-3 rounded-xl border border-dashed p-10 text-center">
        <p>{query.error.message}</p>
        <Button variant="outline" onClick={() => void query.refetch()}>
          Qayta urinish
        </Button>
      </div>
    )
  }
  return <Skeleton className="h-32 w-full rounded-xl" />
}

export function MoreButton<T>({ query }: { query: UseInfiniteQueryResult<T> }) {
  if (!query.hasNextPage) return null
  return (
    <Button
      variant="outline"
      disabled={query.isFetchingNextPage}
      onClick={() => void query.fetchNextPage()}
    >
      {query.isFetchingNextPage ? "Yuklanmoqda…" : "Oldingilari"}
    </Button>
  )
}

export function Empty({ children }: { children: ReactNode }) {
  return (
    <p className="rounded-xl border border-dashed p-10 text-center text-muted-foreground">
      {children}
    </p>
  )
}
