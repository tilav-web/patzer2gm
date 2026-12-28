import { useMutation, useQueryClient } from "@tanstack/react-query"
import { ImagePlus } from "lucide-react"
import { type ReactNode, useRef, useState } from "react"

import { Empty, Loaded, MoreButton, useList } from "@/components/list"
import { Button } from "@/components/ui/button"
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog"
import { api, imageUrl } from "@/lib/api"
import { shrinkImage } from "@/lib/image"

/** Serverdagi PAGE_SIZE bilan bir xil: server/src/media.rs */
export const useMedia = () => useList("media", 60, api.media)

/** Rasmni kichraytirib, kutubxonaga qo'shadi. */
export function UploadButton({
  onUploaded,
}: {
  onUploaded?: (name: string) => void
}) {
  const input = useRef<HTMLInputElement>(null)
  const client = useQueryClient()
  const upload = useMutation({
    mutationFn: async (file: File) => api.uploadMedia(await shrinkImage(file)),
    onSuccess: ({ name }) => {
      void client.invalidateQueries({ queryKey: ["media"] })
      onUploaded?.(name)
    },
  })
  return (
    <>
      <input
        ref={input}
        type="file"
        accept="image/*"
        className="hidden"
        aria-label="Rasm fayli"
        onChange={(event) => {
          const file = event.target.files?.[0]
          if (file) upload.mutate(file)
          // Aynan shu faylni qayta tanlash ham ishlasin.
          event.target.value = ""
        }}
      />
      <Button
        type="button"
        disabled={upload.isPending}
        onClick={() => input.current?.click()}
      >
        <ImagePlus /> {upload.isPending ? "Yuklanmoqda…" : "Rasm yuklash"}
      </Button>
    </>
  )
}

/** Kutubxonadan tanlash yoki yangisini yuklash. */
export function MediaPicker({
  trigger,
  onPick,
}: {
  trigger: ReactNode
  onPick: (name: string) => void
}) {
  const [open, setOpen] = useState(false)
  function pick(name: string) {
    onPick(name)
    setOpen(false)
  }
  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger asChild>{trigger}</DialogTrigger>
      <DialogContent className="max-h-[85svh] overflow-y-auto sm:max-w-2xl">
        <DialogHeader>
          <DialogTitle>Rasm tanlash</DialogTitle>
          <DialogDescription>
            Oldin yuklanganini bosing yoki yangisini yuklang.
          </DialogDescription>
        </DialogHeader>
        <UploadButton onUploaded={pick} />
        <Library onPick={pick} />
      </DialogContent>
    </Dialog>
  )
}

/** Alohida: ro'yxat faqat oyna ochilganda so'raladi. */
function Library({ onPick }: { onPick: (name: string) => void }) {
  const media = useMedia()
  return (
    <Loaded query={media}>
      {(items) =>
        items.length === 0 ? (
          <Empty>Hali rasm yo'q.</Empty>
        ) : (
          <>
            <ul className="grid grid-cols-3 gap-2 sm:grid-cols-4">
              {items.map(({ id, name }, index) => (
                <li key={id}>
                  <button
                    type="button"
                    aria-label={`${index + 1}-rasmni tanlash`}
                    className="block w-full overflow-hidden rounded-lg border outline-none hover:border-ring focus-visible:ring-3 focus-visible:ring-ring/50"
                    onClick={() => onPick(name)}
                  >
                    <img
                      src={imageUrl(name)}
                      alt=""
                      loading="lazy"
                      className="aspect-square w-full object-cover"
                    />
                  </button>
                </li>
              ))}
            </ul>
            <MoreButton query={media} />
          </>
        )
      }
    </Loaded>
  )
}
