import { useMutation, useQueryClient } from "@tanstack/react-query"
import { ImagePlus, Send, X } from "lucide-react"
import { useState } from "react"
import { toast } from "sonner"

import { Confirm } from "@/components/confirm"
import { LanguageTabs } from "@/components/language-tabs"
import { Logo } from "@/components/logo"
import { MediaPicker } from "@/components/media"
import { Button } from "@/components/ui/button"
import { Card, CardContent } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Textarea } from "@/components/ui/textarea"
import { UnsavedGuard } from "@/components/unsaved-guard"
import {
  type Language,
  type PostText,
  type Stats,
  api,
  imageUrl,
  languageNames,
  languages,
} from "@/lib/api"

type Texts = Record<Language, PostText>

const emptyText: PostText = { title: "", text: "" }
const emptyTexts: Texts = { uz: emptyText, ru: emptyText, en: emptyText }

const isEmpty = ({ title, text }: PostText) => !title.trim() && !text.trim()
const isFull = ({ title, text }: PostText) => !!title.trim() && !!text.trim()

/** Yangi post yozish. */
export function Composer({ stats }: { stats: Stats | undefined }) {
  const [texts, setTexts] = useState(emptyTexts)
  const [language, setLanguage] = useState<Language>("uz")
  /** Kutubxonadagi rasm nomi. */
  const [image, setImage] = useState<string | null>(null)
  const [asking, setAsking] = useState(false)
  const client = useQueryClient()
  const send = useMutation({
    mutationFn: () => api.createPost(texts, image),
    onSuccess: () => {
      setTexts(emptyTexts)
      setImage(null)
      setLanguage("uz")
      toast.success("Post chiqdi")
      return client.invalidateQueries()
    },
  })

  const change = (part: Partial<PostText>) =>
    setTexts({ ...texts, [language]: { ...texts[language], ...part } })

  /** Chala qolgan til bo'lsa, o'shani ochib beradi. */
  function check() {
    const unfinished = languages.find((language) =>
      language === "uz"
        ? !isFull(texts.uz)
        : !isFull(texts[language]) && !isEmpty(texts[language])
    )
    if (!unfinished) return setAsking(true)
    setLanguage(unfinished)
    toast.error(`${languageNames[unfinished]} sarlavha va matnni to'liq yozing`)
  }

  const phones = (stats?.ios ?? 0) + (stats?.android ?? 0)
  const missing = languages.filter((language) => isEmpty(texts[language]))
  const shown = isEmpty(texts[language]) ? texts.uz : texts[language]

  return (
    <Card>
      <CardContent>
        <form
          className="grid gap-4"
          onSubmit={(event) => {
            event.preventDefault()
            check()
          }}
        >
          <h2 className="font-bold">Yangi post</h2>
          <LanguageTabs
            value={language}
            onChange={setLanguage}
            isDone={(language) => isFull(texts[language])}
          >
            {(language) => (
              <>
                <div className="grid gap-2">
                  <Label htmlFor={`title-${language}`}>Sarlavha</Label>
                  <Input
                    id={`title-${language}`}
                    maxLength={100}
                    value={texts[language].title}
                    onChange={(event) => change({ title: event.target.value })}
                  />
                </div>
                <div className="grid gap-2">
                  <Label htmlFor={`text-${language}`}>Matn</Label>
                  <Textarea
                    id={`text-${language}`}
                    className="max-h-80 min-h-32"
                    maxLength={4000}
                    value={texts[language].text}
                    onChange={(event) => change({ text: event.target.value })}
                  />
                </div>
                {language !== "uz" && isEmpty(texts[language]) && (
                  <p className="text-sm text-muted-foreground">
                    Bo'sh qolsa, bu tildagilarga o'zbekchasi boradi.
                  </p>
                )}
              </>
            )}
          </LanguageTabs>

          {image && (
            <div className="relative">
              <img
                src={imageUrl(image)}
                alt="Tanlangan rasm"
                className="max-h-56 w-full rounded-lg object-cover"
              />
              <Button
                type="button"
                size="icon"
                variant="secondary"
                className="absolute top-2 right-2"
                aria-label="Rasmni olib tashlash"
                onClick={() => setImage(null)}
              >
                <X />
              </Button>
            </div>
          )}

          {!isEmpty(shown) && (
            <div className="grid gap-2">
              <p className="text-sm text-muted-foreground">Telefonda</p>
              <div className="flex items-start gap-3 rounded-2xl bg-muted p-3">
                <Logo className="size-9" />
                <div className="min-w-0 text-sm">
                  <p className="truncate font-semibold">{shown.title}</p>
                  <p className="line-clamp-3 break-words">{shown.text}</p>
                </div>
              </div>
            </div>
          )}

          <div className="flex justify-between gap-2">
            <MediaPicker
              onPick={setImage}
              trigger={
                <Button type="button" size="lg" variant="outline">
                  <ImagePlus /> Rasm
                </Button>
              }
            />
            <Button type="submit" size="lg" disabled={send.isPending}>
              <Send /> {send.isPending ? "Yuborilmoqda…" : "Yuborish"}
            </Button>
          </div>
        </form>

        <Confirm
          open={asking}
          onOpenChange={setAsking}
          title="Hammaga yuborilsinmi?"
          description={
            <>
              Bildirishnoma {phones} ta telefonga boradi. Yetib borganini
              qaytarib bo'lmaydi.
              {missing.length > 0 &&
                ` ${missing
                  .map((language) => languageNames[language])
                  .join(" va ")} matn yo'q, o'rniga o'zbekchasi boradi.`}
            </>
          }
          action="Yuborish"
          onConfirm={() => send.mutate()}
        />
        <UnsavedGuard when={image !== null || missing.length < 3} />
      </CardContent>
    </Card>
  )
}
