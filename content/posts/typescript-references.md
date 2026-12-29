---
slug: typescript-references
title: "参考文档"
summary: "TypeScript 基础 → tsconfig/编译器 → 类型声明/发布 → Node 包与 exports → 构建/运行工具 → m…"
date: 2026-08-04
tags: [TypeScript]
dir: frontend/typescript
---
TypeScript 基础 → tsconfig/编译器 → 类型声明/发布 → Node 包与 exports → 构建/运行工具 → monorepo/工作区。

1. TypeScript 官方文档（总览）
    - [https://www.typescriptlang.org/docs/](https://www.typescriptlang.org/docs/) — TypeScript 文档首页，包含入门、编译器、工具与进阶主题。

2. TypeScript Handbook（核心概念）
    - [https://www.typescriptlang.org/docs/handbook/intro.html](https://www.typescriptlang.org/docs/handbook/intro.html) — 手册入口，解释类型系统与语言特性。

3. tsc 与编译流程（命令行 / 编译器）
    - [https://www.typescriptlang.org/docs/handbook/compiler-cli.html](https://www.typescriptlang.org/docs/handbook/compiler-cli.html) — tsc 编译器和 CLI 使用说明（与 package.json 中的 build/typecheck 相关）。
    - [https://www.typescriptlang.org/docs/handbook/tsc.html](https://www.typescriptlang.org/docs/handbook/tsc.html) — tsc 常用模式与示例。

4. tsconfig.json 参考与 compilerOptions
    - [https://www.typescriptlang.org/tsconfig](https://www.typescriptlang.org/tsconfig) — tsconfig.json 参考页（如何配置输出目录、declaration、module、target 等关键选项）。
    - 重点阅读：compilerOptions（声明文件、module/target、outDir、composite/isolatedModules 等）。

5. TypeScript 声明文件（.d.ts）与发布类型信息
    - [https://www.typescriptlang.org/docs/handbook/declaration-files/introduction.html](https://www.typescriptlang.org/docs/handbook/declaration-files/introduction.html) — 声明文件基础。
    - [https://www.typescriptlang.org/docs/handbook/declaration-files/publishing.html](https://www.typescriptlang.org/docs/handbook/declaration-files/publishing.html) — 如何为 npm 包发布类型定义（与 package.json 的 "types" 字段相关）。

6. TypeScript 项目引用（Project References / monorepo 有用）
    - [https://www.typescriptlang.org/docs/handbook/project-references.html](https://www.typescriptlang.org/docs/handbook/project-references.html) — 多包/多子项目的构建与增量编译方法。

7. package.json（npm 官方文档）—— 包元数据与脚本
    - [https://docs.npmjs.com/cli/v9/configuring-npm/package-json](https://docs.npmjs.com/cli/v9/configuring-npm/package-json) — 解释 name, version, scripts, dependencies, devDependencies, files 等字段（与你提供的 package.json 完全对应）。

8. Node.js 关于包与导出（exports / 条件导出 / ESM）
    - [https://nodejs.org/api/packages.html](https://nodejs.org/api/packages.html) — package.json 的 exports/exports 条件、入口点、types 指向等（现代 Node.js 如何解析包）。
    - [https://nodejs.org/api/esm.html](https://nodejs.org/api/esm.html) — ESM（"type": "module"）相关说明与注意事项。
    - [https://nodejs.org/api/modules.html](https://nodejs.org/api/modules.html) — CommonJS 模块系统（对比参考）。

9. Node CLI 与内置测试运行器（你 package.json 中 test 用到）
    - [https://nodejs.org/api/cli.html#--import-module](https://nodejs.org/api/cli.html#--import-module) — CLI 的 --import（--import module）选项说明（用于预加载 tsx）。
    - [https://nodejs.org/api/test.html](https://nodejs.org/api/test.html) — Node 内置测试子系统（node --test 的用法与钩子）。

10. tsx（在你的 test 脚本中被预加载，让 Node 直接运行 TypeScript）
    - [https://github.com/esbuild-kit/tsx#readme](https://github.com/esbuild-kit/tsx#readme) — tsx 项目 README，说明如何用它在 Node 中直接运行/加载 TypeScript 文件。

11. 打包/构建器（可选，若你想了解替代 tsc 的打包器）
    - esbuild（极快的打包器）：[https://esbuild.github.io/](https://esbuild.github.io/)
    - Rollup（库打包常用）：[https://rollupjs.org/](https://rollupjs.org/)
    - Vite（应用/开发体验）：[https://vitejs.dev/](https://vitejs.dev/)

12. npm / Node 包发布指南（如何把包发布到 npm）
    - [https://docs.npmjs.com/creating-and-publishing-unscoped-public-packages](https://docs.npmjs.com/creating-and-publishing-unscoped-public-packages) — 发布流程与注意事项（即使你的包 private: true，这里仍有参考价值）。

13. Workspaces / Monorepo（与你的 packages/ 目录结构相关）
    - npm Workspaces: [https://docs.npmjs.com/cli/v9/using-npm/workspaces](https://docs.npmjs.com/cli/v9/using-npm/workspaces)
    - pnpm Workspaces: [https://pnpm.io/workspaces](https://pnpm.io/workspaces)
    - yarn Workspaces: [https://classic.yarnpkg.com/en/docs/workspaces/](https://classic.yarnpkg.com/en/docs/workspaces/)
