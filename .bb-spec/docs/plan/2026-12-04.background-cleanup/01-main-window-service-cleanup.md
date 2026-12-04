---
name: 01-main-window-service-cleanup
description: /exec、/revise 收尾和 /git-push 清理时处理主窗口开的常驻服务，并加规程检查测试
---
# 主窗口收尾时处理常驻服务

## 目标
`/exec` 全部完成收尾、`/revise` 写完简报、`/git-push` 合并后清理时，主窗口用后台方式开的常驻服务要么被停掉，要么是用户明确选择留下的。

## 业务规则（来源：PRD 01-main-window-service-cleanup）
- `/exec` 全部完成收尾时，只处理本次 `/exec` 运行期间主窗口用后台方式启动、还在运行的常驻服务；运行之前就开着的不列、不停。单个 plan 模式完成一个 plan、阻塞停下时不处理。
- `/revise` 写完完成简报后（不是之前），按同样的范围（本次 `/revise` 运行期间）处理；被 `/exec`、`/git-push` 调用时不弹窗、不停，把清单交回调用方。
- 问法：先在正文逐个编号列出服务（启动命令、端口或"端口不明"、启动目录），再用 AskUserQuestion 问要留下哪些，选项依次是"全部停掉""全部留下"，用户在「其他」里填编号只留这几个。默认（推荐）全停。
- `/exec`、`/revise` 的服务问题和"无关发现"问题放进同一次 AskUserQuestion；"无关发现"不弹窗时只问服务问题；没有要处理的服务时不加这个问题。
- `/git-push`：按"本会话里主窗口从本仓库目录（worktree 模式为当前 worktree 目录）启动的"认服务。worktree 模式在 `git worktree remove` 之前全部停掉，不问；普通模式在 `git checkout main` 之前按上面的问法问。
- 停服务只停主窗口自己启动的，用 TaskStop；停完对知道端口的服务确认端口不再监听（先确认有 lsof，没有时记为「没法确认端口」）；停了但还在监听或没法确认的，写进弹窗后补发的那一段（`/git-push` 写进结束时回复的「待解决」）。
- `/exec` 收尾时选了处理无关发现、交 `/revise` 修的过程中又开了服务：`/revise` 把服务清单交回，`/exec` 等这一轮修完再问一次，只问这一轮新开的。
- 简报或结束时的回复里写明停掉了哪些、留下了哪些（命令和端口）。
- 决策理由：只有用户知道还要不要试用，所以问；worktree 目录马上被删，服务留着也没法运行，所以不问；`/git-push` 一般在 `/exec` 结束后单独运行，所以按本会话认。

## 涉及文件
- 修改 `plugins/bb-spec-workflow/skills/exec/SKILL.md`
- 修改 `plugins/bb-spec-workflow/skills/revise/references/brief.md`
- 修改 `plugins/bb-spec-workflow/skills/revise/references/unrelated-findings.md`
- 修改 `plugins/bb-spec-workflow/skills/git-push/references/cleanup.md`
- 新建 `tests/background-cleanup-rules.test.sh`（Test Agent 写）

`revise/SKILL.md` 正文已经 11,945 字节，上限是 12,000（`tests/skill-size.test.sh`），所以 `/revise` 的规定放进步骤 5 已经会读的 `references/brief.md`，正文不动。

## 成品定义（规程原文，原样落盘）

**A. `exec/SKILL.md` 步骤 4「全部执行 + 全部完成」一行**：把末尾的 `⑦ 按下方「无关发现」弹窗` 替换为：

```
⑦ 按下方「收尾时的常驻服务」和「无关发现」弹窗，两个问题都要问时放进同一次 AskUserQuestion
```

**B. `exec/SKILL.md` 在 `## 无关发现` 这一行之前插入一节**：

