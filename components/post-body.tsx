import ReactMarkdown from 'react-markdown'
import remarkGfm from 'remark-gfm'
import rehypeHighlight from 'rehype-highlight'
import { Mermaid } from './mermaid'
import { getShortHash } from '@/lib/posts-utils'

function languageOf(className: string) {
  return /language-([\w+-]+)/.exec(className)?.[1] ?? ''
}

export function PostBody({ content }: { content: string }) {
  return (
    <div className="flex flex-col gap-5 text-base leading-loose">
      <ReactMarkdown
        remarkPlugins={[remarkGfm]}
        rehypePlugins={[[rehypeHighlight, { ignoreMissing: true }]]}
        components={{
          h2: ({ children }) => {
            const text = String(children)
            const id = getShortHash(text)
            return (
              <h2 id={id} className="group mt-6 scroll-mt-20 text-xl font-semibold tracking-tight">
                <a href={`#${id}`} className="flex items-baseline gap-2">
                  <span aria-hidden="true" className="font-mono text-sm text-primary/60 group-hover:text-primary">
                    {'##'}
                  </span>
                  {children}
                </a>
              </h2>
            )
          },
          p: ({ children }) => <p className="text-pretty">{children}</p>,
          a: ({ children, href }) => (
            <a href={href} className="text-primary underline underline-offset-2 hover:opacity-80">{children}</a>
          ),
          inlineCode: ({ children }) => (
            <code className="rounded bg-secondary px-1.5 py-0.5 font-mono text-[0.85em]">{children}</code>
          ),
          ul: ({ children }) => <ul className="list-disc pl-6 my-2 flex flex-col gap-1">{children}</ul>,
          ol: ({ children }) => <ol className="list-decimal pl-6 my-2 flex flex-col gap-1">{children}</ol>,
          blockquote: ({ children }) => (
            <blockquote className="my-2 border-l-2 border-accent py-1 pl-5 text-lg font-medium text-balance">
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
    </div>
  )
}
