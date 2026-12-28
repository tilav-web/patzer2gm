import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs"

/** Bir nechtadan bittasini tanlash. */
export function Choice(props: {
  label: string
  value: string
  options: Record<string, string>
  onChange: (value: string) => void
}) {
  return (
    <Tabs value={props.value} onValueChange={props.onChange}>
      <TabsList aria-label={props.label}>
        {Object.entries(props.options).map(([value, title]) => (
          <TabsTrigger key={value} value={value}>
            {title}
          </TabsTrigger>
        ))}
      </TabsList>
    </Tabs>
  )
}
