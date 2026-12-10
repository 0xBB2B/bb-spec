---
name: 05-readme-site
description: 五份 README、主页 site/、plugin.json 与 marketplace.json 的流程描述改成"选型在 /prd、字段在 /plan、决策留在 TECH.md"
---
# 说明文档跟上新流程

## 目标
仓库对外说明（五份 README、介绍主页、插件描述）讲的流程和新规程一致：技术选型和算法在 /prd 由用户选定，表、接口、数据格式、配置在 /plan 逐字段确认，技术决策留在 PRD 目录的 TECH.md。

## 业务规则（来源：PRD 03-tech-record-keep 约束 9；AGENTS.md 项目约束）
- 五份 README（`README.md`、`README.en.md`、`README.zh-TW.md`、`README.ja.md`、`README.ko.md`）章节结构和内容保持一致，同一次改动里一起改。
- 描述"PRD 只写为什么 / 新技术在 plan 前审批 / plan 执行完删除 / plan「新增技术」表"的段落改成新流程说法。
- 主页中英文文案成对修改（`site/app.js` 中文和英文两处、`site/index.html` 默认中文文案与 app.js 中文一致）。
- 插件描述 JSON 修改后应仍是合法 JSON。
- README 用半角标点的地方保持原文标点风格（README.md 用半角逗号分号，app.js 中文用全角）。

## 涉及文件
- `README.md`、`README.en.md`、`README.zh-TW.md`、`README.ja.md`、`README.ko.md` 修改
- `site/app.js`、`site/index.html` 修改
- `plugins/bb-spec-workflow/.claude-plugin/plugin.json`、`.claude-plugin/marketplace.json` 修改
- `tests/plan-confirm-wording.test.sh`、`tests/homepage.test.sh` 修改（断言旧文案的项改为断言新文案）

## 成品定义

### README.md（中文）逐行替换，行号以改前为准
- 47 行「代码是唯一事实来源,PRD 只写为什么;」改为「代码是唯一事实来源,PRD 只写为什么,同目录的 TECH.md 记技术决策和是谁定的;」
- 100 行「落盘 PRD + AGENTS.md 后请你读完批准需求,通过就自动跑 plan → exec → doc-update;要用新技术、plan 有技术变更时再停下请你确认」改为「需求对齐后请你选定技术选型和算法,落盘 PRD + TECH.md + AGENTS.md 后请你读完批准需求,通过就自动跑 plan → exec → doc-update;plan 有技术变更时再停下请你逐字段确认」
- 121 行「 ══► 自动衔接(引入新技术、plan 有技术变更或需设计裁决时停下)」改为「 ══► 自动衔接(plan 有技术变更、要用 TECH.md 以外的技术或需设计裁决时停下)」
- 148 行「;要引入新技术时先问你,plan 里新增或修改表结构、接口、数据格式、配置时再请你确认一次」改为「;落盘前先列出技术选型和算法的候选与推荐请你逐项选定(选中新技术即同意引入),结果连同决策人(用户指定 / 用户采纳 AI 建议)写进 PRD 目录的 TECH.md;plan 里新增或修改表结构、接口、数据格式、配置时再请你逐字段确认一次」
- 154 行「PRD 只回答「为什么」」改为「PRD 只回答「为什么」,技术决策查同目录的 TECH.md」
- 161 行整行改为「   - 由 `/prd` 自动调用;只用项目已在用的和 TECH.md 里定下的技术与算法,超出时停下请你选定并写进 TECH.md;plan 新增或修改表结构、接口、数据格式、配置(技术变更)时,把每项的字段逐行列在简报里(修改的标出旧 → 新)请你逐字段确认后再跑 `/exec`,没有技术变更就直接跑 `/exec`」
- 164 行「plan 只在执行期间存在,全部完成后由 `/exec` 删除,避免和 PRD 重复」改为「plan 只在执行期间存在,全部完成后由 `/exec` 删除,避免和 PRD 重复;删除前把确认过的表、接口、数据格式、配置原文搬进 TECH.md 留档」
- 170 行「引入新技术受 plan 已批准的「新增技术」表约束」改为「引入新技术以 TECH.md 里定下的为界」
- 187 行「(有哪些模块、各在哪、怎么协作,数据表与 API 只写概览)」改为「(有哪些模块、各在哪、怎么协作,数据表与 API 只写概览,另有「技术栈和算法」一节只写名字)」
- 261 行「(`/plan` 阶段批准的「新增技术」表视为已批准)」改为「(在 `/prd` 技术方案讨论里选定、写进 TECH.md 的视为已批准)」

