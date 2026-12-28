import {
  CheckCheck,
  Eye,
  LoaderCircle,
  MousePointerClick,
  Trash2,
  TriangleAlert,
} from "lucide-react"
import { useState } from "react"

import { Confirm } from "@/components/confirm"
import { Button } from "@/components/ui/button"
import { type Language, type Post, languages } from "@/lib/api"
import { formatTime } from "@/lib/format"

type Props = { post: Post; onDelete: () => void }

/** Chiqqan post, Telegram kanalidagidek. */
export function PostCard({ post, onDelete }: Props) {
  const [language, setLanguage] = useState<Language>("uz")
  const written = languages.filter((language) => post.texts[language])
  // Ko'rilganlari serverda 90 kun saqlanadi, keyin soni noto'g'ri bo'lardi.
  const [isOld] = useState(
    () => Date.now() / 1000 - post.created_at > 90 * 24 * 60 * 60
  )
  const { title, text } = post.texts[language] ?? post.texts.uz

  return (
    <article className="overflow-hidden rounded-2xl rounded-bl-sm border bg-card">
      {post.image && (
        <img
          src={post.image}
          alt=""
          loading="lazy"
          className="max-h-96 w-full object-cover"
        />
      )}
      <div className="grid gap-2 p-4">
        <h3 className="font-bold break-words">{title}</h3>
        <p className="break-words whitespace-pre-wrap">{text}</p>
        <footer className="flex flex-wrap items-center gap-x-4 gap-y-1 text-sm text-muted-foreground">
          <time>{formatTime(post.created_at)}</time>
          {post.finished ? (
            <span className="flex items-center gap-1">
              <CheckCheck className="size-4" /> {post.delivered} ta yetkazildi
            </span>
          ) : (
            <span className="flex items-center gap-1">
              <LoaderCircle className="size-4 animate-spin" /> Yuborilmoqda:{" "}
              {post.delivered + post.failed}
            </span>
          )}
          {post.failed > 0 && (
            <span className="flex items-center gap-1">
              <TriangleAlert className="size-4" /> {post.failed} ta bormadi
            </span>
          )}
          {!isOld && (
            <>
              <span className="flex items-center gap-1">
                <Eye className="size-4" /> {post.seen} kishi ko'rdi
              </span>
              <span className="flex items-center gap-1">
                <MousePointerClick className="size-4" /> {post.opened} kishi
                bildirishnomani bosdi
              </span>
            </>
          )}
          <div className="ml-auto flex items-center">
            {written.length > 1 &&
              written.map((item) => (
                <Button
                  key={item}
                  size="sm"
                  variant={item === language ? "secondary" : "ghost"}
                  aria-pressed={item === language}
                  onClick={() => setLanguage(item)}
                >
                  {item.toUpperCase()}
                </Button>
              ))}
            <Confirm
              trigger={
                <Button size="icon" variant="ghost" aria-label="O'chirish">
                  <Trash2 />
                </Button>
              }
              title="Post o'chirilsinmi?"
              description="Post ilovadan yo'qoladi. Telefonlarga yetib borgan bildirishnomalar qoladi."
              action="O'chirish"
              destructive
              onConfirm={onDelete}
            />
          </div>
        </footer>
      </div>
    </article>
  )
}