```markdown
## 收尾时的常驻服务

全部完成收尾时（步骤 4 的「全部执行 + 全部完成」），处理本次 `/exec` 运行期间主窗口用后台方式启动、现在还在运行的常驻服务；运行 `/exec` 之前就开着的服务不列、不停。单个 plan 模式完成一个 plan、阻塞停下时不处理，后面可能还要用这些服务。

- 没有这样的服务 → 第 ⑦ 步不加这个问题
- 有 → 在完成简报后面逐个编号列出（启动命令、端口，不知道端口写"端口不明"、启动目录），第 ⑦ 步用 AskUserQuestion 问「本次开的 N 个常驻服务还在运行，要留下哪些？」，选项依次是"全部停掉"（说明：停掉后不再占用端口和内存，标推荐）、"全部留下"（说明：留着接着试用）；用户在「其他」里填编号（如 `1,3`）时只留这几个，其余停掉。和「无关发现」的问题放进同一次 AskUserQuestion；「无关发现」不弹窗时只问这一个问题
- 停服务：用 TaskStop 停掉要停的服务，只停主窗口自己启动的；停完对知道端口的服务确认端口已不在监听：先用 `command -v lsof` 确认有 lsof，再运行 `lsof -nP -iTCP:<端口> -sTCP:LISTEN`，没有输出才算停掉；没有 lsof 时记为「没法确认端口」
- 弹窗之后补发一段「常驻服务」：停掉了哪些（启动命令），留下了哪些（启动命令和端口），停了但端口还在监听或没法确认端口的（启动命令和端口）
```

**B2. `exec/SKILL.md`「## 无关发现」一节里「**选中的**」那一条**：行末 `只问新的` 之后追加（同一行）：

```
；revise 交回的常驻服务清单，等这一轮修完按「收尾时的常驻服务」再问一次，只问这一轮新开的
```

**C. `revise/references/brief.md` 文件末尾追加**：

```markdown

**收尾时的常驻服务**：写完简报后，处理本次 `/revise` 运行期间主窗口用后台方式启动、现在还在运行的常驻服务；运行 `/revise` 之前就开着的服务不列、不停。没有这样的服务 → 跳过这一段。

- 用户直接调用 `/revise` 时：在简报后面逐个编号列出这些服务（启动命令、端口，不知道端口写"端口不明"、启动目录），用 AskUserQuestion 问「本次开的 N 个常驻服务还在运行，要留下哪些？」，选项依次是"全部停掉"（说明：停掉后不再占用端口和内存，标推荐）、"全部留下"（说明：留着接着试用）；用户在「其他」里填编号（如 `1,3`）时只留这几个，其余停掉。和「无关发现」的问题放进同一次 AskUserQuestion；「无关发现」不弹窗时只问这一个问题
- 被 `/exec`、`/git-push` 调用时（本次 `/revise` 是它们的某一步用 Skill 工具调起的）：不弹窗、不停服务，把这些服务的清单写在简报后面交回调用方
- 停服务：用 TaskStop 停掉要停的服务，只停主窗口自己启动的；停完对知道端口的服务确认端口已不在监听：先用 `command -v lsof` 确认有 lsof，再运行 `lsof -nP -iTCP:<端口> -sTCP:LISTEN`，没有输出才算停掉；没有 lsof 时记为「没法确认端口」
- 弹窗之后补发一段「常驻服务」：停掉了哪些（启动命令），留下了哪些（启动命令和端口），停了但端口还在监听或没法确认端口的（启动命令和端口）
```

**D. `revise/references/unrelated-findings.md`**：在「**用户直接调用时弹一次窗**」那一条的末尾（`只有「要另开需求的」有内容 → 不弹窗` 之后）追加：

```
。这一问和完成简报规定的「收尾时的常驻服务」问题放进同一次 AskUserQuestion
```

**E. `git-push/references/cleanup.md`**：在第一行引用说明之后、`### 普通模式（直接切分支）` 之前插入：

```markdown

### 先处理常驻服务（两种模式都先做）

处理对象：本会话里主窗口从本仓库目录（worktree 模式为当前 worktree 目录）用后台方式启动、现在还在运行的常驻服务。`/git-push` 一般在 `/exec` 结束后单独运行，这些服务多半是 `/exec` 阶段开的，所以按本会话认。没有这样的服务 → 跳过这一段。

- worktree 模式：在 `git worktree remove` 之前全部停掉，不问用户——目录马上要删，服务留着也没法正常运行
- 普通模式：在 `git checkout main` 之前，逐个编号列出这些服务（启动命令、端口，不知道端口写"端口不明"、启动目录），用 AskUserQuestion 问「本会话开的 N 个常驻服务还在运行，要留下哪些？」，选项依次是"全部停掉"（说明：切回 main 后服务和当前代码对不上，标推荐）、"全部留下"（说明：留着接着用）；用户在「其他」里填编号（如 `1,3`）时只留这几个，其余停掉
- 停服务：用 TaskStop 停掉要停的服务，只停主窗口自己启动的；停完对知道端口的服务确认端口已不在监听：先用 `command -v lsof` 确认有 lsof，再运行 `lsof -nP -iTCP:<端口> -sTCP:LISTEN`，没有输出才算停掉；没有 lsof 时记为「没法确认端口」
- `/git-push` 结束时的回复里写明停掉了哪些服务（启动命令），留下了哪些（启动命令和端口）；停了但端口还在监听或没法确认端口的，写进「待解决」
```

