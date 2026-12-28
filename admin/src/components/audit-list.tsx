import type { AuditEntry } from "@/lib/api"
import { describe } from "@/lib/audit"
import { formatTime } from "@/lib/format"

export function AuditList({ entries }: { entries: AuditEntry[] }) {
  return (
    <ul className="divide-y rounded-xl border bg-card">
      {entries.map((entry) => (
        <li key={entry.id} className="p-3">
          <p className="break-words">{describe(entry)}</p>
          <p className="text-sm text-muted-foreground">
            {formatTime(entry.at)}, {entry.login}
          </p>
        </li>
      ))}
    </ul>
  )
}
