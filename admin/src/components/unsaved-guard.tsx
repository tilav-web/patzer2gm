import { useEffect, useRef } from "react"
import { useBlocker } from "react-router"

import { Confirm } from "@/components/confirm"

/** Saqlanmagan narsa bor ekan, sahifadan bexosdan chiqib ketilmasin.
 * Sahifada bitta bo'lsin: React Router ikkinchisini e'tiborsiz qoldiradi. */
export function UnsavedGuard({ when }: { when: boolean }) {
  const blocker = useBlocker(
    ({ currentLocation, nextLocation }) =>
      when && currentLocation.pathname !== nextLocation.pathname
  )
  // "Chiqish" bosilganda ham oyna yopilib, onOpenChange chaqiriladi. Unda
  // reset() qilinsa, brauzerning "Orqaga" tugmasi bilan chiqish bekor bo'ladi.
  const isLeaving = useRef(false)

  // Yorliqni yopish va sahifani yangilash: bunda oynani brauzer ko'rsatadi.
  useEffect(() => {
    if (!when) return
    const ask = (event: BeforeUnloadEvent) => event.preventDefault()
    window.addEventListener("beforeunload", ask)
    return () => window.removeEventListener("beforeunload", ask)
  }, [when])

  return (
    <Confirm
      open={blocker.state === "blocked"}
      onOpenChange={(open) => {
        if (!open && !isLeaving.current) blocker.reset?.()
        isLeaving.current = false
      }}
      title="Yozganingiz saqlanmagan"
      description="Sahifadan chiqsangiz, yo'qoladi."
      cancel="Qolish"
      action="Chiqish"
      destructive
      onConfirm={() => {
        isLeaving.current = true
        blocker.proceed?.()
      }}
    />
  )
}