### README.en.md 逐行替换（行号以改前为准）
- 47：「the PRD only records why;」→「the PRD only records why and the TECH.md beside it records each tech decision and who made it;」
- 100：「writes the PRD + AGENTS.md for you to read and approve the requirement, then it auto-runs plan → exec → doc-update, pausing for your confirmation on new tech or plan tech changes」→「once aligned you pick the tech stack and algorithms, then it writes the PRD + TECH.md + AGENTS.md for you to read and approve the requirement and auto-runs plan → exec → doc-update, pausing for field-by-field confirmation on plan tech changes」
- 121：「(pauses for new tech, plan tech changes, or design calls)」→「(pauses for plan tech changes, tech outside TECH.md, or design calls)」
- 149：「new tech is confirmed with you first, and any new or changed table schema, API, data format or config in the plan is confirmed once」之前的「new tech is confirmed with you first」改为「before writing, it lists candidates and a recommendation for each tech-stack and algorithm decision for you to pick (picking new tech approves it), and records the picks with who decided (user-specified / user adopted AI suggestion) in TECH.md in the PRD folder」，该行后半句中「is confirmed once」改为「is confirmed field by field」
- 155：「— the PRD only answers "why"」→「— the PRD only answers "why", and tech decisions live in TECH.md beside it」
- 162：整句改为「   - Auto-invoked by `/prd`; it uses only tech already in the project and tech and algorithms settled in TECH.md, and stops to have you pick anything beyond that, writing it into TECH.md; when the plan adds or changes a table schema, API, data format or config (a tech change), the summary lists every field of each item line by line (changes shown as old → new) for you to confirm before running `/exec`, and with no tech change it runs `/exec` straight」
- 165：句末追加「; before deleting, the confirmed table, API, data format and config definitions are moved into TECH.md」
- 171：「new tech capped by the plan's approved new-tech table」→「new tech capped by what TECH.md settled」
- 188：「(which modules exist, where they live, how they work together; tables and APIs as an overview only)」→「(which modules exist, where they live, how they work together; tables and APIs as an overview only, plus a "Tech stack and algorithms" section with names only)」
- 262：「(the new-tech table approved during `/plan` counts)」→「(anything picked in the `/prd` tech discussion and written into TECH.md counts)」

### README.zh-TW.md / README.ja.md / README.ko.md
与 README.md 同位置（zh-TW 行号同 README.md；ja、ko 行号同 README.en.md）按中文版的意思翻译替换，每处都出现字面 `TECH.md`（第 47、100、148/149、154/155、161/162、164/165、170/171、261/262 行附近对应段落），121/121 行改成"plan 有技术变更、要用 TECH.md 以外的技术或需设计裁决时停下"的对应译文，187/188 行加"「技术栈和算法」一节只写名字"的对应译文。用词沿用该语言版本已有的译法（如 zh-TW「技術」「核可」）。

