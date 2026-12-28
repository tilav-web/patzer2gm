import { useMutation, useQueryClient } from "@tanstack/react-query"
import { Trash2 } from "lucide-react"
import { toast } from "sonner"

import { Confirm } from "@/components/confirm"
import { Page } from "@/components/layout"
import { Empty, Loaded, MoreButton } from "@/components/list"
import { UploadButton, useMedia } from "@/components/media"
import { Button } from "@/components/ui/button"
import { api, imageUrl } from "@/lib/api"
import { formatSize, formatTime } from "@/lib/format"

export function MediaPage() {
  const media = useMedia()
  const client = useQueryClient()
  const remove = useMutation({
    mutationFn: api.deleteMedia,
    onSuccess: () => {
      toast.success("Rasm o'chirildi")
      void client.invalidateQueries({ queryKey: ["audit"] })
      return client.invalidateQueries({ queryKey: ["media"] })
    },
  })
  return (
    <Page title="Rasmlar" action={<UploadButton />}>
      <Loaded query={media}>
        {(items) =>
          items.length === 0 ? (
            <Empty>Hali rasm yo'q.</Empty>
          ) : (
            <ul className="grid grid-cols-2 gap-4 sm:grid-cols-3 lg:grid-cols-4">
              {items.map((item) => (
                <li
                  key={item.id}
                  className="overflow-hidden rounded-xl border bg-card"
                >
                  <a href={imageUrl(item.name)} target="_blank">
                    <img
                      src={imageUrl(item.name)}
                      alt={`Rasm, ${formatTime(item.created_at)}`}
                      loading="lazy"
                      className="aspect-video w-full object-cover"
                    />
                  </a>
                  <div className="flex items-center gap-2 p-2 pl-3 text-sm text-muted-foreground">
                    <div className="min-w-0 flex-1">
                      <p>{formatTime(item.created_at)}</p>
                      <p>
                        {item.size !== null && `${formatSize(item.size)}, `}
                        {item.used > 0
                          ? `${item.used} ta postda`
                          : "ishlatilmagan"}
                      </p>
                    </div>
                    {/* Ishlatilayotganini server ham o'chirtirmaydi. */}
                    {item.used === 0 && (
                      <Confirm
                        trigger={
                          <Button
                            size="icon"
                            variant="ghost"
                            aria-label="O'chirish"
                          >
                            <Trash2 />
                          </Button>
                        }
                        title="Rasm o'chirilsinmi?"
                        description="Uni qaytarib bo'lmaydi."
                        action="O'chirish"
                        destructive
                        onConfirm={() => remove.mutate(item.id)}
                      />
                    )}
                  </div>
                </li>
              ))}
            </ul>
          )
        }
      </Loaded>
      <MoreButton query={media} />
    </Page>
  )
}
