import { useMutation, useQueryClient } from "@tanstack/react-query"
import { SlidersHorizontal } from "lucide-react"
import { type FormEvent, useState } from "react"
import { toast } from "sonner"

import { Button } from "@/components/ui/button"
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Switch } from "@/components/ui/switch"
import { type Feature, api, platformNames, platforms } from "@/lib/api"
import { featureNames } from "@/lib/features"

/** Funksiyalar: har platformada alohida yoqiladi. */
export function Features({ features }: { features: Feature[] }) {
  const keys = [...new Set(features.map((feature) => feature.key))]
  return (
    <section className="grid gap-3">
      <div>
        <h2 className="font-bold">Funksiyalar</h2>
        <p className="text-sm text-muted-foreground">
          O'zgarish ilova keyingi ochilganda kuchga kiradi. O'chirilgani ilovada
          ko'rinmaydi, foydalanuvchining ma'lumoti joyida qoladi.
        </p>
      </div>
      <ul className="divide-y rounded-xl border bg-card">
        {keys.map((key) => (
          <li
            key={key}
            className="grid gap-3 p-4 md:grid-cols-[minmax(0,1fr)_minmax(0,2fr)] md:items-center"
          >
            <h3 className="font-medium">{featureNames[key] ?? key}</h3>
            <div className="grid gap-2 sm:grid-cols-3">
              {platforms.map((platform) => {
                const feature = features.find(
                  (item) => item.key === key && item.platform === platform
                )
                return feature && <Cell key={platform} feature={feature} />
              })}
            </div>
          </li>
        ))}
      </ul>
    </section>
  )
}

function Cell({ feature }: { feature: Feature }) {
  const client = useQueryClient()
  const [open, setOpen] = useState(false)
  const save = useMutation({
    mutationFn: api.setFeature,
    onSuccess: async () => {
      setOpen(false)
      toast.success("Saqlandi")
      void client.invalidateQueries({ queryKey: ["audit"] })
      await client.invalidateQueries({ queryKey: ["config"] })
    },
  })
  const name = `${featureNames[feature.key] ?? feature.key}, ${platformNames[feature.platform]}`
  const limits = [
    feature.min_build > 0 && `${feature.min_build}-yig'ishdan`,
    feature.percent < 100 && `${feature.percent}%`,
  ].filter(Boolean)

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const data = new FormData(event.currentTarget)
    save.mutate({
      ...feature,
      min_build: Number(data.get("min_build")),
      percent: Number(data.get("percent")),
    })
  }

  return (
    <div className="flex items-center gap-2">
      <Switch
        aria-label={name}
        // Server javob berguncha yangi holati ko'rinib tursin.
        checked={save.isPending ? save.variables.enabled : feature.enabled}
        disabled={save.isPending}
        onCheckedChange={(enabled) => save.mutate({ ...feature, enabled })}
      />
      <div className="min-w-0 flex-1 text-sm">
        <p>{platformNames[feature.platform]}</p>
        {feature.enabled && limits.length > 0 && (
          <p className="text-muted-foreground">{limits.join(", ")}</p>
        )}
      </div>
      <Dialog open={open} onOpenChange={setOpen}>
        <DialogTrigger asChild>
          <Button size="icon" variant="ghost" aria-label={`Cheklash: ${name}`}>
            <SlidersHorizontal />
          </Button>
        </DialogTrigger>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>{name}</DialogTitle>
            <DialogDescription>
              Kimlarda ishlashi. Yoqiq turgandagina ta'sir qiladi.
            </DialogDescription>
          </DialogHeader>
          <form className="grid gap-4" onSubmit={submit}>
            <div className="grid gap-2">
              <Label htmlFor="min_build">Qaysi yig'ishdan boshlab</Label>
              <Input
                id="min_build"
                name="min_build"
                type="number"
                min={0}
                required
                defaultValue={feature.min_build}
                aria-describedby="min_build-hint"
              />
              <p id="min_build-hint" className="text-sm text-muted-foreground">
                Xato tuzatilgan yig'ish raqami. 0: hamma versiyada.
              </p>
            </div>
            <div className="grid gap-2">
              <Label htmlFor="percent">Foydalanuvchilarning foizi</Label>
              <Input
                id="percent"
                name="percent"
                type="number"
                min={0}
                max={100}
                required
                defaultValue={feature.percent}
              />
            </div>
            <Button type="submit" size="lg" disabled={save.isPending}>
              Saqlash
            </Button>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  )
}
