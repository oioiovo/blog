'use client'

import { useEffect, useRef, useState } from 'react'

function escapeHtml(text: string) {
  return text.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`)
}

const CSS_VAR_FALLBACK: Record<string, string> = {
  '--card': '#ffffff',
  '--secondary': '#f4f4f5',
  '--muted': '#f4f4f5',
  '--accent': '#f4f4f5',
  '--border': '#e4e4e7',
  '--foreground': '#18181b',
  '--muted-foreground': '#71717a',
  '--background': '#ffffff',
}

export function Mermaid({ chart }: { chart: string }) {
  const ref = useRef<HTMLDivElement>(null)
  // 主题切换时重绘（Mermaid 会把颜色烘焙进 SVG，无法靠 CSS 跟随）
  const [themeKey, setThemeKey] = useState(0)
  const [svgMarkup, setSvgMarkup] = useState('')
  const [expanded, setExpanded] = useState(false)

  useEffect(() => {
    if (!expanded) return
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setExpanded(false)
    }
    window.addEventListener('keydown', onKey)
    const previous = document.body.style.overflow
    document.body.style.overflow = 'hidden'
    return () => {
      window.removeEventListener('keydown', onKey)
      document.body.style.overflow = previous
    }
  }, [expanded])

  useEffect(() => {
    const bump = () => setThemeKey((key) => key + 1)
    const media = window.matchMedia('(prefers-color-scheme: dark)')
    media.addEventListener('change', bump)
    const observer = new MutationObserver(bump)
    observer.observe(document.documentElement, { attributes: true, attributeFilter: ['class'] })
    return () => {
      media.removeEventListener('change', bump)
      observer.disconnect()
    }
  }, [])

  useEffect(() => {
    let cancelled = false

    async function render() {
      const mermaid = (await import('mermaid')).default
      if (cancelled || !ref.current) return

      // Mermaid 取色库只认 rgb/hex，而 getComputedStyle 返回的是 oklch 归一化后的 lab(...)
      // 直接传会抛 "Unsupported color format"，这里用 1×1 canvas 绘制一次再读像素拿 sRGB
      const styles = getComputedStyle(document.documentElement)
      const canvas = document.createElement('canvas')
      canvas.width = 1
      canvas.height = 1
      const ctx = canvas.getContext('2d', { willReadFrequently: true })
      const token = (name: string) => {
        const raw = styles.getPropertyValue(name).trim()
        const fallback = CSS_VAR_FALLBACK[name] ?? '#888888'
        if (!ctx || !raw) return fallback
        ctx.fillStyle = '#010203'
        ctx.fillStyle = raw
        ctx.clearRect(0, 0, 1, 1)
        ctx.fillRect(0, 0, 1, 1)
        const [r, g, b] = ctx.getImageData(0, 0, 1, 1).data
        // 解析失败时 fillStyle 会保持哨兵值
        if (r === 1 && g === 2 && b === 3) return fallback
        return `#${[r, g, b].map((value) => value.toString(16).padStart(2, '0')).join('')}`
      }

      try {
        mermaid.initialize({
          startOnLoad: false,
          suppressErrorRendering: true,
          // base 主题才能用 themeVariables 完全对齐站点配色
          theme: 'base',
          fontFamily: getComputedStyle(document.body).fontFamily,
          themeVariables: {
            fontSize: '14px',
            background: token('--card'),
            primaryColor: token('--secondary'),
            primaryTextColor: token('--foreground'),
            primaryBorderColor: token('--border'),
            secondaryColor: token('--muted'),
            secondaryTextColor: token('--foreground'),
            secondaryBorderColor: token('--border'),
            tertiaryColor: token('--accent'),
            tertiaryTextColor: token('--foreground'),
            tertiaryBorderColor: token('--border'),
            mainBkg: token('--secondary'),
            nodeBorder: token('--border'),
            nodeTextColor: token('--foreground'),
            textColor: token('--foreground'),
            lineColor: token('--muted-foreground'),
            clusterBkg: token('--background'),
            clusterBorder: token('--border'),
            edgeLabelBackground: token('--card'),
            titleColor: token('--foreground'),
            // 时序图有独立的一套配色，不显式指定会落到 base 主题的浅灰默认值
            actorBkg: token('--secondary'),
            actorBorder: token('--border'),
            actorTextColor: token('--foreground'),
            actorLineColor: token('--border'),
            signalColor: token('--muted-foreground'),
            signalTextColor: token('--foreground'),
            labelBoxBkgColor: token('--secondary'),
            labelBoxBorderColor: token('--border'),
            labelTextColor: token('--foreground'),
            loopTextColor: token('--foreground'),
            noteBkgColor: token('--accent'),
            noteBorderColor: token('--border'),
            noteTextColor: token('--foreground'),
            activationBkgColor: token('--secondary'),
            activationBorderColor: token('--border'),
            sequenceNumberColor: token('--foreground'),
          },
          flowchart: { useMaxWidth: true, htmlLabels: true, curve: 'basis', padding: 12, nodeSpacing: 40, rankSpacing: 40 },
          sequence: { useMaxWidth: true, mirrorActors: false, messageAlign: 'center', actorMargin: 48, boxMargin: 8 },
          class: { useMaxWidth: true },
          er: { useMaxWidth: true },
          gantt: { useMaxWidth: true },
        })

        const { svg } = await mermaid.render(`mermaid-${Date.now()}`, chart, ref.current)
        if (cancelled || !ref.current) return
        ref.current.innerHTML = svg
        setSvgMarkup(svg)
      } catch (e) {
        if (!ref.current) return
        setSvgMarkup('')
        const message = e instanceof Error ? e.message : String(e)
        ref.current.innerHTML = `<pre class="whitespace-pre-wrap font-mono text-xs text-destructive">${escapeHtml(
          `mermaid 渲染失败：${message}`,
        )}</pre>`
      }
    }

    render()
    return () => {
      cancelled = true
    }
  }, [chart, themeKey])

  return (
    <figure className="my-4 overflow-hidden rounded-lg border border-border bg-card">
      <figcaption className="border-b border-border bg-secondary px-4 py-1.5 font-mono text-xs text-muted-foreground">
        mermaid
      </figcaption>
      <div
        ref={ref}
        onClick={() => {
          if (svgMarkup) setExpanded(true)
        }}
        className={`overflow-x-auto p-4 [&_svg]:mx-auto [&_svg]:h-auto [&_svg]:max-w-full [&_svg_span]:!font-sans ${
          svgMarkup ? 'cursor-zoom-in' : ''
        }`}
      />

      {expanded && svgMarkup && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="图表预览"
          onClick={() => setExpanded(false)}
          className="fixed inset-0 z-50 flex cursor-zoom-out items-center justify-center overflow-auto bg-background/90 p-5 backdrop-blur-sm md:p-10"
        >
          <div
            className="w-full max-w-[1600px] rounded-lg border border-border bg-card p-4 [&_svg]:h-auto [&_svg]:w-full [&_svg]:max-w-none [&_svg_span]:!font-sans"
            dangerouslySetInnerHTML={{ __html: svgMarkup }}
          />
        </div>
      )}
    </figure>
  )
}
