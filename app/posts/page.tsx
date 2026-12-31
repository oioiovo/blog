import type { Metadata } from 'next'
import { PostTree } from '@/components/post-tree'
import { PostsExplorer } from '@/components/posts-explorer'
import { buildPostTree, getAllPosts, getAllTags } from '@/lib/posts'

export const metadata: Metadata = {
  title: '全部文章',
  description: '全部技术文章，可按时间线或目录结构浏览，并按标签筛选。',
}

export default function PostsPage() {
  const allPosts = getAllPosts()
  const tags = getAllTags().map(([name, count]) => ({ name, count }))
  const tree = buildPostTree(allPosts)

  return (
    <div className="lg:pl-96">
      <aside
        data-rail
        aria-label="文章目录"
        className="hidden lg:fixed lg:bottom-0 lg:left-0 lg:top-14 lg:block lg:w-96 lg:border-r lg:border-border/70 lg:bg-card/40"
      >
        <PostTree root={tree} docked />
      </aside>

      <div className="min-w-0 flex-1 px-5 py-12 md:px-8 md:py-16">
        <div className="mx-auto mb-8 w-full max-w-3xl lg:hidden">
          <PostTree root={tree} />
        </div>
        <PostsExplorer posts={allPosts} tags={tags} />
      </div>
    </div>
  )
}
