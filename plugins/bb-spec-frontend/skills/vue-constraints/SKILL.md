---
name: vue-constraints
description: 前端技术栈约束——默认 Vue 3 + TS + Vite + Tailwind；bun 是默认包管理器（新项目默认，引入前经用户批准），既有项目跟随 lockfile 不迁移。触发：新建前端项目；编辑 package.json/vite.config/tailwind.config/.vue/.ts/.tsx；用户提到前端/vue/vite/tailwind。跳过：纯后端/CLI/工具项目；用户明确说用 React/Nuxt/Svelte 等。
user-invocable: false
---

# 前端技术栈约束

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- 新技术清单：`version-policy` skill 规定的清单，引入项目里原来没有的技术前逐项列出，请用户批准。
- lockfile：包管理器记录依赖确切版本的文件，如 `bun.lock`、`package-lock.json`。

适用于所有前端项目：新建项目、为既有项目添加功能、升级或迁移工具链。

## 默认技术栈

Claude 不得以个人偏好偏离默认栈；用户否决默认栈中的哪一项，就按用户的选择换掉。

新建前端项目时，下表默认选择是 Claude 的首选推荐。它们对新项目都是新技术：引入前应按 `version-policy` skill 的新技术清单逐项列出（来源标"插件默认栈"），用户批准后才能用。

| 维度 | 默认选择 | 默认不用 | 原因 |
|---|---|---|---|
| 框架 | Vue 3 | Vue 2 | Vue 2 已 EOL，Composition API 是主流 |
| 语言 | TypeScript | 纯 JavaScript（`.js` / `.jsx`，无类型） | 类型安全、IDE 体验、重构友好 |
| 构建工具 | Vite | 直接配置 webpack / rollup | HMR 速度、配置复杂度、开箱即用 |
| CSS | Tailwind CSS（优先使用 utility class） | styled-components / emotion / 纯手写 SCSS 体系 | 设计系统一致性、原子类心智模型 |
| 包管理器 | bun（新项目默认；既有项目按「包管理器：bun 默认，既有项目跟随 lockfile」一节判定） | npm / yarn / pnpm（新项目） | 速度、统一工具链 |

- 「默认不用」一列 Claude 不主动写、不主动提议（用户在新技术清单里另选的除外）；用户否决默认项、点名要用它们时，按用户的选择。
- Claude 不主动写 Vue 2 / Options API 风格新代码（既有项目维护、用户在新技术清单里另选的除外）。
- `*.vue` 文件 `<script>` 应带 `lang="ts"`（用户在新技术清单里另选纯 JavaScript 的除外）。
- 如确需引入额外方案，应按 `version-policy` 的新技术清单列出、经用户批准，并在 PR 描述中写明：
  - 业务上的必要性
  - 评估过的替代方案与放弃原因

## 包管理器：bun 默认，既有项目跟随 lockfile

按 lockfile 判定：

| 项目状态 | 包管理器 |
|---|---|
| 新建项目 | bun（默认，引入前按 version-policy 列清单经用户批准） |
| 既有项目，有 `bun.lock` / `bun.lockb` | bun（强制） |
| 既有项目，无任何 lockfile | bun（默认；对这个项目是新技术，引入前按 version-policy 列清单经用户批准） |
| 既有项目，有 `package-lock.json` | npm（跟随，不强制迁移） |
| 既有项目，有 `yarn.lock` | yarn（跟随，不强制迁移） |
| 既有项目，有 `pnpm-lock.yaml` | pnpm（跟随，不强制迁移） |

- 既有项目以仓库内现存 lockfile 为唯一判定依据：用什么 lockfile，就用什么工具，不得混用（如在 npm 项目里跑 `bun add`，会产生第二份 lockfile）。
- 多种 lockfile 并存时属于异常状态，用 AskUserQuestion 让用户选以哪个为准（选项 = 现存各 lockfile 对应工具：bun.lock→bun / package-lock.json→npm / yarn.lock→yarn / pnpm-lock.yaml→pnpm），确认后删除其余。
- 在 bun 管理的项目（含用户批准用 bun 的新建项目）中，不得用 `npm` / `yarn` / `pnpm`：

- ❌ `npm install <pkg>` / `npm run <script>` / `npx <cmd>`
- ❌ `yarn add <pkg>` / `yarn <script>` / `yarn dlx <cmd>`
- ❌ `pnpm add <pkg>` / `pnpm <script>` / `pnpm dlx <cmd>`

lockfile 的提交：

- bun 项目：应提交 `bun.lock`（旧版 bun 为 `bun.lockb`）进版本控制，不得混存 `package-lock.json` / `yarn.lock` / `pnpm-lock.yaml`（发现立即删除）。
- 非 bun 既有项目：应保留其原有 lockfile，不得删除或替换为 `bun.lock`。

用户说 "`npm install X`" / "`yarn add X`" / "`pnpm add X`" 时：

```
bun 管理的项目
    → 改用 `bun add X`；X 是项目里原来没有的新技术时，先按 `version-policy` 的新技术清单列出、弹窗请用户批准，同意后再执行
    → 在回复中简短提示一次（不重复唠叨）："已使用 bun 替代，按前端规范"
跟随既有 lockfile 的项目（npm / yarn / pnpm）
    → 直接按项目现有工具执行，不做纠正
```

## 与其他规范的协作

- 依赖版本选择：所有新增 / 升级依赖时，版本号选择应遵循 `version-policy` skill（先查官方最新版本，不凭记忆填写）。
- TypeScript 函数注释：遵循 JSDoc/TSDoc 风格，使用用户的工作语言。
- Git 工作流：前端项目同样遵循 `git-workflow` skill（分支策略等）。

## 新建项目脚手架命令

新建项目时推荐使用 Vite 官方脚手架：

```bash
# 创建 Vue 3 + TS 项目
bun create vite@latest <project-name> -- --template vue-ts

# 进入项目并安装依赖
cd <project-name>
bun install

# 添加 Tailwind CSS（按官方 Vite 集成指南）
bun add -d tailwindcss @tailwindcss/vite
# 后续配置 vite.config.ts 与全局 css，详见 https://tailwindcss.com/docs/installation/using-vite

# 启动 dev server
bun run dev
```

实际依赖版本号应按 `version-policy` skill 要求先查官方最新版本再写入，不得凭记忆。

## 自检清单

新建前端项目或为前端项目添加依赖前，对照以下清单：

- [ ] 默认栈各项已列进新技术清单（来源标"插件默认栈"），用户已批准
- [ ] 技术栈与用户批准的新技术清单一致（没有另选时：框架 Vue 3、语言 TypeScript、构建工具 Vite、CSS 方案 Tailwind CSS）
- [ ] 包管理器符合「包管理器：bun 默认，既有项目跟随 lockfile」一节的判定表（新项目按用户批准的清单；既有项目跟随现存 lockfile）
- [ ] lockfile 唯一：bun 项目仅 `bun.lock` 已提交；非 bun 既有项目保留原 lockfile 未被替换
- [ ] 偏离默认栈的部分已与用户确认并写明原因
