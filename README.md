# 谌 · 开发笔记

个人博客，基于 Next.js 16 + GitHub Pages 静态部署。

## 技术栈

- **框架**：Next.js 16 (App Router, Turbopack)
- **部署**：GitHub Actions → GitHub Pages
- **文章格式**：Markdown + frontmatter
- **样式**：Tailwind CSS 4 (oklch 配色)
- **图表**：Mermaid
- **后台管理**：Flutter 3 桌面端（Windows / macOS / Linux）

## 项目结构

```
├── app/                    # Next.js 路由
│   ├── page.tsx            # 首页
│   ├── posts/              # 文章列表与详情
│   └── about/              # 关于页
├── components/              # React 组件
├── content/
│   ├── posts/              # 文章 (按目录组织)
│   │   └── <分类>/<slug>.md
│   └── README.md           # 关于页自我介绍
├── config/
│   ├── site.json           # 站点信息
│   ├── about.json          # 技术栈与经历
│   └── projects.json       # 开源项目
├── lib/                    # 工具函数
├── public/
│   └── images/             # 图片资源
└── desktop/                # 桌面管理端源码（Flutter）
    └── lib/src/            # 文章树、编辑器、站点配置、git 发布
```

## 文章格式

```markdown
---
title: 文章标题
slug: ascii-slug-for-url
summary: 摘要
date: 2026-10-15
tags: [tag1, tag2]
---

正文内容...
```

- `slug`：ASCII 字符，用于 URL（GitHub Pages 不支持中文文件名）
- `summary`：显示在文章列表和 meta description

## 本地开发

```bash
pnpm install
pnpm dev
```

访问 http://localhost:3000/blog/

## 部署

推送到 `main` 分支自动触发 GitHub Actions 构建并部署到 GitHub Pages。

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

仓库定位顺序：环境变量 `BLOG_REPO` → 上次选择的目录（`~/.blog_admin.json`）→ 当前目录向上查找 → 可执行文件向上查找；都失败时可在界面里手动选择仓库根目录。

打 `v*` tag 会触发 [build-desktop.yml](.github/workflows/build-desktop.yml) 的 macOS / Windows 矩阵构建。

## License

MIT
