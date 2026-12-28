import { useMutation, useQueryClient } from "@tanstack/react-query"
import { type FormEvent, useState } from "react"
import { toast } from "sonner"

import { Confirm } from "@/components/confirm"
import { LanguageTabs } from "@/components/language-tabs"
import { Button } from "@/components/ui/button"
import { Card, CardContent } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs"
import { Textarea } from "@/components/ui/textarea"
import { UnsavedGuard } from "@/components/unsaved-guard"
import {
  type AppConfig,
  type Language,
  type Platform,
  type Release,
  api,
  platformNames,
  platforms,
} from "@/lib/api"

type Props = { versions: AppConfig["versions"] }

/** Do'kondagi versiyalar va "yangilang" xabari. */
export function Versions({ versions }: Props) {
  // Yorliq almashganda ham saqlanib turadi.
  const [drafts, setDrafts] = useState<Partial<Record<Platform, Release>>>({})
  return (
    <section className="grid gap-3">
      <div>
        <h2 className="font-bold">Versiyalar</h2>
        <p className="text-sm text-muted-foreground">
          Yangi versiya do'konda chiqqandan keyin yozing. Raqami: GitHub
          Actions'dagi yig'ish raqami.
        </p>
      </div>
      <Card>
        <CardContent>
          <Tabs defaultValue="android">
            <TabsList className="w-full">
              {platforms.map((platform) => (
                <TabsTrigger key={platform} value={platform}>
                  {platformNames[platform]}
                </TabsTrigger>
              ))}
            </TabsList>
            {versions.map(({ platform, ...release }) => (
              <TabsContent key={platform} value={platform} className="pt-2">
                <VersionForm
                  platform={platform}
                  saved={release}
                  draft={drafts[platform]}
                  onChange={(draft) =>
                    setDrafts((old) => ({ ...old, [platform]: draft }))
                  }
                />
              </TabsContent>
            ))}
          </Tabs>
          <UnsavedGuard when={Object.values(drafts).some(Boolean)} />
        </CardContent>
      </Card>
    </section>
  )
}

function VersionForm({
  platform,
  saved,
  draft,
  onChange,
}: {
  platform: Platform
  saved: Release
  /** Saqlanmagan o'zgarish. */
  draft: Release | undefined
  onChange: (draft: Release | undefined) => void
}) {
  const [language, setLanguage] = useState<Language>("uz")
  const [asking, setAsking] = useState(false)
  const client = useQueryClient()
  const release = draft ?? saved
  const save = useMutation({
    mutationFn: () => api.setVersion(platform, release),
    onSuccess: async () => {
      toast.success("Saqlandi")
      void client.invalidateQueries({ queryKey: ["audit"] })
      await client.invalidateQueries({ queryKey: ["config"] })
      onChange(undefined)
    },
  })
  const change = (part: Partial<Release>) => onChange({ ...release, ...part })

  function submit(event: FormEvent) {
    event.preventDefault()
    // Eski versiyalarni to'xtatib qo'yish bexosdan bo'lmasin.
    if (release.minimum > saved.minimum) setAsking(true)
    else save.mutate()
  }

  return (
    <form className="grid gap-4" onSubmit={submit}>
      <div className="grid gap-4 sm:grid-cols-2">
        <div className="grid content-start gap-2">
          <Label htmlFor={`latest-${platform}`}>Oxirgi versiya</Label>
          <Input
            id={`latest-${platform}`}
            type="number"
            min={0}
            required
            value={release.latest}
            onChange={(event) =>
              change({ latest: event.target.valueAsNumber || 0 })
            }
          />
          <p className="text-sm text-muted-foreground">
            Bundan eskilariga "yangi versiya bor" deb chiqadi, yopsa bo'ladi.
          </p>
        </div>
        <div className="grid content-start gap-2">
          <Label htmlFor={`minimum-${platform}`}>Eng past versiya</Label>
          <Input
            id={`minimum-${platform}`}
            type="number"
            min={0}
            max={release.latest}
            required
            value={release.minimum}
            onChange={(event) =>
              change({ minimum: event.target.valueAsNumber || 0 })
            }
          />
          <p className="text-sm text-muted-foreground">
            Bundan eskilari yangilanmaguncha ishlamaydi. Odatda 0.
          </p>
        </div>
      </div>
      <div className="grid gap-2">
        <Label htmlFor={`url-${platform}`}>Yangilash havolasi</Label>
        <Input
          id={`url-${platform}`}
          type="url"
          pattern="https://.*"
          title="https:// bilan boshlansin"
          required
          value={release.url}
          onChange={(event) => change({ url: event.target.value })}
        />
      </div>
      <LanguageTabs
        value={language}
        onChange={setLanguage}
        isDone={(language) => !!release.message[language]?.trim()}
      >
        {(language) => (
          <div className="grid gap-2">
            <Label htmlFor={`message-${platform}-${language}`}>
              Nima yangilandi (shart emas)
            </Label>
            <Textarea
              id={`message-${platform}-${language}`}
              maxLength={500}
              value={release.message[language] ?? ""}
              onChange={(event) =>
                change({
                  message: {
                    ...release.message,
                    [language]: event.target.value,
                  },
                })
              }
            />
          </div>
        )}
      </LanguageTabs>
      <Button
        type="submit"
        size="lg"
        className="justify-self-end"
        disabled={!draft || save.isPending}
      >
        {save.isPending ? "Saqlanmoqda…" : "Saqlash"}
      </Button>
      <Confirm
        open={asking}
        onOpenChange={setAsking}
        title="Eski versiyalar to'xtatilsinmi?"
        description={`${platformNames[platform]}: ${release.minimum} dan eski versiyalarda ilova ochilmaydi, faqat yangilash tugmasi chiqadi. Yangi versiya do'konda borligini tekshiring.`}
        action="To'xtatish"
        destructive
        onConfirm={() => save.mutate()}
      />
    </form>
  )
}
