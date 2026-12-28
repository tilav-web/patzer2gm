import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Textarea } from "@/components/ui/textarea"

/** Belgilar chegarasi ko'rinib turadigan matn maydoni. */
export function TextInput(props: {
  id: string
  label: string
  hint?: string
  /** Bir qatorli. */
  short?: boolean
  /** Chegara serverda ham shunday. */
  limit: number
  value: string
  onChange: (value: string) => void
}) {
  const { limit } = props
  const common = {
    id: props.id,
    value: props.value,
    maxLength: limit,
    "aria-describedby": `${props.id}-hint`,
  }
  return (
    <div className="grid gap-2">
      <Label htmlFor={props.id}>{props.label}</Label>
      {props.short ? (
        <Input
          {...common}
          onChange={(event) => props.onChange(event.target.value)}
        />
      ) : (
        <Textarea
          {...common}
          rows={5}
          onChange={(event) => props.onChange(event.target.value)}
        />
      )}
      <p id={`${props.id}-hint`} className="text-sm text-muted-foreground">
        {props.hint && `${props.hint}. `}
        {props.value.length}/{limit}
      </p>
    </div>
  )
}
