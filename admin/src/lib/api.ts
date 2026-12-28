/** Serverga so'rovlar. Kirish cookie'sini brauzer o'zi qo'shadi. */

export const languages = ["uz", "ru", "en"] as const
export type Language = (typeof languages)[number]

export const languageNames: Record<Language, string> = {
  uz: "O'zbekcha",
  ru: "Ruscha",
  en: "Inglizcha",
}

export const platforms = ["android", "ios", "windows"] as const
export type Platform = (typeof platforms)[number]

export const platformNames: Record<Platform, string> = {
  android: "Android",
  ios: "iPhone",
  windows: "Windows",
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

/** Kutubxonadagi rasm. */
export type Media = {
  id: number
  name: string
  size: number | null
  created_at: number
  /** Nechta postda turibdi. */
  used: number
}

export type AuditEntry = {
  id: number
  at: number
  login: string
  action: string
  details: {
    title?: string
    browser?: string
    platform?: Platform
    feature?: string
    enabled?: boolean
    min_build?: number
    percent?: number
    latest?: number
    minimum?: number
  }
}

/** Funksiya bitta platformada kimlarda ishlashi. */
export type Rule = { enabled: boolean; min_build: number; percent: number }
export type Feature = Rule & { key: string; platform: Platform }

/** Raqamlar: GitHub Actions'dagi yig'ish raqami. */
export type Release = {
  latest: number
  minimum: number
  url: string
  message: Partial<Record<Language, string>>
}
export type AppConfig = {
  features: Feature[]
  versions: (Release & { platform: Platform })[]
}

export type Session = {
  id: number
  created_at: number
  seen_at: number
  browser: string
  /** Shu brauzerniki. */
  current: boolean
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

function send<T>(method: string, path: string, body: unknown) {
  return request<T>(path, {
    method,
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  })
}

const remove = (path: string) => request<null>(path, { method: "DELETE" })
/** Ro'yxatning keyingi sahifasi shu raqamdan oldingilaridan boshlanadi. */
const before = (id: number | null) => (id ? `?before=${id}` : "")

export const api = {
  me: () => request<{ login: string }>("/me"),
  login: (login: string, password: string) =>
    send<{ login: string }>("POST", "/login", { login, password }),
  logout: () => request<null>("/logout", { method: "POST" }),
  changePassword: (current: string, next: string) =>
    send<null>("PUT", "/password", { current, new: next }),
  sessions: () => request<Session[]>("/sessions"),
  closeSession: (id: number) => remove(`/sessions/${id}`),

  stats: () => request<Stats>("/stats"),
  posts: (last: number | null) => request<Post[]>(`/posts${before(last)}`),
  createPost: (texts: PostTexts, image: string | null) =>
    send<{ id: number }>("POST", "/posts", { texts, image }),
  deletePost: (id: number) => remove(`/posts/${id}`),

  media: (last: number | null) => request<Media[]>(`/media${before(last)}`),
  uploadMedia: (image: Blob) =>
    request<{ name: string }>("/media", { method: "POST", body: image }),
  deleteMedia: (id: number) => remove(`/media/${id}`),

  config: () => request<AppConfig>("/config"),
  setFeature: ({ key, platform, ...rule }: Feature) =>
    send<null>("PUT", `/features/${key}/${platform}`, rule),
  setVersion: (platform: Platform, release: Release) =>
    send<null>("PUT", `/versions/${platform}`, release),

  audit: (last: number | null) =>
    request<AuditEntry[]>(`/audit${before(last)}`),
}

export const imageUrl = (name: string) => `/images/${name}`
