'use client'

import Link from 'next/link'
import { useEffect, useMemo, useRef, useState } from 'react'

export type SearchItem = { slug: string; title: string; summary: string; tags: string[]; date: string }

/** 顶部导航里的文章搜索：输入即筛，结果以浮层展示 */
export function SiteSearch({ items }: { items: SearchItem[] }) {
  const [query, setQuery] = useState('')
  const [open, setOpen] = useState(false)
  const boxRef = useRef<HTMLDivElement>(null)
  const q = query.trim().toLowerCase()

  const results = useMemo(() => {
    if (!q) return []
    return items
      .filter((item) => [item.title, item.summary, item.slug, ...item.tags].join(' ').toLowerCase().includes(q))
      .slice(0, 8)
  }, [items, q])

  useEffect(() => {
    if (!open) return
    const onPointerDown = (e: MouseEvent) => {
      if (boxRef.current && !boxRef.current.contains(e.target as Node)) setOpen(false)
    }
    document.addEventListener('mousedown', onPointerDown)
    return () => document.removeEventListener('mousedown', onPointerDown)
  }, [open])

  const showPanel = open && q.length > 0

  return (
    <div ref={boxRef} className="relative hidden sm:block">
      <label className="flex h-8 w-44 items-center gap-1.5 rounded-md border border-border bg-card px-2.5 font-mono text-xs transition-[width,border-color] focus-within:border-primary focus-within:w-64">
        <span aria-hidden="true" className="shrink-0 text-primary">
          {'$'}
        </span>
        <span aria-hidden="true" className="shrink-0 text-muted-foreground">
          {'grep -i'}
        </span>
        <input
          type="search"
          value={query}
          onChange={(e) => {
            setQuery(e.target.value)
            setOpen(true)
          }}
          onFocus={() => setOpen(true)}
          onKeyDown={(e) => {
            if (e.key === 'Escape') {
              setQuery('')
              setOpen(false)
            }
          }}
          placeholder="关键词"
          aria-label="搜索文章"
          className="min-w-0 flex-1 bg-transparent caret-primary outline-none [caret-shape:block] placeholder:text-muted-foreground focus:placeholder:text-transparent [&::-webkit-search-cancel-button]:hidden"
        />
      </label>

      {showPanel && (
        <div className="absolute right-0 top-full z-30 mt-2 w-[min(22rem,80vw)] overflow-hidden rounded-lg border border-border bg-card shadow-lg">
          <p className="border-b border-border/70 px-3 py-1.5 font-mono text-[10px] text-muted-foreground">
            {`grep -i "${query.trim()}" · ${results.length} 条`}
          </p>
          <ul className="max-h-80 overflow-y-auto scrollbar-hidden">
            {results.map((item) => (
              <li key={item.slug}>
                <Link
                  href={`/posts/${item.slug}`}
                  onClick={() => setOpen(false)}
                  className="flex flex-col gap-0.5 px-3 py-2 hover:bg-secondary"
                >
                  <span className="flex items-baseline justify-between gap-3">
                    <span className="min-w-0 break-words font-sans text-sm text-foreground">{item.title}</span>
                    <time dateTime={item.date} className="shrink-0 font-mono text-[10px] tabular-nums text-muted-foreground">
                      {item.date}
                    </time>
                  </span>
                  {item.tags.length > 0 && (
                    <span className="truncate font-mono text-[10px] text-muted-foreground">
                      {item.tags.map((tag) => `#${tag}`).join(' ')}
                    </span>
                  )}
                </Link>
              </li>
            ))}
            {results.length === 0 && (
              <li className="px-3 py-2 font-sans text-xs text-muted-foreground">{'没有匹配的文章'}</li>
            )}
          </ul>
        </div>
      )}
    </div>
  )
}