### `site/app.js` 与 `site/index.html`
| 位置 | 中文新文案 | 英文新文案 |
|---|---|---|
| problems 第 3 条正文（app.js 15 / 55 行，index.html 35 行） | 代码是唯一事实来源，PRD 只写为什么，TECH.md 记技术决策和是谁定的。每个 commit 带需求标记，从功能能找到代码，从函数能查回当时的需求与取舍。 | Code is the single source of truth, the PRD only records why, and TECH.md records each tech decision and who made it. Every commit carries a requirement trailer, so you can go from a feature to its code and from a function back to the requirement and trade-offs behind it.（英文第二句保持改前原文不动） |
| pipeLead（app.js 18 / 58 行，index.html 40 行） | 你选定技术选型和算法、读完 PRD 批准需求；plan 里新增或修改表结构、接口、数据格式、配置时再逐字段确认一次，其余自动跑完。/git-push 由你手动触发。 | You pick the tech stack and algorithms, then read the PRD and approve the requirement. Any new or changed table schema, API, data format or config is confirmed field by field once the plan is done; everything else runs on its own. /git-push is triggered by you. |
| stages /prd（app.js 20 / 60 行，index.html 对应节点） | 质疑、澄清、拆解，请你选定技术选型和算法，落盘 PRD 和 TECH.md，请你读完确认。 | Challenge, clarify, break down, have you pick the tech stack and algorithms, then write the PRD and TECH.md for you to read and confirm. |
| stages /plan（app.js 21 / 61 行，index.html 44 行） | 把 PRD 变成函数级实施计划。只用 TECH.md 定下的技术和算法；新增或修改表结构、接口、数据格式、配置时，逐字段列出请你确认。 | Turns the PRD into a function-level plan using only the tech and algorithms settled in TECH.md, and lists every field of any new or changed table schema, API, data format or config for you to confirm. |

英文 problems 第 3 条：改前原文中「Code is the single source of truth and the PRD only records why.」整句替换为表中英文第一句，其余不动。

### 插件描述
- `.claude-plugin/marketplace.json` 中「→ 自动 plan（新技术、技术变更先请用户确认）→」改为「，技术选型和算法由用户选定并记进 TECH.md）→ 自动 plan（技术变更逐字段请用户确认）→」，并把它前面的「用户批准需求）」改为「用户批准需求」（即整段为「prd（质疑→澄清→拆解，落盘 PRD + AGENTS.md 项目约束，用户批准需求，技术选型和算法由用户选定并记进 TECH.md）→ 自动 plan（技术变更逐字段请用户确认）→」）。
- `plugins/bb-spec-workflow/.claude-plugin/plugin.json` 中「prd 需求入口（质疑→澄清→拆解，落盘 PRD + AGENTS.md 项目约束，用户批准需求）→ 自动 plan 实施计划（新技术、技术变更先请用户确认）→」改为「prd 需求入口（质疑→澄清→拆解，落盘 PRD + AGENTS.md 项目约束，用户批准需求，技术选型和算法由用户选定并记进 TECH.md）→ 自动 plan 实施计划（技术变更逐字段请用户确认）→」。

## 函数清单
### 文档与站点文件（无函数）
| 位置 | 职责 |
|---|---|
| 五份 README、site、两个 JSON | 照成品逐处替换 |

## 协作关系
文案描述的是 01–04 改后的规程行为，无代码调用。

## 验证方式
- 测试入口：`bash tests/plan-confirm-wording.test.sh`、`bash tests/homepage.test.sh`、`bash tests/readme-structure.test.sh`、`bash tests/validate.sh`
- 测试输入：上列文件
- 预期结果：
- [ ] README.md 含 `落盘 PRD + TECH.md + AGENTS.md 后请你读完批准需求`、` ══► 自动衔接(plan 有技术变更、要用 TECH.md 以外的技术或需设计裁决时停下)`、`写进 PRD 目录的 TECH.md`、`(在 \`/prd\` 技术方案讨论里选定、写进 TECH.md 的视为已批准)`；五份 README 都不含 `新增技术」表`、`new-tech table`、`要引入新技术时先问你`、`要**引入新技术**时在写 plan 前停下`
- [ ] 五份 README 每份 `TECH.md` 出现不少于 6 次；章节结构测试通过
- [ ] app.js、index.html 含表中中文新文案，app.js 含英文新文案；不含 `要用新技术时先问你`、`New tech is confirmed with you before the plan is written`、`Asks before bringing in new tech`
- [ ] 两个 JSON 含新描述片段 `技术选型和算法由用户选定并记进 TECH.md` 与 `技术变更逐字段请用户确认`，不含 `新技术、技术变更先请用户确认`，仍是合法 JSON
- [ ] 全部 tests 通过
