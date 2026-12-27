const maxSide = 1280
/** Bundan kattasini server ham, Android bildirishnomasi ham olmaydi. */
const maxBytes = 1024 * 1024

/** Telefondan olingan katta rasmni kichraytirib, JPEG qiladi. */
export async function shrinkImage(file: File): Promise<Blob> {
  const bitmap = await createImageBitmap(file).catch(() => {
    throw new Error("Bu faylni rasm sifatida ochib bo'lmadi")
  })
  const scale = Math.min(1, maxSide / Math.max(bitmap.width, bitmap.height))
  const canvas = document.createElement("canvas")
  canvas.width = Math.round(bitmap.width * scale)
  canvas.height = Math.round(bitmap.height * scale)
  const context = canvas.getContext("2d")!
  // JPEG'da shaffoflik yo'q, busiz u joylar qora chiqadi.
  context.fillStyle = "white"
  context.fillRect(0, 0, canvas.width, canvas.height)
  context.drawImage(bitmap, 0, 0, canvas.width, canvas.height)
  bitmap.close()
  for (const quality of [0.85, 0.7, 0.5]) {
    const blob = await new Promise<Blob | null>((resolve) =>
      canvas.toBlob(resolve, "image/jpeg", quality)
    )
    if (blob && blob.size <= maxBytes) return blob
  }
  throw new Error("Rasm juda katta")
}
