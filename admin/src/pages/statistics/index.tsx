import { keepPreviousData, useQuery } from "@tanstack/react-query"
import { type ReactNode, useState } from "react"

import { Choice } from "@/components/choice"
import { Page } from "@/components/layout"
import { Empty, Loaded } from "@/components/list"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import {
  type EventCount,
  type Platform,
  type Statistics,
  api,
  languageNames,
  platformNames,
  platforms,
} from "@/lib/api"
import { formatDay } from "@/lib/format"
import { lessonName } from "@/lib/lessons"
import { lessonsQuery } from "@/lib/query"
import { BarList } from "@/pages/statistics/bar-list"
import { LineChart } from "@/pages/statistics/line-chart"

const periods = { 7: "7 kun", 30: "30 kun", 90: "90 kun", 365: "1 yil" }
type PlatformFilter = Platform | "all"

export function StatisticsPage() {
  const [days, setDays] = useState("30")
  const [platform, setPlatform] = useState<PlatformFilter>("all")
  const query = useQuery({
    queryKey: ["statistics", days, platform],
    queryFn: () =>
      api.statistics(Number(days), platform === "all" ? null : platform),
    placeholderData: keepPreviousData,
  })
  return (
    <Page title="Statistika">
      <div className="flex flex-wrap gap-3">
        <Choice
          label="Davr"
          value={days}
          options={periods}
          onChange={setDays}
        />
        <Choice
          label="Platforma"
          value={platform}
          options={{ all: "Hammasi", ...platformNames }}
          onChange={(value) => setPlatform(value as PlatformFilter)}
        />
      </div>
      <p className="text-sm text-muted-foreground">
        Faqat statistikaga rozi bo'lgan odamlar hisoblanadi, haqiqiy son bundan
        ko'p.
        {days === "365" &&
          " Kunlik sondan boshqa hamma narsa oxirgi 90 kunniki: undan eskisi o'chiriladi."}
      </p>
      <Loaded query={query}>
        {(data) => (
          <div
            className={`grid gap-6 transition-opacity ${query.isPlaceholderData ? "opacity-50" : ""}`}
          >
            <Report data={data} />
          </div>
        )}
      </Loaded>
    </Page>
  )
}

function Report({ data }: { data: Statistics }) {
  const { active, daily, events, funnel, installs } = data
  if (funnel.opened === 0 && daily.every((day) => day.users === 0))
    return <Empty>Hali hech kim statistika yubormagan.</Empty>
  const exits = events.find((event) => event.name === "unexpected_exit")
  const sections = events.filter((event) => event.name === "section")
  return (
    <>
      <dl className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <Tile name="Oxirgi 24 soatda" value={active.day} />
        <Tile name="Oxirgi 7 kunda" value={active.week} />
        <Tile name="Oxirgi 30 kunda" value={active.month} />
        <Tile
          name="Kutilmaganda yopilgan"
          value={exits?.count ?? 0}
          note={exits && `${exits.users} odamda`}
        />
      </dl>
      <Section title="Kuniga nechta odam ishlatgan">
        <LineChart
          title="Kunlik foydalanuvchilar"
          points={daily.map(({ day, users }) => ({
            label: formatDay(day),
            value: users,
          }))}
        />
      </Section>
      <div className="grid items-start gap-6 lg:grid-cols-2">
        <Section
          title="Yangi odam qayergacha boradi"
          hint="Oxirgi 90 kunda kelganlar"
        >
          <BarList
            total={funnel.opened}
            bars={[
              { label: "Ilovani ochdi", value: funnel.opened },
              ...[
                { label: "O'yinini tahlil qildi", value: funnel.analysed },
                { label: "Mashq yechdi", value: funnel.exercised },
              ].map((bar) => ({
                ...bar,
                note: percent(bar.value, funnel.opened),
              })),
            ]}
          />
          <p className="text-sm">
            {funnel.older === 0
              ? "7 kundan keyin nechtasi qaytishi hali noma'lum: hamma yaqinda kelgan."
              : `7 kundan keyin ham qaytgan: ${funnel.older} tadan ${funnel.returned} tasi (${percent(funnel.returned, funnel.older)})`}
          </p>
        </Section>
        <Section title="Bo'limlar" hint="Nechta odam ochgan">
          {sections.length === 0 ? (
            <p className="text-sm text-muted-foreground">Hali yo'q.</p>
          ) : (
            <BarList
              bars={sections.map(({ detail, users }) => ({
                label: sectionNames[detail!] ?? detail!,
                value: users,
              }))}
            />
          )}
        </Section>
        <Analyses events={events} />
        <Versions installs={installs} />
      </div>
      <Lessons events={events} />
    </>
  )
}

/** Kalitlari: ilovadagi `MainTab`. */
const sectionNames: Record<string, string> = {
  home: "Asosiy",
  training: "Mashq",
  play: "O'ynash",
  stats: "Statistika",
  settings: "Sozlamalar",
}

const percent = (part: number, whole: number) =>
  `${whole ? Math.round((part / whole) * 100) : 0}%`

