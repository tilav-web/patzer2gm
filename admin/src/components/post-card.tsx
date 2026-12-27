import { CheckCheck, LoaderCircle, Trash2, TriangleAlert } from "lucide-react"
import { useState } from "react"

import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
  AlertDialogTrigger,
} from "@/components/ui/alert-dialog"
import { Button } from "@/components/ui/button"
import { type Language, type Post, languages } from "@/lib/api"

/** "27.12.2026, 19:05" */
function formatTime(seconds: number) {
  return new Date(seconds * 1000).toLocaleString("ru-RU", {
    dateStyle: "short",
    timeStyle: "short",
  })
}

type Props = { post: Post; onDelete: (id: number) => void }

/** Chiqqan post, Telegram kanalidagidek. */
export function PostCard({ post, onDelete }: Props) {
  const [language, setLanguage] = useState<Language>("uz")
  const written = languages.filter((language) => post.texts[language])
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
            <AlertDialog>
              <AlertDialogTrigger asChild>
                <Button size="icon" variant="ghost" aria-label="O'chirish">
                  <Trash2 />
                </Button>
              </AlertDialogTrigger>
              <AlertDialogContent>
                <AlertDialogHeader>
                  <AlertDialogTitle>Post o'chirilsinmi?</AlertDialogTitle>
                  <AlertDialogDescription>
                    Post ilovadan yo'qoladi. Telefonlarga yetib borgan
                    bildirishnomalar qoladi.
                  </AlertDialogDescription>
                </AlertDialogHeader>
                <AlertDialogFooter>
                  <AlertDialogCancel>Bekor qilish</AlertDialogCancel>
                  <AlertDialogAction
                    variant="destructive"
                    onClick={() => onDelete(post.id)}
                  >
                    O'chirish
                  </AlertDialogAction>
                </AlertDialogFooter>
              </AlertDialogContent>
            </AlertDialog>
          </div>
        </footer>
      </div>
    </article>
  )
}
