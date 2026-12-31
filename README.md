# 谌 · 开发笔记

个人博客，基于 Next.js 16 静态导出 + GitHub Pages 部署。

## 技术栈

- **框架**：Next.js 16（App Router、`output: 'export'` 静态导出）
- **部署**：GitHub Actions → GitHub Pages（`/blog` 子路径）
- **文章格式**：Markdown + frontmatter，图表用 Mermaid
- **样式**：Tailwind CSS 4（oklch 配色），正文自托管思源黑体
- **阅读体验**：代码高亮（rehype-highlight）、图片灯箱、站内搜索、右侧目录
- **后台管理**：Flutter 3 桌面端（Windows / macOS / Linux）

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
├── desktop/                 # 桌面管理端（Flutter）
│   └── lib/src/             # 文章树、编辑器、站点配置、git 发布
└── .github/workflows/
    ├── deploy.yml           # 站点构建与 Pages 部署
    └── build-desktop.yml    # 桌面端 macOS / Windows 矩阵构建
```

## 文章格式

```markdown
---
title: 文章标题
slug: ascii-slug-for-url
summary: 摘要
date: 2026-10-15
tags: [tag1, tag2]
dir: android/framework
---

正文内容...
```

- `slug`：ASCII 字符，用于 URL（GitHub Pages 不支持中文文件名）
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

Flutter 桌面端用于管理文章和站点配置，直接读写本仓库文件，发布时调用 `git`：

```bash
cd desktop
flutter pub get
flutter run -d windows   # 或 macos / linux
```

release 编译与产物：

```bash
cd desktop
flutter build windows --release   # 或 flutter build macos --release
```

- Windows：`desktop/build/windows/x64/runner/Release/`
- macOS：`desktop/build/macos/Build/Products/Release/Blog Admin.app`

编辑器里的「分类 dir」写入 frontmatter，文件本身始终留在树中所在目录；拖拽只移动文件，不改分类。

仓库定位顺序：环境变量 `BLOG_REPO` → 上次选择的目录（`~/.blog_admin.json`）→ 当前目录向上查找 → 可执行文件向上查找；都失败时可在界面里手动选择仓库根目录。

打 `v*` tag 会触发 [build-desktop.yml](.github/workflows/build-desktop.yml) 的 macOS / Windows 矩阵构建。

## License

MIT
