import { useMutation } from "@tanstack/react-query"
import {
  Bug,
  ChartLine,
  GraduationCap,
  History,
  House,
  Images,
  LogOut,
  Megaphone,
  MessageSquare,
  Puzzle,
  Settings,
  Smartphone,
} from "lucide-react"
import type { ReactNode } from "react"
import { Link, Outlet, useLocation } from "react-router"

import { Logo } from "@/components/logo"
import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarGroup,
  SidebarHeader,
  SidebarInset,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  SidebarProvider,
  SidebarTrigger,
  useSidebar,
} from "@/components/ui/sidebar"
import { TooltipProvider } from "@/components/ui/tooltip"
import { api } from "@/lib/api"
import { signOut } from "@/lib/query"

const sections = [
  { path: "/", title: "Umumiy", icon: House },
  { path: "/news", title: "Yangiliklar", icon: Megaphone },
  { path: "/app", title: "Ilova", icon: Smartphone },
  { path: "/statistics", title: "Statistika", icon: ChartLine },
  { path: "/crashes", title: "Xatoliklar", icon: Bug },
  { path: "/feedback", title: "Fikrlar", icon: MessageSquare },
  { path: "/lessons", title: "Darslar", icon: GraduationCap },
  { path: "/puzzles", title: "Boshqotirmalar", icon: Puzzle },
  { path: "/media", title: "Rasmlar", icon: Images },
  { path: "/journal", title: "Jurnal", icon: History },
  { path: "/settings", title: "Sozlamalar", icon: Settings },
]

/** Yon menyu va ochiq bo'lim. */
export function Layout({ login }: { login: string }) {
  return (
    <TooltipProvider>
      <SidebarProvider>
        <Menu login={login} />
        <SidebarInset className="min-w-0">
          <header className="flex items-center gap-2 border-b p-2 md:hidden">
            <SidebarTrigger />
            <span className="font-bold">Patzer2GM</span>
          </header>
          <Outlet />
        </SidebarInset>
      </SidebarProvider>
    </TooltipProvider>
  )
}

function Menu({ login }: { login: string }) {
  const { pathname } = useLocation()
  // Telefonda menyu ustidan ochiladi: bo'lim tanlangach yopilsin.
  const { setOpenMobile } = useSidebar()
  const logout = useMutation({ mutationFn: api.logout, onSuccess: signOut })
  return (
    <Sidebar>
      <SidebarHeader className="flex-row items-center gap-3 p-4">
        <Logo className="size-9" />
        <div className="min-w-0">
          <p className="font-bold">Patzer2GM</p>
          <p className="truncate text-sm text-muted-foreground">{login}</p>
        </div>
      </SidebarHeader>
      <SidebarContent>
        <SidebarGroup>
          <nav aria-label="Bo'limlar">
            <SidebarMenu>
              {sections.map(({ path, title, icon: Icon }) => {
                // Muharrirlar ham o'z bo'limi ichida.
                const active = `/${pathname.split("/")[1]}` === path
                return (
                  <SidebarMenuItem key={path}>
                    <SidebarMenuButton asChild isActive={active}>
                      <Link
                        to={path}
                        aria-current={active ? "page" : undefined}
                        onClick={() => setOpenMobile(false)}
                      >
                        <Icon /> <span>{title}</span>
                      </Link>
                    </SidebarMenuButton>
                  </SidebarMenuItem>
                )
              })}
            </SidebarMenu>
          </nav>
        </SidebarGroup>
      </SidebarContent>
      <SidebarFooter>
        <SidebarMenu>
          <SidebarMenuItem>
            <SidebarMenuButton
              disabled={logout.isPending}
              onClick={() => logout.mutate()}
            >
              <LogOut /> <span>Chiqish</span>
            </SidebarMenuButton>
          </SidebarMenuItem>
        </SidebarMenu>
      </SidebarFooter>
    </Sidebar>
  )
}

/** Bo'limning sarlavhasi va kengligi hamma joyda bir xil. */
export function Page({
  title,
  action,
  children,
}: {
  title: string
  action?: ReactNode
  children: ReactNode
}) {
  return (
    <div className="mx-auto grid w-full max-w-6xl gap-6 p-4 md:p-6">
      <div className="flex min-h-9 items-center justify-between gap-4">
        <h1 className="text-xl font-bold">{title}</h1>
        {action}
      </div>
      {children}
    </div>
  )
}
