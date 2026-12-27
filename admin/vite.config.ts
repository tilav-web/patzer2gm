import { resolve } from "node:path"
import tailwindcss from "@tailwindcss/vite"
import react from "@vitejs/plugin-react"
import { defineConfig } from "vite"

export default defineConfig({
  plugins: [react(), tailwindcss()],
  // Ishlab chiqish paytida so'rovlar Rust serverga uzatiladi. Productionda
  // panelni o'sha serverning o'zi beradi.
  server: {
    proxy: {
      "/api": "http://127.0.0.1:3000",
      "/images": "http://127.0.0.1:3000",
    },
  },
  resolve: {
    alias: {
      "@": resolve(import.meta.dirname, "./src"),
    },
  },
})
