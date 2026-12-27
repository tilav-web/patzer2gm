/** Serverga so'rovlar. Kirish cookie'sini brauzer o'zi qo'shadi. */

export const languages = ["uz", "ru", "en"] as const
export type Language = (typeof languages)[number]

export const languageNames: Record<Language, string> = {
  uz: "O'zbekcha",
  ru: "Ruscha",
  en: "Inglizcha",
}

export type PostText = { title: string; text: string }
/** O'zbekchasi doim bor, qolgani ixtiyoriy. */
export type PostTexts = { uz: PostText } & Partial<Record<Language, PostText>>

export type Post = {
  id: number
  created_at: number
  image: string | null
  texts: PostTexts
  delivered: number
  failed: number
  finished: boolean
}

export type Stats = {
  ios: number
  android: number
  windows: number
  ios_ready: boolean
  android_ready: boolean
}

export class ApiError extends Error {
  status: number

  constructor(status: number, message: string) {
    super(message)
    this.status = status
  }
}

async function request<T>(path: string, options?: RequestInit): Promise<T> {
  let response: Response
  try {
    response = await fetch(`/api/admin${path}`, options)
  } catch {
    throw new ApiError(0, "Serverga ulanib bo'lmadi")
  }
  const body = await response.json().catch(() => null)
  if (!response.ok) {
    throw new ApiError(response.status, body?.error ?? "Serverda xato")
  }
  return body
}

export const api = {
  me: () => request<{ login: string }>("/me"),
  login: (login: string, password: string) =>
    request<{ login: string }>("/login", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ login, password }),
    }),
  logout: () => request<null>("/logout", { method: "POST" }),
  stats: () => request<Stats>("/stats"),
  posts: (before?: number) =>
    request<Post[]>(before ? `/posts?before=${before}` : "/posts"),
  createPost: (texts: Record<Language, PostText>, image: Blob | null) => {
    const form = new FormData()
    form.set("texts", JSON.stringify(texts))
    if (image) form.set("image", image)
    return request<{ id: number }>("/posts", { method: "POST", body: form })
  },
  deletePost: (id: number) =>
    request<null>(`/posts/${id}`, { method: "DELETE" }),
}

/** Bir sahifada nechta post keladi (serverdagi FEED_SIZE bilan bir xil). */
export const pageSize = 30
