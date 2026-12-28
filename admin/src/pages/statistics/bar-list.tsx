export type Bar = { label: string; value: number; note?: string }

/** Yotiq ustunlar. [total]: to'liq uzunlik, yozilmasa eng kattasi. */
export function BarList({ bars, total }: { bars: Bar[]; total?: number }) {
  const full = total ?? Math.max(...bars.map((bar) => bar.value))
  return (
    <ul className="grid gap-3">
      {bars.map(({ label, value, note }) => (
        <li key={label} className="grid gap-1">
          <div className="flex justify-between gap-4 text-sm">
            <span>
              {label}
              {note && <span className="text-muted-foreground">, {note}</span>}
            </span>
            <span className="font-medium tabular-nums">{value}</span>
          </div>
          <div className="h-2">
            <div
              className="h-full rounded-r bg-chart"
              style={{ width: `${full ? (value / full) * 100 : 0}%` }}
            />
          </div>
        </li>
      ))}
    </ul>
  )
}
