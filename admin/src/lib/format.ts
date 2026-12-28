/** Server vaqtni unix soniyada beradi. "27.12.2026, 19:05" */
export function formatTime(seconds: number) {
  return new Date(seconds * 1000).toLocaleString("ru-RU", {
    dateStyle: "short",
    timeStyle: "short",
  })
}

/** "2026-12-28" -> "28.12.2026" */
export const formatDay = (day: string) => day.split("-").reverse().join(".")

export function formatSize(bytes: number) {
  return bytes < 1024 * 1024
    ? `${Math.ceil(bytes / 1024)} KB`
    : `${(bytes / 1024 / 1024).toFixed(1)} MB`
}

/** "Chrome, Windows". Tanilmasa, brauzer yuborgan matnning o'zi. */
export function browserName(agent: string) {
  // Tartibi muhim: Edge va Opera o'zini Chrome deb ham ataydi.
  const browser = [
    ["Edg", "Edge"],
    ["OPR", "Opera"],
    ["Firefox", "Firefox"],
    ["Chrome", "Chrome"],
    ["Safari", "Safari"],
  ].find(([mark]) => agent.includes(mark))?.[1]
  const system = [
    ["Android", "Android"],
    ["iPhone", "iPhone"],
    ["iPad", "iPad"],
    ["Windows", "Windows"],
    ["Mac OS", "Mac"],
    ["Linux", "Linux"],
  ].find(([mark]) => agent.includes(mark))?.[1]
  return (
    [browser, system].filter(Boolean).join(", ") || agent || "Noma'lum brauzer"
  )
}
