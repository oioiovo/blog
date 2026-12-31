export function getShortHash(slug: string): string {
  let hash = 2166136261
  for (let i = 0; i < slug.length; i++) {
    hash ^= slug.charCodeAt(i)
    hash = Math.imul(hash, 16777619)
  }
  return (hash >>> 0).toString(16).padStart(8, '0').slice(0, 7)
}

export function getReadingMinutes(content: string): number {
  const chars = content.replace(/```[\s\S]*?```/g, '').length
  return Math.max(1, Math.round(chars / 400))
}

export type TocHeading = { id: string; text: string }

/** Strip inline Markdown so the text matches what actually renders (and hashes stably) */
export function toPlainText(text: string): string {
  return text
    .replace(/!\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/`([^`]*)`/g, '$1')
    .replace(/(\*\*|__)(.*?)\1/g, '$2')
    .replace(/(\*|_)(.*?)\1/g, '$2')
    .replace(/~~(.*?)~~/g, '$1')
    .replace(/\\([\\`*_{}\[\]()#+\-.!])/g, '$1')
    .trim()
}

/** Make repeated heading ids unique: same text → -1, -2 … */
export function dedupeId(id: string, counts: Map<string, number>): string {
  const seen = counts.get(id) ?? 0
  counts.set(id, seen + 1)
  return seen === 0 ? id : `${id}-${seen}`
}

/** Extract h2 headings from markdown content for TOC */
export function extractToc(content: string): TocHeading[] {
  const headings: TocHeading[] = []
  const counts = new Map<string, number>()
  const lines = content.split('\n')
  let inCodeBlock = false
  for (const line of lines) {
    if (line.trim().startsWith('```')) inCodeBlock = !inCodeBlock
    if (inCodeBlock) continue
    const match = line.match(/^##\s+(.+)$/)
    if (match) {
      const text = toPlainText(match[1])
      headings.push({ id: dedupeId(getShortHash(text), counts), text })
    }
  }
  return headings
}
