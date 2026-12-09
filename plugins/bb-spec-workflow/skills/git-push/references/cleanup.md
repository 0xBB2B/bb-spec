> 用在 /git-push 第 8 步：合并后按普通模式或 worktree 模式清理本地与远程分支。

## 用词

- **常驻服务**：dev server、watch、`tail -f` 这类不会自己结束、由主窗口用后台方式启动的进程。
- 应 = 必须做；不得 = 禁止做；可 = 允许做。

### 先处理常驻服务（两种模式都先做）

处理对象：本会话里主窗口从本仓库目录（worktree 模式为当前 worktree 目录）用后台方式启动、现在还在运行的常驻服务。`/git-push` 一般在 `/exec` 结束后单独运行，这些服务多半是 `/exec` 阶段开的，所以按本会话认。没有这样的服务 → 跳过这一段。

```
worktree 模式 → 在 `git worktree remove` 之前全部停掉，不问用户（目录马上要删，服务留着也没法正常运行）
普通模式     → 在 `git checkout main` 之前，逐个编号列出这些服务（启动命令、端口，不知道端口写"端口不明"、启动目录）
               用 AskUserQuestion 问「本会话开的 N 个常驻服务还在运行，要留下哪些？」，选项依次是"全部停掉"（说明：切回 main 后服务和当前代码对不上，标推荐）、"全部留下"（说明：留着接着用）
               用户在「其他」里填编号（如 `1,3`）时只留这几个，其余停掉
```

- 停服务：用 TaskStop 停掉要停的服务，只停主窗口自己启动的。停完对知道端口的服务确认端口已不在监听：先用 `command -v lsof` 确认有 lsof，再运行 `lsof -nP -iTCP:<端口> -sTCP:LISTEN`。

  ```
  无输出     → 算停掉
  有输出     → 端口还在监听
  没有 lsof → 记为「没法确认端口」
  ```

- `/git-push` 结束时的回复里写明停掉了哪些服务（启动命令），留下了哪些（启动命令和端口）；停了但端口还在监听或没法确认端口的，写进「待解决」。

### 普通模式（直接切分支）

```bash
rm -rf -- "<cache_dir>/quiz/<branch>"           # 删掉这个分支的题目清单；<cache_dir> 取 bbspec-paths.sh 输出（多仓库工作区在文档仓库目录下运行它取，只删一次），<branch> 里的 / 换成 __
git checkout main && git pull origin main
git rev-parse --abbrev-ref HEAD   # 确认在 main
git branch -D <branch>            # 用 -D：squash 合并在基线上生成新 commit，分支上的 commit 不在基线里，-d 会拒绝
# 探测远程分支是否存在再删
git ls-remote --exit-code --heads origin <branch> && git push origin --delete <branch>
git fetch -p                      # 裁剪远程引用
```

### worktree 模式

不得在 worktree 内 `git checkout main`：main 通常被主仓库占用，会报错。改为先回主仓库、移除 worktree、再删分支：

```bash
WT="$(git rev-parse --show-toplevel)"           # 当前 worktree 路径（移除前先取）
rm -rf -- "<cache_dir>/quiz/<branch>"           # 删掉这个分支的题目清单；<cache_dir> 取 bbspec-paths.sh 输出（多仓库工作区在文档仓库目录下运行它取，只删一次），<branch> 里的 / 换成 __
cd "$(git rev-parse --git-common-dir)/.." && pwd # 回到主仓库根
[ "$(git branch --show-current)" = main ] && git pull origin main  # 主仓库不在 main 时跳过 pull，并在输出里说明
git worktree remove "$WT"                        # 有未提交改动会拒绝——此时应已 commit+push
git branch -D <branch>                           # worktree 移除后才能删其分支
# 探测远程分支是否存在再删
git ls-remote --exit-code --heads origin <branch> && git push origin --delete <branch>
git fetch -p && git worktree prune               # 裁剪远程引用 + worktree 元数据
```
