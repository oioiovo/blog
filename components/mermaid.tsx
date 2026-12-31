'use client'

import { useEffect, useRef } from 'react'

function escapeHtml(text: string) {
  return text.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`)
}

export function Mermaid({ chart }: { chart: string }) {
  const ref = useRef<HTMLDivElement>(null)

  useEffect(() => {
    let cancelled = false
    async function render() {
      const mermaid = (await import('mermaid')).default
      mermaid.initialize({ startOnLoad: false, theme: 'neutral', suppressErrorRendering: true })
      if (cancelled || !ref.current) return
      try {
        const { svg } = await mermaid.render(`mermaid-${Date.now()}`, chart, ref.current)
        if (cancelled) return
        ref.current.innerHTML = svg
      } catch (e) {
        if (!ref.current) return
        const message = e instanceof Error ? e.message : String(e)
        ref.current.innerHTML = `<pre class="whitespace-pre-wrap font-mono text-xs text-destructive">${escapeHtml(
          `mermaid 渲染失败：${message}`,
        )}</pre>`
      }
    }
    render()
    return () => { cancelled = true }
  }, [chart])

  return <div ref={ref} className="my-4 overflow-x-auto rounded-lg border border-border bg-card p-4" />
}
