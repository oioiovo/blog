import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import test from 'node:test'
import { fileURLToPath } from 'node:url'
import matter from 'gray-matter'

test('同名文章获得独立 ID 并保留已有内容', (t) => {
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'blog-cli-'))
  t.after(() => fs.rmSync(cwd, { recursive: true, force: true }))
  const posts = path.join(cwd, 'content', 'posts')
  const old = path.join(posts, 'notes', 'old.md')
  fs.mkdirSync(path.dirname(old), { recursive: true })
  fs.writeFileSync(old, '---\nslug: legacy\n---\nbody')
  const title = '中文: "例子" #1'
  const script = fileURLToPath(new URL('./new-post.mjs', import.meta.url))
  for (let i = 0; i < 2; i++) {
    execFileSync(process.execPath, [script, title, 'android/framework'], { cwd })
  }
  const files = fs.readdirSync(posts).filter(file => file.endsWith('.md'))
  assert.equal(files.length, 2)
  for (const file of files) {
    const { data } = matter(fs.readFileSync(path.join(posts, file), 'utf8'))
    assert.match(data.slug, /^[a-z0-9]{12}$/)
    assert.equal(file, data.slug + '.md')
    assert.equal(data.title, title)
    assert.equal(data.summary, undefined)
    assert.equal(data.dir, 'android/framework')
  }
  assert.equal(fs.readFileSync(old, 'utf8'), '---\nslug: legacy\n---\nbody')
})
