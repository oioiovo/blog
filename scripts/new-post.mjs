#!/usr/bin/env node
/**
 * 用法：pnpm new-post "文章标题" [dir]
 * 例：pnpm new-post "我的新文章" frontend/react
 */
import { randomInt } from 'node:crypto'
import matter from 'gray-matter'
import fs from 'node:fs'
import path from 'node:path'

const title = process.argv[2]?.trim()
const dir = process.argv[3] ?? 'notes'

if (!title) {
  console.error('用法：pnpm new-post "文章标题" [目录]')
  process.exit(1)
}

const posts = path.join(process.cwd(), 'content', 'posts')
const used = new Set()
function collectIds(folder) {
  for (const entry of fs.readdirSync(folder, { withFileTypes: true })) {
    const file = path.join(folder, entry.name)
    if (entry.isDirectory()) collectIds(file)
    if (!entry.isFile() || !entry.name.endsWith('.md')) continue
    const base = path.basename(entry.name, '.md').toLowerCase()
    const { data } = matter(fs.readFileSync(file, 'utf8'))
    used.add(base)
    used.add(String(data.slug || base.replace(/\s+/g, '-')).toLowerCase())
  }
}

fs.mkdirSync(posts, { recursive: true })
collectIds(posts)
const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789'
let slug
do {
  slug = Array.from({ length: 12 }, () => alphabet[randomInt(alphabet.length)]).join('')
} while (used.has(slug))

const today = new Date().toISOString().slice(0, 10)
const filename = path.join(posts, `${slug}.md`)

const template = `---
slug: ${JSON.stringify(slug)}
title: ${JSON.stringify(title)}
summary: 一句话摘要，显示在列表和首页。
date: ${today}
tags: []
dir: ${JSON.stringify(dir)}
---

在这里开始写。

## 小节标题

正文。
`

fs.writeFileSync(filename, template, { flag: 'wx' })
console.log(`已创建：${filename}`)
console.log('编辑后 push 即可发布。')
