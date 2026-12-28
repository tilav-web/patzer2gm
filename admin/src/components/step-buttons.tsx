import { Button } from "@/components/ui/button"

/** Yurishlar qatori: bosilgani doskada ko'rinadi. */
export function StepButtons(props: {
  label: string
  titles: string[]
  step: number
  onStep: (step: number) => void
}) {
  return (
    <div role="group" aria-label={props.label} className="flex flex-wrap gap-1">
      {props.titles.map((title, index) => (
        <Button
          key={index}
          type="button"
          size="sm"
          variant={index === props.step ? "default" : "outline"}
          aria-pressed={index === props.step}
          onClick={() => props.onStep(index)}
        >
          {title}
        </Button>
      ))}
    </div>
  )
}
