// 由 app/icon.svg 的同一套几何生成 iOS 主屏图标（180×180 PNG，无第三方依赖）
import { deflateSync } from 'node:zlib'
import { writeFileSync } from 'node:fs'

const SIZE = 180
const SCALE = SIZE / 64
const SS = 4 // 每像素 4×4 超采样，用于抗锯齿

const BG = [0x11, 0x16, 0x1f]
const FG = [0xe4, 0xe8, 0xed]
const ACCENT = [0x43, 0x85, 0xe4]

const distToSegment = (px, py, ax, ay, bx, by) => {
  const dx = bx - ax
  const dy = by - ay
  const len2 = dx * dx + dy * dy
  const t = len2 === 0 ? 0 : Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / len2))
  const cx = ax + t * dx
  const cy = ay + t * dy
  return Math.hypot(px - cx, py - cy)
}

const inRoundRect = (px, py, x, y, w, h, r) => {
  const cx = Math.max(x + r, Math.min(px, x + w - r))
  const cy = Math.max(y + r, Math.min(py, y + h - r))
  return Math.hypot(px - cx, py - cy) <= r || (px >= x && px <= x + w && py >= y && py <= y + h)
}

// 64 单位设计稿 → 画面坐标
const chevron = [
  [18 * SCALE, 20 * SCALE],
  [30 * SCALE, 32 * SCALE],
  [18 * SCALE, 44 * SCALE],
]
const strokeRadius = (6 * SCALE) / 2
const cursor = { x: 36 * SCALE, y: 19 * SCALE, w: 11 * SCALE, h: 26 * SCALE, r: 2.5 * SCALE }

const hitChevron = (x, y) =>
  distToSegment(x, y, ...chevron[0], ...chevron[1]) <= strokeRadius ||
  distToSegment(x, y, ...chevron[1], ...chevron[2]) <= strokeRadius

const hitCursor = (x, y) => inRoundRect(x, y, cursor.x, cursor.y, cursor.w, cursor.h, cursor.r)

const raw = Buffer.alloc(SIZE * (SIZE * 3 + 1))
let offset = 0
for (let py = 0; py < SIZE; py++) {
  raw[offset++] = 0 // filter: none
  for (let px = 0; px < SIZE; px++) {
    let r = 0
    let g = 0
    let b = 0
    for (let sy = 0; sy < SS; sy++) {
      for (let sx = 0; sx < SS; sx++) {
        const x = px + (sx + 0.5) / SS
        const y = py + (sy + 0.5) / SS
        const color = hitCursor(x, y) ? ACCENT : hitChevron(x, y) ? FG : BG
        r += color[0]
        g += color[1]
        b += color[2]
      }
    }
    const samples = SS * SS
    raw[offset++] = Math.round(r / samples)
    raw[offset++] = Math.round(g / samples)
    raw[offset++] = Math.round(b / samples)
  }
}

const crcTable = Array.from({ length: 256 }, (_, n) => {
  let c = n
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1
  return c >>> 0
})
const crc32 = (buf) => {
  let c = 0xffffffff
  for (const byte of buf) c = crcTable[(c ^ byte) & 0xff] ^ (c >>> 8)
  return (c ^ 0xffffffff) >>> 0
}
const chunk = (type, data) => {
  const len = Buffer.alloc(4)
  len.writeUInt32BE(data.length)
  const body = Buffer.concat([Buffer.from(type, 'ascii'), data])
  const crc = Buffer.alloc(4)
  crc.writeUInt32BE(crc32(body))
  return Buffer.concat([len, body, crc])
}

const ihdr = Buffer.alloc(13)
ihdr.writeUInt32BE(SIZE, 0)
ihdr.writeUInt32BE(SIZE, 4)
ihdr[8] = 8 // bit depth
ihdr[9] = 2 // color type: truecolor
const png = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  chunk('IHDR', ihdr),
  chunk('IDAT', deflateSync(raw, { level: 9 })),
  chunk('IEND', Buffer.alloc(0)),
])

writeFileSync('app/apple-icon.png', png)
console.log(`app/apple-icon.png 已生成 ${SIZE}×${SIZE}，${png.length} 字节`)
