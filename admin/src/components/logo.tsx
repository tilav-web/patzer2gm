/** Yashil fonli belgi. `className` o'lchamini beradi. */
export function Logo({ className }: { className: string }) {
  return (
    <span
      className={`grid shrink-0 place-items-center rounded-[22%] bg-[#0f3a2b] ${className}`}
    >
      <img src="/logo.svg" alt="" className="size-[84%]" />
    </span>
  )
}
