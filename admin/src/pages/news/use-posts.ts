import { useList } from "@/components/list"
import { api } from "@/lib/api"

/** Serverdagi FEED_SIZE bilan bir xil: server/src/posts.rs */
export const usePosts = () =>
  useList("posts", 30, api.posts, {
    // Yuborilayotgan post bor ekan, soni ko'z oldida o'sib tursin.
    refetchInterval: (posts) =>
      posts.some((post) => !post.finished) ? 1500 : false,
  })