## 函数清单
本 plan 只改规程文字，没有函数。测试脚本由 Test Agent 按下面的契约写。

## 协作关系
`exec/SKILL.md` 的新节被步骤 4 第 ⑦ 步引用；`revise/references/brief.md` 在 `/revise` 步骤 5 读；`git-push/references/cleanup.md` 在 `/git-push` 第 8 步读。

## 验证方式
- 测试入口：`bash tests/background-cleanup-rules.test.sh`（CI 按 `tests/*.sh` 自动跑）；写法沿用 `tests/script-runner-rules.test.sh` 的 `has` / `lacks` / `section_has` 与 `tests/lib/md.sh`
- 测试输入：仓库里的规程文件
- 预期结果（每条一个断言，全部通过时退出码 0）：
  - [ ] `exec/SKILL.md` 有 `## 收尾时的常驻服务` 一节，节内含：`本次 \`/exec\` 运行期间主窗口用后台方式启动`、`运行 \`/exec\` 之前就开着的服务不列、不停`、`阻塞停下时不处理`、`第 ⑦ 步不加这个问题`、`"全部停掉"`、`"全部留下"`、`放进同一次 AskUserQuestion`、`只停主窗口自己启动的`、`lsof -nP -iTCP:<端口> -sTCP:LISTEN`、`留下了哪些（启动命令和端口）`
  - [ ] `exec/SKILL.md` 含 `⑦ 按下方「收尾时的常驻服务」和「无关发现」弹窗`，不再含 `⑦ 按下方「无关发现」弹窗`
  - [ ] `revise/references/brief.md` 含：`**收尾时的常驻服务**`、`本次 \`/revise\` 运行期间主窗口用后台方式启动`、`不弹窗、不停服务，把这些服务的清单写在简报后面交回调用方`、`"全部停掉"`、`放进同一次 AskUserQuestion`、`lsof -nP -iTCP:<端口> -sTCP:LISTEN`
  - [ ] `revise/references/unrelated-findings.md` 含 `「收尾时的常驻服务」问题放进同一次 AskUserQuestion`
  - [ ] `git-push/references/cleanup.md` 含 `### 先处理常驻服务（两种模式都先做）`、`本会话里主窗口从本仓库目录`、`在 \`git worktree remove\` 之前全部停掉，不问用户`、`在 \`git checkout main\` 之前`、`"全部停掉"`、`lsof -nP -iTCP:<端口> -sTCP:LISTEN`；且 `### 先处理常驻服务` 出现在 `### 普通模式` 之前
  - [ ] `exec/SKILL.md` 的「## 无关发现」节含 `revise 交回的常驻服务清单，等这一轮修完按「收尾时的常驻服务」再问一次`
  - [ ] `exec/SKILL.md`「## 收尾时的常驻服务」节、`revise/references/brief.md`、`git-push/references/cleanup.md` 三处都含 `command -v lsof` 和 `没法确认端口`
  - [ ] `exec/SKILL.md`「## 收尾时的常驻服务」节与 `revise/references/brief.md` 都含 `停了但端口还在监听或没法确认端口的（启动命令和端口）`
  - [ ] `revise/references/brief.md` 与 `git-push/references/cleanup.md` 都含：`"全部留下"`、`端口不明`、`时只留这几个，其余停掉`、`只停主窗口自己启动的`、`留下了哪些（启动命令和端口）`
  - [ ] `git-push/references/cleanup.md` 含 `切回 main 后服务和当前代码对不上`，不含 `跑的还是分支上的旧代码`
  - [ ] `revise/SKILL.md` 不超过 12,000 字节（`bash tests/skill-size.test.sh` 仍通过）
