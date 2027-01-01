# 谌 · 开发笔记

个人博客，基于 Next.js 16 静态导出 + GitHub Pages 部署。

## 技术栈

- **框架**：Next.js 16（App Router、`output: 'export'` 静态导出）
- **部署**：GitHub Actions → GitHub Pages（`/blog` 子路径）
- **文章格式**：Markdown + frontmatter，图表用 Mermaid
- **样式**：Tailwind CSS 4（oklch 配色），正文自托管思源黑体
- **阅读体验**：代码高亮（rehype-highlight）、图片灯箱、站内搜索、右侧目录
- **后台管理**：[blog-tool](https://github.com/oioiovo/blog-tool) 桌面应用（Windows / macOS / Linux）

## 项目结构

```
├── app/                     # Next.js 路由
│   ├── page.tsx             # 首页
│   ├── posts/               # 文章列表与详情
│   ├── about/               # 关于页
│   ├── icon.svg             # 站点图标（文件约定，自动生成 favicon）
│   └── apple-icon.png
├── components/              # React 组件（搜索、灯箱、Mermaid、目录…）
├── content/
│   ├── posts/               # 文章，全部平铺，分类由 frontmatter 的 dir 决定
│   └── README.md            # 关于页自我介绍
├── config/
│   ├── site.json            # 站点信息
│   ├── about.json           # 技术栈与经历
│   └── projects.json        # 开源项目
├── lib/                     # 文章读取与工具函数
├── public/
│   └── images/posts/        # 文章配图，按 slug 分目录
├── scripts/
│   ├── new-post.mjs         # 命令行新建文章
│   └── gen-apple-icon.mjs   # 由 icon.svg 生成 apple-icon.png
└── .github/workflows/
    └── deploy.yml           # 站点构建与 Pages 部署
```

## 文章格式

```markdown
---
title: 文章标题
slug: "a7k9m2x8p4bn"
summary: 摘要
date: 2026-10-15
tags: [tag1, tag2]
dir: android/framework
---

正文内容...
```

- `slug`：新文章自动生成 12 位随机 ID，用作文件名和 URL 标识。旧文章保持原标识
- `summary`：显示在文章列表和 meta description
- `dir`：所属分类，驱动侧边栏分类树；缺省时回退到文件所在目录。文章文件平铺在 `content/posts/` 下，分类只由该字段表达，与文件位置解耦

## 本地开发

```bash
pnpm install
pnpm dev          # http://localhost:3000/ （basePath 仅在生产构建启用）
pnpm new-post "文章标题" "android/framework"   # 生成 content/posts/<slug>.md
pnpm build        # 静态导出到 out/
```

## 部署

推送到 `main` 自动触发 `deploy.yml`：`pnpm build` 导出 `out/` 并发布到 GitHub Pages（<https://oioiovo.github.io/blog/>）。生产构建自动启用 `basePath: /blog`。

## 桌面管理工具

桌面管理工具已迁至 [oioiovo/blog-tool](https://github.com/oioiovo/blog-tool)。首次启动会自动将本仓库克隆到应用数据目录，后续启动自动同步。上传草稿或发布前，请在应用中连接 GitHub。

工具支持本地版本、跨设备草稿和选择性发布。推送至本仓库的 `main` 分支会触发 GitHub Pages 部署。公开仓库的 `drafts` 分支也公开可见。

## License

MIT
