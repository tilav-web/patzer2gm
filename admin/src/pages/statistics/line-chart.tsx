import { type KeyboardEvent, type PointerEvent, useState } from "react"

type Point = { label: string; value: number }

/** Bitta chiziq. Sichqoncha yoki chap-o'ng tugmalar bilan har kuni o'qiladi. */
export function LineChart({
  title,
  points,
}: {
  title: string
  points: Point[]
}) {
  const [active, setActive] = useState<number | null>(null)
  const top = niceTop(Math.max(...points.map((point) => point.value)))
  const last = points.length - 1
  const x = (index: number) => (index / Math.max(last, 1)) * 100
  const y = (value: number) => 100 - (value / top) * 100
  const line = points
    .map((point, index) => `${index ? "L" : "M"}${x(index)} ${y(point.value)}`)
    .join("")
  const shown = active === null ? null : points[active]

  function follow(event: PointerEvent<HTMLDivElement>) {
    const box = event.currentTarget.getBoundingClientRect()
    const share = (event.clientX - box.left) / box.width
    setActive(Math.min(last, Math.max(0, Math.round(share * last))))
  }

  function step(event: KeyboardEvent) {
    const shift = { ArrowLeft: -1, ArrowRight: 1 }[event.key]
    if (!shift) return
    event.preventDefault()
    setActive((old) => Math.min(last, Math.max(0, (old ?? last) + shift)))
  }

  return (
    <figure>
      <div className="grid grid-cols-[auto_1fr] gap-x-2">
        <div className="flex h-48 flex-col justify-between text-right text-xs text-muted-foreground tabular-nums">
          {[top, top / 2, 0].map((tick) => (
            <span key={tick} className="-my-2">
              {tick}
            </span>
          ))}
        </div>
        <div
          role="slider"
          tabIndex={0}
          aria-label={title}
          aria-valuemin={0}
          aria-valuemax={last}
          aria-valuenow={active ?? last}
          aria-valuetext={readout(shown ?? points[last])}
          className="relative h-48 touch-pan-y rounded-sm outline-none focus-visible:ring-2 focus-visible:ring-ring"
          onPointerMove={follow}
          onPointerDown={follow}
          onPointerLeave={() => setActive(null)}
          onBlur={() => setActive(null)}
          onKeyDown={step}
        >
          <svg
            viewBox="0 0 100 100"
            preserveAspectRatio="none"
            className="absolute inset-0 size-full overflow-visible"
            aria-hidden
          >
            {[0, 50, 100].map((level) => (
              <path
                key={level}
                d={`M0 ${level}H100`}
                className="stroke-border"
                vectorEffect="non-scaling-stroke"
              />
            ))}
            <path
              d={`${line}L100 100L0 100Z`}
              className="fill-chart opacity-10"
            />
            <path
              d={line}
              fill="none"
              strokeWidth={2}
              strokeLinejoin="round"
              strokeLinecap="round"
              className="stroke-chart"
              vectorEffect="non-scaling-stroke"
            />
          </svg>
          {active !== null && shown && (
            <>
              <div
                className="absolute inset-y-0 w-px bg-muted-foreground/50"
                style={{ left: `${x(active)}%` }}
              />
              <div
                className="absolute size-2.5 -translate-1/2 rounded-full bg-chart ring-2 ring-card"
                style={{ left: `${x(active)}%`, top: `${y(shown.value)}%` }}
              />
              <div
                className="pointer-events-none absolute top-0 rounded-md border bg-popover px-2 py-1 text-sm whitespace-nowrap shadow-sm"
                style={
                  active > last / 2
                    ? { right: `calc(${100 - x(active)}% + 10px)` }
                    : { left: `calc(${x(active)}% + 10px)` }
                }
              >
                <strong>{shown.value}</strong>{" "}
                <span className="text-muted-foreground">{shown.label}</span>
              </div>
            </>
          )}
        </div>
        <div />
        <div className="flex justify-between pt-2 text-xs text-muted-foreground">
          <span>{points[0].label}</span>
          <span>{points[last].label}</span>
        </div>
      </div>
      <details className="mt-3 text-sm">
        <summary className="cursor-pointer text-muted-foreground">
          Jadval ko'rinishida
        </summary>
        <div className="mt-2 max-h-64 overflow-auto">
          <table className="w-full max-w-xs">
            <tbody>
              {points.toReversed().map((point) => (
                <tr key={point.label} className="border-b last:border-0">
                  <td className="py-1">{point.label}</td>
                  <td className="py-1 text-right tabular-nums">
                    {point.value}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </details>
    </figure>
  )
}

const readout = (point: Point) => `${point.label}: ${point.value}`

/** Yarmi ham butun bo'ladigan yaxlit son: 2, 4, 6, 8, 10, 20, 40, ... */
function niceTop(value: number) {
  for (let size = 1; ; size *= 10) {
    for (const step of [2, 4, 6, 8, 10])
      if (step * size >= value) return step * size
  }
}
