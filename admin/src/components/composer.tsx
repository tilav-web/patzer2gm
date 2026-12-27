import { ImagePlus, Send, X } from "lucide-react"
import { useEffect, useRef, useState } from "react"
import { toast } from "sonner"

import { Logo } from "@/components/logo"
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog"
import { Button } from "@/components/ui/button"
import { Card, CardContent } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs"
import { Textarea } from "@/components/ui/textarea"
import {
  type ApiError,
  type Language,
  type PostText,
  type Stats,
  api,
  languageNames,
  languages,
} from "@/lib/api"
import { shrinkImage } from "@/lib/image"

type Texts = Record<Language, PostText>
type Picture = { blob: Blob; url: string }
type Props = {
  stats: Stats | null
  onSent: () => Promise<void>
  onError: (error: ApiError) => void
}

const emptyText: PostText = { title: "", text: "" }
const emptyTexts: Texts = { uz: emptyText, ru: emptyText, en: emptyText }

const isEmpty = ({ title, text }: PostText) => !title.trim() && !text.trim()
const isFull = ({ title, text }: PostText) => !!title.trim() && !!text.trim()

/** Yangi post yozish. */
export function Composer({ stats, onSent, onError }: Props) {
  const [texts, setTexts] = useState(emptyTexts)
  const [language, setLanguage] = useState<Language>("uz")
  const [picture, setPicture] = useState<Picture | null>(null)
  const [asking, setAsking] = useState(false)
  const [sending, setSending] = useState(false)
  const fileInput = useRef<HTMLInputElement>(null)

  // Eski rasm xotirada qolib ketmasin.
  useEffect(() => {
    if (picture) return () => URL.revokeObjectURL(picture.url)
  }, [picture])

  const change = (part: Partial<PostText>) =>
    setTexts({ ...texts, [language]: { ...texts[language], ...part } })

  async function pick(file: File | undefined) {
    if (!file) return
    try {
      const blob = await shrinkImage(file)
      setPicture({ blob, url: URL.createObjectURL(blob) })
    } catch (error) {
      toast.error((error as Error).message)
    }
  }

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

  async function send() {
    setSending(true)
    try {
      await api.createPost(texts, picture?.blob ?? null)
      setTexts(emptyTexts)
      setPicture(null)
      setLanguage("uz")
      toast.success("Post chiqdi")
      await onSent()
    } catch (error) {
      onError(error as ApiError)
    } finally {
      setSending(false)
    }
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
          <Tabs
            value={language}
            onValueChange={(value) => setLanguage(value as Language)}
          >
            <TabsList className="w-full">
              {languages.map((language) => (
                <TabsTrigger key={language} value={language}>
                  {languageNames[language]}
                  {isFull(texts[language]) && (
                    <span className="size-1.5 rounded-full bg-primary">
                      <span className="sr-only">yozilgan</span>
                    </span>
                  )}
                </TabsTrigger>
              ))}
            </TabsList>
            {languages.map((language) => (
              <TabsContent
                key={language}
                value={language}
                className="grid gap-4 pt-2"
              >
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
              </TabsContent>
            ))}
          </Tabs>

          <input
            ref={fileInput}
            type="file"
            accept="image/*"
            className="hidden"
            onChange={(event) => {
              void pick(event.target.files?.[0])
              // Aynan shu faylni qayta tanlash ham ishlasin.
              event.target.value = ""
            }}
          />
          {picture && (
            <div className="relative">
              <img
                src={picture.url}
                alt="Tanlangan rasm"
                className="max-h-56 w-full rounded-lg object-cover"
              />
              <Button
                type="button"
                size="icon"
                variant="secondary"
                className="absolute top-2 right-2"
                aria-label="Rasmni olib tashlash"
                onClick={() => setPicture(null)}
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
            <Button
              type="button"
              size="lg"
              variant="outline"
              onClick={() => fileInput.current?.click()}
            >
              <ImagePlus /> Rasm
            </Button>
            <Button type="submit" size="lg" disabled={sending}>
              <Send /> {sending ? "Yuborilmoqda…" : "Yuborish"}
            </Button>
          </div>
        </form>

        <AlertDialog open={asking} onOpenChange={setAsking}>
          <AlertDialogContent>
            <AlertDialogHeader>
              <AlertDialogTitle>Hammaga yuborilsinmi?</AlertDialogTitle>
              <AlertDialogDescription>
                Bildirishnoma {phones} ta telefonga boradi. Yetib borganini
                qaytarib bo'lmaydi.
                {missing.length > 0 &&
                  ` ${missing
                    .map((language) => languageNames[language])
                    .join(" va ")} matn yo'q, o'rniga o'zbekchasi boradi.`}
              </AlertDialogDescription>
            </AlertDialogHeader>
            <AlertDialogFooter>
              <AlertDialogCancel>Bekor qilish</AlertDialogCancel>
              <AlertDialogAction onClick={send}>Yuborish</AlertDialogAction>
            </AlertDialogFooter>
          </AlertDialogContent>
        </AlertDialog>
      </CardContent>
    </Card>
  )
}
