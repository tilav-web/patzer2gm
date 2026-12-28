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
  /** Statistikaga rozi bo'lganlardan nechtasi ko'rgan va bildirishnomani bosgan. */
  seen: number
  opened: number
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
    /** Nashr raqami va u qaysi eski nashrdan olingani. */
    version?: number
    kind?: ReleaseKind
    day?: string
    from?: number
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
  open_crashes: number
  new_feedback: number
}

export type EventCount = {
  /** server/src/telemetry.rs dagi EventName */
  name: string
  detail: string | null
  count: number
  users: number
  average: number | null
}

export type Statistics = {
  active: { day: number; week: number; month: number }
  daily: { day: string; users: number }[]
  events: EventCount[]
  installs: {
    platform: Platform
    build: number
    language: Language
    users: number
  }[]
  funnel: {
    opened: number
    analysed: number
    exercised: number
    /** Kelganiga 7 kundan oshganlar va ulardan keyin qaytganlari. */
    older: number
    returned: number
  }
}

export type CrashGroup = {
  id: number
  title: string
  count: number
  users: number
  platforms: Platform[]
  first_at: number
  last_at: number
  fixed: boolean
}

export type CrashReport = {
  id: number
  platform: Platform
  build: number
  os: string
  message: string
  stack: string
  at: number
}

export type FeedbackMark = { done: boolean; note: string }
export type Feedback = FeedbackMark & {
  id: number
  at: number
  kind: "problem" | "idea" | "other"
  text: string
  contact: string
  platform: Platform
  build: number
  language: Language
  os: string
}

export type LocalText = Record<Language, string>

export type LessonStep = {
  san: string
  /** Yurishdan keyingi chiziqlar: "e4d5" */
  arrows: string[]
  text: LocalText | null
}

/** Tuzilishi: server/src/lessons.rs */
export type Lesson = { id: string; name: LocalText } & (
  | {
      kind: "opening"
      side: "white" | "black"
      why: LocalText
      plan: LocalText
      careful: LocalText
      moves: LessonStep[]
    }
  | {
      kind: "endgame"
      goal: "mate" | "win" | "draw"
      fen: string
      why: LocalText
      careful: LocalText
      moves: LessonStep[]
    }
  | { kind: "rule"; fen: string; arrows: string[]; text: LocalText }
)

export type LessonDraft = { hidden: boolean; lesson: Lesson }
export type LessonEntry = LessonDraft & {
  id: number
  /** Oxirgi nashrdan farqi. */
  state: "same" | "new" | "changed" | "removed"
  /** Chop etishga nimasi yetishmaydi. */
  missing: string[]
}
export type LessonList = {
  version: number
  lessons: LessonEntry[]
  removed: string[]
  reordered: boolean
}

/** Lichess'ning ochiq bazasidan: server/src/puzzles.rs */
export type Puzzle = {
  id: string
  fen: string
  /** UCI, birinchisi raqibniki. */
  moves: string
  rating: number
  themes: string[]
  hint?: LocalText
  why?: LocalText
}
export type PuzzleEntry = { hidden: boolean; puzzle: Puzzle }
export type PuzzleList = {
  puzzles: PuzzleEntry[]
  total: number
  page_size: number
}
export type PuzzleDraft = {
  hidden: boolean
  hint: LocalText | null
  why: LocalText | null
}
export type PuzzleChanges = {
  version: number
  added: number
  changed: number
  removed: number
}
export type DailyPuzzle = { day: string; puzzle: Puzzle }

export type ReleaseKind = "lessons" | "puzzles"
/** Chop etilgan nusxa. */
export type Published = { version: number; note: string; created_at: number }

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

  statistics: (days: number, platform: Platform | null) =>
    request<Statistics>(
      `/statistics?days=${days}${platform ? `&platform=${platform}` : ""}`
    ),
  crashes: () => request<CrashGroup[]>("/crashes"),
  crashReports: (id: number) => request<CrashReport[]>(`/crashes/${id}`),
  markCrash: (id: number, fixed: boolean) =>
    send<null>("PUT", `/crashes/${id}`, { fixed }),
  feedback: (last: number | null) =>
    request<Feedback[]>(`/feedback${before(last)}`),
  markFeedback: (id: number, mark: FeedbackMark) =>
    send<null>("PUT", `/feedback/${id}`, mark),
  deleteFeedback: (id: number) => remove(`/feedback/${id}`),

  lessons: () => request<LessonList>("/lessons"),
  createLesson: (draft: LessonDraft) =>
    send<{ id: number }>("POST", "/lessons", draft),
  saveLesson: (id: number, { hidden, lesson }: LessonDraft) =>
    send<null>("PUT", `/lessons/${id}`, { hidden, lesson }),
  deleteLesson: (id: number) => remove(`/lessons/${id}`),
  orderLessons: (ids: number[]) => send<null>("PUT", "/lessons/order", ids),

  puzzles: (filter: {
    theme: string
    min?: number
    max?: number
    page: number
  }) => {
    const query = new URLSearchParams({ page: String(filter.page) })
    if (filter.theme) query.set("theme", filter.theme)
    if (filter.min !== undefined) query.set("min", String(filter.min))
    if (filter.max !== undefined) query.set("max", String(filter.max))
    return request<PuzzleList>(`/puzzles?${query}`)
  },
  puzzle: (id: string) =>
    request<PuzzleEntry>(`/puzzles/${encodeURIComponent(id)}`),
  savePuzzle: (id: string, draft: PuzzleDraft) =>
    send<null>("PUT", `/puzzles/${id}`, draft),
  puzzleChanges: () => request<PuzzleChanges>("/puzzles/changes"),
  daily: () => request<DailyPuzzle[]>("/daily"),
  /** `null`: server o'zi boshqasini tanlaydi. */
  setDaily: (day: string, puzzle: string | null) =>
    send<null>("PUT", `/daily/${day}`, { puzzle }),

  publish: (kind: ReleaseKind, note: string) =>
    send<{ version: number }>("POST", `/${kind}/publish`, { note }),
  releases: (kind: ReleaseKind) => request<Published[]>(`/releases/${kind}`),
  restore: (kind: ReleaseKind, version: number) =>
    request<null>(`/releases/${kind}/${version}/restore`, { method: "POST" }),

  audit: (last: number | null) =>
    request<AuditEntry[]>(`/audit${before(last)}`),
}

export const imageUrl = (name: string) => `/images/${name}`
