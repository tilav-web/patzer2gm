import { type AuditEntry, platformNames } from "@/lib/api"
import { featureNames } from "@/lib/features"
import { browserName } from "@/lib/format"

/** Jurnal yozuvi odam tilida. Turlari: server/src/audit.rs */
export function describe({ action, details }: AuditEntry): string {
  switch (action) {
    case "login":
      return `Panelga kirdi: ${browserName(details.browser ?? "")}`
    case "password_changed":
      return "Parolni almashtirdi"
    case "session_closed":
      return `Sessiyani yopdi: ${browserName(details.browser ?? "")}`
    case "post_created":
      return `Post chiqardi: «${details.title}»`
    case "post_deleted":
      return `Postni o'chirdi: «${details.title}»`
    case "media_deleted":
      return "Rasmni o'chirdi"
    case "feature_changed":
      return `${featureNames[details.feature!] ?? details.feature}, ${platformNames[details.platform!]}: ${describeRule(details)}`
    case "version_changed":
      return `${platformNames[details.platform!]} versiyasi: oxirgisi ${details.latest}, eng pasti ${details.minimum}`
    case "crash_fixed":
      return `Xatolikni tuzatilgan deb belgiladi: «${details.title}»`
    case "crash_reopened":
      return `Xatolikni qayta ochdi: «${details.title}»`
    case "feedback_deleted":
      return "Foydalanuvchi fikrini o'chirdi"
    default:
      return action
  }
}

function describeRule({ enabled, min_build, percent }: AuditEntry["details"]) {
  if (!enabled) return "o'chirildi"
  return [
    "yoqildi",
    min_build && `${min_build}-yig'ishdan`,
    percent !== 100 && `${percent}% odamda`,
  ]
    .filter(Boolean)
    .join(", ")
}
