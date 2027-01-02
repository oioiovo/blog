import assert from 'node:assert/strict'
import test from 'node:test'
import { postSummary } from '../lib/post-summary.ts'

test('空正文不生成占位摘要', () => {
  assert.equal(postSummary('  '), '')
})

test('忽略标题、目录、代码块和图片，保留段落文字', () => {
  const source = [
    '# 标题', '', '## 目录', '', '1. [第一节](#a)', '2. 第二节', '',
    '## 第一节', '', '~~~js', 'const hidden = true', '~~~', '',
    '![图片](a.png)', '', '**实际内容** 和 [链接文字](https://example.org)。', '',
    '> 另一个段落'
  ].join('\n')
  assert.equal(postSummary(source), '实际内容 和 链接文字。 另一个段落')
  assert.equal(postSummary('# 标题\n\n![图片](a.png)'), '')
})

test('按 Unicode 字符截断，正文变化后同步更新', () => {
  const exact = '文'.repeat(99) + '🌿'
  assert.equal(postSummary(exact), exact)
  assert.equal(postSummary(exact + '继续'), exact + '…')
  assert.equal(postSummary('正文更新'), '正文更新')
})
