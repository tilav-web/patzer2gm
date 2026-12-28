import { useSyncExternalStore } from "react"

/** Tailwind'dagi `md` dan tor ekran. */
const query = window.matchMedia("(max-width: 767px)")

function subscribe(onChange: () => void) {
  query.addEventListener("change", onChange)
  return () => query.removeEventListener("change", onChange)
}

export function useIsMobile() {
  return useSyncExternalStore(subscribe, () => query.matches)
}
