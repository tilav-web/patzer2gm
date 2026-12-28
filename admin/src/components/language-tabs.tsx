import type { ReactNode } from "react"

import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs"
import { type Language, languageNames, languages } from "@/lib/api"

type Props = {
  value: Language
  onChange: (language: Language) => void
  /** To'liq yozilgan til yonida nuqta turadi. */
  isDone: (language: Language) => boolean
  children: (language: Language) => ReactNode
}

/** Uch tilli maydonlar: har til o'z yorlig'ida. */
export function LanguageTabs({ value, onChange, isDone, children }: Props) {
  return (
    <Tabs value={value} onValueChange={(value) => onChange(value as Language)}>
      <TabsList className="w-full">
        {languages.map((language) => (
          <TabsTrigger key={language} value={language}>
            {languageNames[language]}
            {isDone(language) && (
              <span className="size-1.5 rounded-full bg-primary">
                <span className="sr-only">yozilgan</span>
              </span>
            )}
          </TabsTrigger>
        ))}
      </TabsList>
      {languages.map((language) => (
        <TabsContent
          key={language}
          value={language}
          className="grid gap-4 pt-2"
        >
          {children(language)}
        </TabsContent>
      ))}
    </Tabs>
  )
}
