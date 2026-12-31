'use client'

import { useRef, useState } from 'react'
import Lightbox from 'yet-another-react-lightbox'
import Zoom from 'yet-another-react-lightbox/plugins/zoom'
import 'yet-another-react-lightbox/styles.css'

type Slide = { src: string; alt?: string }

/**
 * 正文图片画廊：点击任一图片打开灯箱，可在同一篇文章的所有图片之间切换并缩放。
 * 用事件委托定位被点的图片，避免为每张图注入索引。
 */
export function ArticleLightbox({ children }: { children: React.ReactNode }) {
  const containerRef = useRef<HTMLDivElement>(null)
  const [open, setOpen] = useState(false)
  const [index, setIndex] = useState(0)
  const [slides, setSlides] = useState<Slide[]>([])

  function openAt(img: HTMLImageElement) {
    const images = Array.from(containerRef.current?.querySelectorAll<HTMLImageElement>('img[data-zoomable]') ?? [])
    const target = images.indexOf(img)
    if (target < 0) return
    setSlides(images.map((item) => ({ src: item.currentSrc || item.src, alt: item.alt })))
    setIndex(target)
    setOpen(true)
  }

  return (
    <div
      ref={containerRef}
      onClick={(e) => {
        const target = e.target as HTMLElement
        if (target instanceof HTMLImageElement && target.hasAttribute('data-zoomable')) openAt(target)
      }}
      onKeyDown={(e) => {
        const target = e.target as HTMLElement
        if ((e.key === 'Enter' || e.key === ' ') && target instanceof HTMLImageElement && target.hasAttribute('data-zoomable')) {
          e.preventDefault()
          openAt(target)
        }
      }}
    >
      {children}

      <Lightbox
        open={open}
        close={() => setOpen(false)}
        index={index}
        slides={slides}
        plugins={[Zoom]}
        carousel={{ finite: true }}
        zoom={{ maxZoomPixelRatio: 4, scrollToZoom: true }}
        controller={{ closeOnBackdropClick: true }}
        styles={{ container: { backgroundColor: 'oklch(0.13 0.02 258 / 0.94)' } }}
      />
    </div>
  )
}