function Tile(props: { name: string; value: number; note?: string }) {
  return (
    <div className="flex flex-col-reverse justify-end rounded-xl border bg-card p-4">
      <dt className="text-sm text-muted-foreground">
        {props.name}
        {props.note && `, ${props.note}`}
      </dt>
      <dd className="text-2xl font-bold">{props.value}</dd>
    </div>
  )
}

function Section(props: { title: string; hint?: string; children: ReactNode }) {
  return (
    <Card>
      <CardHeader>
        <CardTitle>
          <h2>{props.title}</h2>
        </CardTitle>
        {props.hint && <p className="text-muted-foreground">{props.hint}</p>}
      </CardHeader>
      <CardContent className="grid gap-4">{props.children}</CardContent>
    </Card>
  )
}

function Table({
  head,
  rows,
}: {
  head: string[]
  rows: (string | number)[][]
}) {
  return (
    <div className="overflow-x-auto">
      <table className="w-full tabular-nums">
        <thead>
          <tr className="border-b text-muted-foreground">
            {head.map((title, index) => (
              <th
                key={title}
                className={`py-2 font-medium ${index ? "pl-4 text-right" : "text-left"}`}
              >
                {title}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr key={row[0]} className="border-b last:border-0">
              {row.map((cell, index) => (
                <td
                  key={head[index]}
                  className={`py-2 ${index ? "pl-4 text-right" : ""}`}
                >
                  {cell}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

function finder(events: EventCount[]) {
  return (name: string, detail: string) =>
    events.find((event) => event.name === name && event.detail === detail)
}

function Analyses({ events }: { events: EventCount[] }) {
  const find = finder(events)
  const count = (name: string, detail: string) => find(name, detail)?.count ?? 0
  const kinds = [
    ["game", "Bitta o'yin"],
    ["deep", "Chuqur tahlil"],
    ["batch", "Bir nechta o'yin"],
  ]
  const solvedKinds = [
    ["O'z xatolaridan mashq", "clean", "helped"],
    ["Boshqotirma", "puzzleClean", "puzzleHelped"],
    ["Kun boshqotirmasi", "dailyClean", "dailyHelped"],
  ]
  return (
    <Section title="Tahlil va mashq" hint="Necha marta">
      <Table
        head={["Tahlil", "Boshlangan", "Tugagan", "To'xtatilgan"]}
        rows={kinds.map(([kind, title]) => [
          title,
          count("analysis_started", kind),
          count("analysis_finished", kind),
          count("analysis_stopped", kind),
        ])}
      />
      <Table
        head={["Yechilgan", "Jami", "Yordamsiz"]}
        rows={solvedKinds.map(([title, clean, helped]) => {
          const alone = count("exercise_solved", clean)
          const solved = alone + count("exercise_solved", helped)
          return [title, solved, solved ? percent(alone, solved) : ""]
        })}
      />
    </Section>
  )
}

function Versions({ installs }: { installs: Statistics["installs"] }) {
  const sum = (test: (item: Statistics["installs"][number]) => boolean) =>
    installs.filter(test).reduce((total, item) => total + item.users, 0)
  const builds = platforms.flatMap((platform) =>
    [
      ...new Set(
        installs
          .filter((item) => item.platform === platform)
          .map((item) => item.build)
      ),
    ].map((build) => ({
      label: `${platformNames[platform]}, ${build}-yig'ish`,
      value: sum((item) => item.platform === platform && item.build === build),
    }))
  )
  const languages = Object.entries(languageNames).map(([code, name]) => ({
    label: name,
    value: sum((item) => item.language === code),
  }))
  return (
    <Section title="Versiyalar va tillar" hint="Oxirgi 30 kunda kirganlar">
      {builds.length > 0 && <BarList bars={builds} />}
      <h3 className="font-medium">Ilova tili</h3>
      <BarList bars={languages} />
    </Section>
  )
}

function Lessons({ events }: { events: EventCount[] }) {
  const find = finder(events)
  const started = events.filter((event) => event.name === "lesson_started")
  const lessons = useQuery(lessonsQuery).data?.lessons
  const name = (id: string) => {
    const found = lessons?.find(({ lesson }) => lesson.id === id)
    // O'chirilgan darsning faqat kaliti qoladi.
    return found ? lessonName(found.lesson) : id
  }
  return (
    <Section
      title="Darslar"
      hint="Nechta odam ochgan va tugatgan. Chiqish qadami: tugatmaganlar o'rtacha nechanchi yurishda chiqib ketgani"
    >
      {started.length === 0 ? (
        <p className="text-muted-foreground">Hali dars ochilmagan.</p>
      ) : (
        <Table
          head={["Dars", "Ochgan", "Tugatgan", "Chiqish qadami"]}
          rows={started.map(({ detail, users }) => {
            const finished = find("lesson_finished", detail!)?.users ?? 0
            const step = find("lesson_left", detail!)?.average
            return [
              name(detail!),
              users,
              `${finished} (${percent(finished, users)})`,
              step == null ? "" : Math.round(step),
            ]
          })}
        />
      )}
    </Section>
  )
}
