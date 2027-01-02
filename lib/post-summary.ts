import type { Nodes } from 'mdast'
import remarkGfm from 'remark-gfm'
import remarkParse from 'remark-parse'
import { unified } from 'unified'

const parser = unified().use(remarkParse).use(remarkGfm)
const limit = 100

function plainText(node: Nodes): string {
  switch (node.type) {
    case 'text':
    case 'inlineCode':
      return node.value
    case 'break':
      return ' '
    case 'link':
      if (node.url.startsWith('#')) return ''
      if (node.children.length === 1 && node.children[0].type === 'text' && node.children[0].value === node.url) return ''
      return node.children.map(plainText).join('')
    case 'paragraph':
    case 'linkReference':
    case 'emphasis':
    case 'strong':
      return node.children.map(plainText).join('')
    case 'blockquote':
    case 'list':
    case 'listItem':
      return node.children.map(plainText).filter(Boolean).join(' ')
    default:
      return ''
  }
}

export function postSummary(markdown: string): string {
  let excerpt = ''
  let inToc = false
  for (const block of parser.parse(markdown).children) {
    if (block.type === 'heading') {
      const heading = block.children.map(plainText).join('').trim()
      inToc = /^(目录|文章目录|toc|table of contents)$/i.test(heading)
      continue
    }
    if (inToc && block.type === 'list') continue
    const text = plainText(block).replace(/\s+/g, ' ').trim()
    if (!text || /^\[toc\]$/i.test(text)) continue
    inToc = false
    excerpt += (excerpt ? ' ' : '') + text
    if (excerpt.length > limit) {
      const chars = Array.from(excerpt)
      if (chars.length > limit) return chars.slice(0, limit).join('').trimEnd() + '…'
    }
  }

  return excerpt
}
