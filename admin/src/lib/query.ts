import { MutationCache, QueryCache, QueryClient } from "@tanstack/react-query"
import { toast } from "sonner"

import { type ApiError, api } from "@/lib/api"

/** Kim kirgan. `null`: hech kim, kirish sahifasi ko'rinadi. */
export const sessionQuery = {
  queryKey: ["me"],
  queryFn: () =>
    api.me().catch((error: ApiError) => {
      if (error.status === 401) return null
      throw error
    }),
}

export const lessonsQuery = { queryKey: ["lessons"], queryFn: api.lessons }

/** Boshqa odam kirsa, oldingisining ma'lumoti ko'rinib qolmasin. */
export function signOut() {
  queryClient.removeQueries({
    predicate: (query) => query.queryKey[0] !== "me",
  })
  queryClient.setQueryData(sessionQuery.queryKey, null)
}

function isSignedOut(error: Error) {
  const expired = (error as ApiError).status === 401
  if (expired) signOut()
  return expired
}

/** Xatolar shu yerda bir joyda ko'rsatiladi, sahifalar takrorlamaydi. */
export const queryClient: QueryClient = new QueryClient({
  queryCache: new QueryCache({
    // Birinchi yuklash xatosini sahifaning o'zi ko'rsatadi: `Loaded`.
    onError: (error, query) => {
      if (!isSignedOut(error) && query.state.data !== undefined)
        toast.error(error.message, { id: "query" })
    },
  }),
  mutationCache: new MutationCache({
    onError: (error) => {
      if (!isSignedOut(error)) toast.error(error.message)
    },
  }),
  defaultOptions: {
    queries: {
      // Server aniq javob bergan bo'lsa (400, 401), qayta so'rash befoyda.
      retry: (count, error) => {
        const { status } = error as ApiError
        return count < 2 && (status === 0 || status >= 500)
      },
    },
  },
})
