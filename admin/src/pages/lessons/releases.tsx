import { Releases } from "@/components/releases"
import type { LessonList } from "@/lib/api"
import { lessonName } from "@/lib/lessons"

/** Darslarning nashrdan farqi va kamchiliklari. */
export function LessonReleases({ list }: { list: LessonList }) {
  const named = (state: string) =>
    list.lessons
      .filter((entry) => entry.state === state)
      .map(({ lesson }) => lessonName(lesson))
  const changes = [
    { title: "Yangi", names: named("new") },
    { title: "O'zgargan", names: named("changed") },
    {
      title: "Ilovadan olinadi",
      names: [...named("removed"), ...list.removed],
    },
  ].filter(({ names }) => names.length > 0)
  const incomplete = list.lessons.filter(
    ({ hidden, missing }) => !hidden && missing.length > 0
  )
  return (
    <Releases
      kind="lessons"
      version={list.version}
      changes={
        (changes.length > 0 || list.reordered) && (
          <ul className="grid gap-1">
            {changes.map(({ title, names }) => (
              <li key={title}>
                <span className="font-medium">{title}:</span> {names.join(", ")}
              </li>
            ))}
            {list.reordered && <li>Darslarning tartibi almashgan</li>}
          </ul>
        )
      }
      problems={
        incomplete.length > 0 && (
          <div role="status">
            <p className="font-medium text-destructive">
              Chop etishdan oldin to'ldiring yoki yashirib qo'ying:
            </p>
            <ul className="list-inside list-disc">
              {incomplete.map(({ id, lesson, missing }) => (
                <li key={id}>
                  {lessonName(lesson)}: {missing[0]}
                  {missing.length > 1 && ` va yana ${missing.length - 1} ta`}
                </li>
              ))}
            </ul>
          </div>
        )
      }
    />
  )
}
