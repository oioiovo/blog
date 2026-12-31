import ReactMarkdown from 'react-markdown'
import remarkGfm from 'remark-gfm'
import rehypeHighlight from 'rehype-highlight'
import { Mermaid } from './mermaid'
import { ArticleLightbox } from './article-lightbox'
import { dedupeId, getShortHash } from '@/lib/posts-utils'

function languageOf(className: string) {
  return /language-([\w+-]+)/.exec(className)?.[1] ?? ''
}

/** Flatten rendered heading children back to plain text so the id matches the TOC */
function toText(node: React.ReactNode): string {
  if (typeof node === 'string' || typeof node === 'number') return String(node)
  if (Array.isArray(node)) return node.map(toText).join('')
  if (node && typeof node === 'object' && 'props' in node) {
    const props = (node as { props: { children?: React.ReactNode; alt?: string } }).props
    return toText(props.children) || props.alt || ''
  }
  return ''
}

export function PostBody({ content }: { content: string }) {
  // 同标题重复出现时按顺序加后缀，保证与 extractToc 生成的 id 一致
  const headingIds = new Map<string, number>()
  return (
    <div className="flex flex-col gap-5 font-reading text-[16.5px] leading-[1.85]">
      <ArticleLightbox>
        <ReactMarkdown
          remarkPlugins={[remarkGfm]}
          rehypePlugins={[[rehypeHighlight, { ignoreMissing: true }]]}
          components={{
          h2: ({ children }) => {
            const id = dedupeId(getShortHash(toText(children)), headingIds)
            return (
              <h2 id={id} className="group mt-6 scroll-mt-20 text-xl font-semibold tracking-tight">
                <a
                  href={`#${id}`}
                  aria-label="本节锚点"
                  className="mr-2 font-mono text-sm font-normal text-primary/60 no-underline transition-colors hover:text-primary"
                >
                  {'##'}
                </a>
                {children}
              </h2>
            )
          },
          p: ({ children }) => <p className="text-pretty indent-[2em]">{children}</p>,
          a: ({ children, href }) => {
            // 站外链接新开标签页，站内锚点/相对路径保持当前页
            const external = typeof href === 'string' && /^https?:\/\//.test(href)
            return (
              <a
                href={href}
                className="text-primary underline underline-offset-2 hover:opacity-80"
                {...(external ? { target: '_blank', rel: 'noopener noreferrer' } : {})}
              >
                {children}
              </a>
            )
          },
          // 内容里的图片写 /images/...，部署到子路径时由这里补 basePath
          // eslint-disable-next-line @next/next/no-img-element
          img: ({ src, alt }) => (
            <img
              src={typeof src === 'string' && src.startsWith('/') ? `${process.env.NEXT_PUBLIC_BASE_PATH ?? ''}${src}` : src}
              alt={alt ?? ''}
              data-zoomable
              role="button"
              tabIndex={0}
              className="mx-auto my-2 block h-auto max-w-full cursor-zoom-in rounded-lg border border-border transition-opacity hover:opacity-90 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
            />
          ),
          code: ({ className, children }) => {
            // 行内代码：无语言标记且内容不含换行；其余交给 pre 处理
            const isInline = !className && typeof children === 'string' && !children.includes('\n')
            if (isInline) {
              return <code className="rounded bg-secondary px-1.5 py-0.5 font-mono text-[0.85em]">{children}</code>
            }
            return <code className={className}>{children}</code>
          },
          ul: ({ children }) => <ul className="list-disc pl-6 my-2 flex flex-col gap-1">{children}</ul>,
          ol: ({ children }) => <ol className="list-decimal pl-6 my-2 flex flex-col gap-1">{children}</ol>,
          blockquote: ({ children }) => (
            <blockquote className="my-2 border-l-2 border-accent py-1 pl-5 text-lg font-medium text-balance [&_p]:indent-0">
              {children}
            </blockquote>
          ),
          table: ({ children }) => (
            <div className="overflow-x-auto rounded-lg border border-border">
              <table className="w-full text-sm">{children}</table>
            </div>
          ),
          thead: ({ children }) => <thead className="bg-secondary">{children}</thead>,
          th: ({ children }) => <th className="px-4 py-2 text-left font-medium">{children}</th>,
          td: ({ children }) => <td className="border-t px-4 py-2">{children}</td>,
          pre: ({ children }) => {
            const codeEl = children as React.ReactElement<{ className?: string; children?: React.ReactNode }>
            const className = codeEl?.props?.className ?? ''
            const lang = languageOf(className)
            const code = String(codeEl?.props?.children ?? '')

            if (lang === 'mermaid') {
              return <Mermaid chart={code} />
            }

            return (
              <figure className="overflow-hidden rounded-lg border border-border bg-card">
                <figcaption className="border-b border-border bg-secondary px-4 py-1.5 font-mono text-xs text-muted-foreground">
                  {lang}
                </figcaption>
                <pre className="overflow-x-auto p-4 font-mono text-sm leading-relaxed">{children}</pre>
              </figure>
            )
          },
          }}
        >
          {content}
        </ReactMarkdown>
      </ArticleLightbox>
    </div>
  )
}
