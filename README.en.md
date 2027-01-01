<p align="center">
  <img src="./assets/banner.jpg" alt="bb-spec — A light-weight protocol for building trust" width="100%" />
</p>

<h1 align="center">📐 BB-Spec</h1>

<p align="center">
  <strong>A PRD-driven Claude Code pipeline that carries fuzzy requirements all the way to shipped code.</strong>
</p>

<p align="center">
  Every stage traceable, resumable, and adversarially verified — with companion stack-constraint suites for Go / Vue + bun / TDD / git discipline.
</p>

<p align="center">
  <a href="https://github.com/0xBB2B/bb-spec/actions/workflows/ci.yml?query=branch%3Amain"><img src="https://img.shields.io/github/actions/workflow/status/0xBB2B/bb-spec/ci.yml?branch=main&style=for-the-badge&logo=github&label=CI" alt="CI status" /></a>
  <a href="https://github.com/0xBB2B/bb-spec/releases"><img src="https://img.shields.io/github/v/release/0xBB2B/bb-spec?include_prereleases&style=for-the-badge&logo=github&color=blue" alt="GitHub release" /></a>
  <a href="https://github.com/0xBB2B/bb-spec/stargazers"><img src="https://img.shields.io/github/stars/0xBB2B/bb-spec?style=for-the-badge&color=yellow&logo=github" alt="GitHub Stars" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg?style=for-the-badge" alt="MIT License" /></a>
  <a href="https://docs.anthropic.com/en/docs/claude-code/overview"><img src="https://img.shields.io/badge/Claude%20Code-Plugin-D97757?style=for-the-badge&logo=anthropic&logoColor=white" alt="Claude Code Plugin" /></a>
  <a href="https://bb-spec.0xbb.me/"><img src="https://img.shields.io/badge/Homepage-bb--spec.0xbb.me-D97757?style=for-the-badge" alt="Homepage" /></a>
</p>

<p align="center">
  <a href="./README.md">简体中文</a> · <strong>English</strong> · <a href="./README.zh-TW.md">繁體中文</a> · <a href="./README.ja.md">日本語</a> · <a href="./README.ko.md">한국어</a>
</p>

<p align="center">
  <a href="#-what-problem-it-solves">Problem</a> ·
  <a href="#-install">Install</a> ·
  <a href="#-daily-commands">Daily commands</a> ·
  <a href="#-the-prd--ship-pipeline">Pipeline</a> ·
  <a href="#-stages-at-a-glance">Stages</a> ·
  <a href="#-companion-constraint-skills">Skills</a> ·
  <a href="#-hooks-enabled-by-default">Hooks</a> ·
  <a href="#-prior-art--acknowledgements">Prior art</a>
</p>

---

## ✨ What problem it solves

**Why this pipeline is reliable** — every handoff is a *file on disk*, not a memory in the chat. That's what makes it resumable, AI-swappable, and auditable end to end.

- **Three-agent isolated execution** — the Impl agent *physically never sees the PRD*, only the tests, so it cannot quietly "teach to intent"; tests, implementation, and review are written by mutually-blind agents.
- **Disk documents as the only handoff** — every stage hands off a file, not chat memory, so a run resumes losslessly across sessions, `/clear`, or even a different model picking up the work.
- **Code ⇄ PRD, traceable both ways through git** — code is the single source of truth and the PRD only records why and the TECH.md beside it records each tech decision and who made it; every commit carries a requirement trailer, so you can go from a feature to its code and from a function back to the requirement and trade-offs behind it, with no hand-synced rule documents in between to go stale.

---

## 📦 Install

BB-Spec ships as **four independently installable sub-plugins** — install only the constraint layers you need.

First add the marketplace once, inside Claude Code:

```bash
/plugin marketplace add 0xBB2B/bb-spec
```

Then install whichever layers you want:

| Sub-plugin | What it gives you | Command |
|---|---|---|
| **bb-spec-core** _(recommended base)_ | TDD / version-policy / git-workflow / code discipline / silent testing + 3 passive hooks | `/plugin install bb-spec-core@0xbb2b` |
| **bb-spec-workflow** _(core)_ | prd → plan → exec → doc-update → revise → git-push (+ opt test-webview / test-api e2e), quiz understanding check, git-clone one-shot init + 8 subagents | `/plugin install bb-spec-workflow@0xbb2b` |
| **bb-spec-backend** | Go / REST API / DB / authN / authZ / observability / service / config constraints | `/plugin install bb-spec-backend@0xbb2b` |
| **bb-spec-frontend** | Vue 3 + TS + Vite + Tailwind + bun stack & engineering conventions | `/plugin install bb-spec-frontend@0xbb2b` |

Pick by need — e.g. just the disciplines and workflow without any stack opinions: install `bb-spec-core` + `bb-spec-workflow`. Want everything: install all four.

Or add it manually to `~/.claude/settings.json` (enable only what you want):

```json
{
  "extraKnownMarketplaces": {
    "0xbb2b": {
      "source": { "source": "github", "repo": "0xBB2B/bb-spec" }
    }
  },
  "enabledPlugins": {
    "bb-spec-core@0xbb2b": true,
    "bb-spec-workflow@0xbb2b": true,
    "bb-spec-backend@0xbb2b": false,
    "bb-spec-frontend@0xbb2b": false
  }
}
```

---

## 🚀 Daily commands

Not installed yet? Start with [Install](#-install).

The 7 commands you type day to day:

| Command | What it does | When |
|---|---|---|
| `/prd` | Challenge → clarify → break down; once aligned you pick the tech stack and algorithms, then it writes the PRD (plus TECH.md when there are tech decisions) + AGENTS.md for you to read and approve the requirement and auto-runs plan → exec → doc-update, pausing for field-by-field confirmation on plan tech changes | New requirement, or changing how a merged feature behaves |
| `/prototype` | Read the project-root DESIGN.md first (draft one if missing), draw the whole page around the change to match the project, dispatch the prototype subagent to build an HTML prototype in the shared blueprint shell (the main conversation only dispatches and relays), show a drawn "design spec" page for your approval whenever DESIGN.md is created or changed, and iterate until you approve it; `/prd` and `/revise` call it for UI changes | You want to see a design first, without the full requirement flow |
| `/revise` | Diagnose by root cause → targeted fix → regression check, then auto-runs doc-update | A bug, or results that don't match expectations |
| `/git-push` | pre-review self-check + push + open PR | Ready to open a PR |
| `/quiz` | Asks multiple-choice questions built from this branch's PRD and code changes, to check you know what the branch actually does and whether it is what you wanted; when you get one wrong, you say whether you misunderstood or the AI went off track; each branch asks about at most 3 of its most important points, ideally one feature point, one algorithm point and one decision point | Before pushing, to confirm the AI built what you wanted; `/git-push` also checks automatically after tests and runs a round if any questions are unasked or missed |
| `/exec` | Resume the plan from where it stopped | After an interruption or `/clear` |
| `/doc-update` | Check the whole repo for doc / code drift | When you want a full-repo check (`/exec` and `/revise` already check this branch's changes at the end) |

First-time setup: `/git-clone` (pull a remote project locally + write `.bb-spec.yaml`). Optional: `/test-webview` / `/test-api` (frontend / backend e2e).

---

## 🔁 The `prd → ship` pipeline

```
 (opt) /git-clone ──► clone remote + write .bb-spec.yaml
   │
 /prd ══► /plan ══► /exec ══► /doc-update ──► /git-push
 what     how       Red→Green docs sync       pre-review+open PR
                     →Review

 ══► chained automatically (pauses for plan tech changes, tech outside TECH.md, or design calls)
 ──► triggered by you

 (opt) /test-webview · /test-api — an extra check before the PR:
       frontend e2e / backend e2e, between /doc-update and /git-push

 /quiz (anytime self-check) — multiple-choice questions from the PRD and code changes; a wrong answer is sorted into misunderstood vs AI went off track
        /git-push checks automatically after tests, runs a round if any questions are unasked or missed, and does not push if there is an unhandled deviation or a wrong answer

 /revise (anytime, routed by root cause; auto-runs /doc-update when done)
   PRD defect → edit this branch's PRD   ·   impl drift → TDD fix   ·   big requirement change → /prd

 /doc-update (manual) — sweep the whole repo for doc / code drift → default updates docs;
                        code violating project constraints stops to ask → routes to /revise
```

### 🎯 Stages at a glance

- **`/git-clone`** — *One-shot onboarding*: pull a remote repo locally and write `.bb-spec.yaml`.
  - **Two AskUserQuestion prompts**: ① single-repo vs multi-repo workspace (decides directory layout) ② `base_dir` (decides where every later bb-spec artifact lands)
  - **Multi-repo workspace**: creates a shared parent dir and clones each member repo into it (restoring the relative layout the build tool expects); refuses to nest or overwrite
  <details><summary>More details</summary>

  - Tightly scoped: **only** pulls code + writes `base_dir` — does not read code or install deps

  </details>

- **`/prd`** — The single entry point for new requirements. Answers **"what to build, and why."** Changing how a merged feature or pre-bb-spec code behaves also starts here, however small (e.g. raising a timeout from 120 to 600 seconds, or changing a button label from "Submit" to "Save"): a new PRD records the trade-offs.
  - Challenge first ("not worth building" is a valid outcome) → progressive clarification → breakdown, alignment is **read-only**, and when the requirement touches a UI an HTML preview page is shown for you to confirm first; once the PRD is written a prompt asks you to read it and **approve the requirement**, then `/plan` → `/exec` → `/doc-update` run on their own; before writing, it lists candidates and a recommendation for each tech-stack and algorithm decision for you to pick (picking new tech approves it), and records the picks with who decided (user-specified / user adopted AI suggestion) in TECH.md in the PRD folder; any new or changed table schema, API, data format or config in the plan is confirmed field by field once more
  - Writes the **PRD** (`docs/prd/<date>.<topic>/`: background, goals, non-goals, user stories, testable constraints and acceptance criteria, decision log) and **AGENTS.md** (constraints that apply to the whole project, e.g. "no generics")
  - Every later commit carries a `Requirement: <PRD dir name>` trailer: `git log -L :function:file` lists the requirements that touched a function, and the matching PRD's decision log tells you why it was built that way
  <details><summary>More details</summary>

  - Got a requirements doc someone else wrote? Import it with `/prd @doc.md` (local `.md`, `.txt`, `.pdf`; several at once is fine): the source is split into items with their origin, each item is checked for conflicts with existing code, AGENTS.md and the constraint skills, you confirm every item in batches by section, problem items are clarified one by one, and then it is rewritten as a PRD; where each source item ended up is recorded in a source mapping table in the decision log
  - The PRD stays editable within its branch (fix the plan mid-implementation by editing it) and freezes once merged; **code is the single source of truth for "what it does now"** — the PRD only answers "why", and tech decisions live in TECH.md beside it
  - Supports multi-repo workspaces (e.g. `docs/` and each service are separate repos): the PRD and AGENTS.md live in the docs repo, and commits in every repo carry the trailer

  </details>

- **`/plan`** — PRD → self-contained, **function-level** plan. Answers **"how to build it."**
  - One independent problem per file, down to function names and responsibilities; declarative artifacts (DDL / API contracts / data formats / config) are **inlined in final form** for exec to write verbatim
  - Auto-invoked by `/prd`; it uses only tech already in the project and tech and algorithms settled in TECH.md, and stops to have you pick anything beyond that, writing it into TECH.md; when the plan adds or changes a table schema, API, data format or config (a tech change), the summary lists every field of each item line by line (changes shown as old → new) for you to confirm before running `/exec`, and with no tech change it runs `/exec` straight away
  <details><summary>More details</summary>

  - Plans exist only while executing — `/exec` deletes them once everything is done, so they never duplicate the PRD; before deleting, the confirmed table, API, data format and config definitions are moved into TECH.md

  </details>

- **`/exec`** — **Three-agent isolated execution**, the core anti-cheat design.
  - *Test* agent reads PRD constraints only, writes failing tests (Red)
  - *Impl* agent **never sees the PRD**, only the tests + function list, so it can't quietly "teach to intent"; new tech capped by what TECH.md settled
  - *Review* agent checks against the PRD acceptance criteria and AGENTS.md plus a robustness/security pass, read-only
  <details><summary>More details</summary>

  - Each problem *Review* reports comes with the same problem elsewhere in the repo; confirmed ones are fixed in the same round, and the test gaps it points out are filled in the same round
  - Progress written to `PROGRESS.md` after every step — **token-exhausted runs resume losslessly**
  - If the plan turns out to be wrong mid-implementation, it stops and lets you pick: change the code / change this PRD / pause; small changes are made in place, big ones go back to `/prd` for re-approval
  - When everything is done, auto-runs `/doc-update` in tail mode so this PRD and docs like README mirror what was actually delivered

  </details>

- **`/doc-update`** — Doc / code **consistency sweep**.
  - Four finding classes: doc-stale (root docs out of date) / prd-stale (this branch's PRD doesn't match what was delivered) / code-violation (code breaks AGENTS.md or doesn't match DESIGN.md) / agents-conflict (project constraints contradict each other)
  - **Code is the truth; docs are mirrored to it**; code changes always ask first and route to `/revise` for TDD; merged PRDs are never touched in any mode
  - **Tail mode** (`--tail`): auto-invoked when `/exec` or `/revise` finishes; covers only what the current branch touched
  <details><summary>More details</summary>

  - Maintains the **ARCHITECTURE.md** outline at the project root (which modules exist, where they live, how they work together; tables and APIs as an overview only, plus a "Tech stack and algorithms" section with names only): full-repo mode drafts it from the code when missing and writes it after your approval; tail mode keeps it current as the branch adds, removes or moves modules or changes tables and API groups. When learning the current state, the AI reads it first to locate modules, then reads the code

  </details>

- **`/quiz`** — Understanding check: multiple-choice questions to confirm you know what this branch actually does and whether it is what you wanted.
  - Question material is only this branch's PRD, code changes and commit messages; the correct answer comes from the actual code, with a `file:line` or a quote from the PRD
  - When you get one wrong, you choose: "I misunderstood" gets a new question on the same point (at most 2 swaps per point), "This is not what I wanted" is recorded as a deviation with a `/revise` or `/prd` route
  - Each branch picks at most 3 of its most important key points into the question list, ideally one per type (feature, algorithm, decision), choosing the ones that would hurt most if wrong; answering all of them correctly passes; when code changes, the original answers are checked first and only points whose answer changed are asked again; once all have passed, no new questions are added
  <details><summary>More details</summary>

  - The question list lives in the local cache directory and stays out of git; whether code changed is judged by file content, so a rebase does not lose progress
  - It cannot stop you from opening the list file or asking another AI; it only prompts you to understand, it does not enforce

  </details>

- **`/git-push`** — User-triggered push + PR flow (single or multi-repo).
  - If `ocr` ([open-code-review](https://github.com/alibaba/open-code-review)) is installed, runs one `ocr review` right after the rebase: Claude checks each finding against the code, lists the ones worth fixing by priority (🔴/🔶/🔷), and you pick which ones `/revise` fixes
  - When AGENTS.md or a PRD on this branch exists, or this branch's commits point to a merged PRD, first runs a **branch self-check (pre-review)**: a subagent checks the branch diff against the project constraints, the PRD and the change notes in commit messages, fixes violations in a loop
  - Drafts a **6-section PR description** (background / requirement / approach / result / tests / conventions, < 50 lines) used directly as the PR body
  <details><summary>More details</summary>

  - After the full test run passes, calls `/quiz` for a **pre-push understanding check**: stops if you have flagged a deviation that is still unhandled or missed a question this round; a deviation can be sent off to fix, or withdrawn by accepting the current behavior, and withdrawn ones go into the PR description; you can choose "skip this time" (not offered while an unhandled deviation exists); the result goes into the PR description, e.g. "Pre-push understanding check: passed (3/3)"
  - The PR title follows the repo's commit style and the description carries the `Requirement:` trailer; the repo must allow only squash merging (GitHub: only "Allow squash merging" with the default message set to "Default to pull request title and description", and the main-branch ruleset's "Allowed merge methods" set to Squash only; GitLab: "Fast-forward merge", squash set to "Require", and the squash commit template set to `%{title}`, a blank line, `%{description}`), so each PR lands on the main branch as one commit whose message is the PR title and description, and commits that were reworked mid-development stay out of the main branch

  </details>

- **`/revise`** — The exception handler, callable anytime.
  - First reads the code to confirm current behavior and traces back to the relevant PRD via `git log -L`, then classifies the deviation's **root cause** into one of three: *PRD defect*, *impl drift*, *requirement change*
  - When the requirement changed (*PRD defect*, *requirement change*): only this branch's PRD is edited, with an entry in its decision log; if the PRD is merged or there is none, it stops and hands off to `/prd` for a new PRD
  - Bugs, security and robustness issues (*impl drift*) are fixed here even when the PRD is merged; the reason and the trade-offs (what was chosen, what was rejected, and why) go into the commit body
  <details><summary>More details</summary>

  - Once the root cause is found, searches for every other place the same root cause affects (callers and copies of the same mistake), lists them, and fixes them in the same round as the one you reported; stops to ask only when one of them needs your call
  - Unrelated problems noticed along the way are recorded, not touched: `/exec` and `/revise` at wrap-up and `/git-push` before pushing each put them in one list and ask once; the ones you pick are fixed on the current branch and land in the same PR
  - Long-running services started in the background this time (dev server, preview server, etc.): `/exec` and `/revise` at wrap-up and `/git-push` before switching back to main list them and ask which to keep, stopping all by default; worktree mode stops them before removing the worktree. Subagents run commands in the foreground by default and stop the processes they started before handing back; scripts over 10 minutes go through the bundled `run-in-group.sh`, which starts, waits on and stops them as a process group
  - Every review finding that needs fixing funnels through here
  - Auto-runs `/doc-update` in tail mode after the fix

  </details>

- **`/test-webview`** — *(optional)* **Web-interaction acceptance** for frontend / web projects.
  - Brings the app up via the project's Docker stack (confirmed once, then remembered; `down -v` cleans up afterward), drives a real browser via the browser MCP
  - **Each case runs in an isolated serial subagent** — hundreds of cases never blow the main context; fully serial (shared single browser)
  - Cases auto-generated from the acceptance criteria and verification paths of this branch's PRD (merged, historical PRDs are not read); **coverage alignment** before a full run, gaps never silently dropped; failures route to `/revise`
  <details><summary>More details</summary>

  - Requires a browser MCP (playwright / chrome-devtools)

  </details>

- **`/test-api`** — *(optional)* **API e2e** for any backend.
  - `compose.e2e.yaml` brings the stack up; md cases **mechanically render to a single-file Bun TS runner** that runs in one shot via `bun run`
  - **Zero subagents, zero concurrency** — HTTP is deterministic, clock state is shared
  - **Time-sensitive rules** (token expiry, order timeout, points expiry) tested through `/test/advance-time`, `/test/backdate`, `/test/trigger-job`
  <details><summary>More details</summary>

  - App side ships **two images**: test image carries `/test/*` routes + `ENV TESTAPI=1`; production image **physically excludes** `/test/*` source; `/test/healthz` probe gates the run, no fallback

  </details>

**Ships with**

- **8 orchestration subagents** driven by the stages above: `test-engineer` / `impl-engineer` / `prd-reviewer` / `webview-test-runner` / `pre-reviewer` / `prototype-designer` / `code-investigator` / `script-runner`
- **3 passive hooks** (automatic): block main commit, dependency version self-check, no polling for background scripts

---

## 🧩 Companion constraint skills

These feed rules into the pipeline above — install only the layers you need.

### bb-spec-core — universal discipline

- **`tdd-workflow`** — Red-Green-Refactor discipline with standard flows for the add / modify / delete scenarios
- **`version-policy`** — Before bringing in any tech the project doesn't already use (libraries, frameworks, languages, databases, middleware, tools, images, CI Actions, external services), list each item with its purpose and why nothing else will do, and use it only after user approval, plugin defaults and user-named picks included (anything picked in the `/prd` tech discussion and written into TECH.md counts); check a dependency's official latest version before pinning it; never trust training memory
- **`git-workflow`** — Branch decisions, incremental commits, the six-section PR description, post-merge cleanup
- **`code-constraints`** — Code discipline: no comments by default, only when the reason is not obvious; no unrequested features, abstractions or defenses; change only what must change
- **`silent-testing`** — Silent testing: when a project plays sound, running tests, starting services and comparing UI never play through the speakers, while sound tests still run and judge results as usual; tests that cannot be muted are skipped first and raised with the user once at the end

### bb-spec-backend — backend stack constraints

- **`golang-constraints`** — Whole-lifecycle Go: three-layer architecture, no single-implementation interfaces, tests subordinate to production design
- **`golang-testing`** — Go test organization: one test file per implementation file, table-driven + t.Run subtests by default, function-field mocks, coverage targets
- **`api-design`** — REST design: resource naming, pagination, and structured `A-BBB-CCCC` error codes
- **`database-constraints`** — App-generated UUIDv7 PKs, soft delete + composite UNIQUE, DB-managed timestamps, UTC end to end
- **`auth-constraints`** — Authentication (authN): dual-token JWT + opaque refresh with rotation & replay detection, sliding expiry, argon2id
- **`authz-constraints`** — Authorization (authZ): deny-by-default, centralized decision, two-tier role + resource-ownership checks to stop IDOR
- **`observability-constraints`** — Logs / traces / metrics on OTel: one-time assembly, structured JSON with stable trace_id, status code → log level mapped in one place
- **`service-constraints`** — Runtime governance: shutdown with a timeout, write idempotency, retries only for idempotent calls with backoff, error codes translated only at the boundary
- **`config-constraints`** — Config carrier tiers: env/secret for startup-critical non-hot-reload, yaml/configmap for hot-reloadable defaults, DB for dynamic business config; envelope encryption when core credentials are pushed down to DB

### bb-spec-frontend — frontend stack constraints

- **`vue-constraints`** — Vue 3 + TypeScript + Vite + Tailwind + bun stack constraints (defaults need user approval before being introduced, and the user can veto them)
- **`frontend-constraints`** — Conventions: unrecognized error codes show a generic message, server state kept apart from client state

---

## 🔄 Versioning

```bash
claude plugin update bb-spec-workflow@0xbb2b   # update one sub-plugin from your terminal
```

To update all of them at once: run `/plugin` in a session, open the **Marketplaces** tab, select `0xbb2b`, then choose **Update marketplace**.

The four sub-plugins share a single synchronized version line.

---

## 🪝 Hooks enabled by default

Each hook ships with the sub-plugin that owns its concern — install that plugin to get it.

| Hook | Sub-plugin | Trigger | Effect |
|---|---|---|---|
| `git-workflow-guard` | bb-spec-core | PreToolUse(Bash) | Blocks `git commit` on `main` / `master`; for other git flow actions (branch / push / worktree / merge / PR) allows them through and injects the git-workflow discipline plus live git status |
| `dep-version-check` | bb-spec-core | PostToolUse(Write\|Edit\|MultiEdit) | After editing a dependency file, injects a "check the official latest version first" reminder, plus a reminder to revert any unapproved new tech and list it for approval first |
| `background-script-wait` | bb-spec-core | Stop | When a running background command not yet flagged in this session is found, prompts once: Claude does not loop-wait and ends its turn directly, after which such scripts go to the script-runner subagent, and long-running services are not waited for |

### ⚙️ Hook switch cheat sheet

| Scenario | Switch |
|---|---|
| Temporarily allow main commit | Disable `bb-spec-core` temporarily |
| Skip the background-script prompt | Disable `bb-spec-core` temporarily |

---

## 🛠️ Recommended companions

### AGENTS.md: project constraints and lookup rules

`/prd` writes constraints that apply to the whole project (e.g. "no generics", "SQL joins span at most 3 tables") into `AGENTS.md` at the project root, and constraints that belong to a single feature into the PRD — no constraint is written in two places. `AGENTS.md` also has a "how to look up features and issues" section: any answer about "what the system does now" must come from code actually read, with `file:line`; for "why", use `git log -L` to find the requirements that touched the function, then read the PRD; when the PRD and the code disagree, the code wins. Claude Code reads `CLAUDE.md` but not `AGENTS.md` directly, so `/prd` makes sure the project-root `CLAUDE.md` contains an `@AGENTS.md` line to import it.

### .bb-spec.yaml project config

`/prd` and `/plan` output under `.bb-spec/docs/` by default (`.bb-spec/docs/prd/`, `…/plan/`); runtime transient artifacts (e.g. webview screenshots) go to the sibling `.bb-spec/.cache/` (auto-gitignored). Create a `.bb-spec.yaml` in the project root to override the bb-spec root directory:

```yaml
base_dir: my/bb  # → my/bb/docs/{prd,plan,test}/ and my/bb/.cache/ ; use ./ to place them at the project root
```

Reference template: [`.bb-spec.template.yaml`](./.bb-spec.template.yaml).

---

## 💡 Prior art & acknowledgements

BB-Spec stands on three excellent projects. Each shaped a different part of its design — credited below, alongside what BB-Spec borrowed and how it pushed the idea further.

| Project | What it does best | What BB-Spec borrowed & hardened |
|---|---|---|
| [**Superpowers**](https://github.com/obra/Superpowers) (obra) — a complete coding-agent methodology | End-to-end staged workflow, subagent-driven development with phased review, TDD Red-Green-Refactor, git-worktree isolation, Socratic brainstorming, a composable skill library | The whole `prd → ship` pipeline backbone, splitting work across role-specialized subagents, mandatory TDD, multi-stage / adversarial review, and dialogue-first requirement clarification |
| [**ECC**](https://github.com/affaan-m/ECC) (affaan-m) — an agent-harness "operating system" | A large layered system of agents / skills / hooks / rules, passive hooks that auto-enforce, rules-as-infrastructure, memory persistence across sessions | The layered, independently-installable sub-plugin suite, passive hooks that enforce discipline, and distilling engineering conventions into loadable constraint skills |
| [**skills**](https://github.com/mattpocock/skills) (mattpocock) — "Skills For Real Engineers" | Targets real failure modes (misalignment / verbosity / quality / architecture), deep questioning to align on intent, shared domain language, user- vs model-invoked skills, vertical slicing | Challenge-first dialogue to pin down requirements before any code, dual-trigger skills (slash command + model auto-trigger), and the single-source-of-truth minimalism |

---

## 🧪 Tests

```bash
bash tests/validate.sh
```

Validates the multi-plugin structure: marketplace.json validity and plugin-entry consistency (every `source` resolves to a real plugin dir whose name matches), each sub-plugin's plugin.json fields, agent frontmatter integrity (required fields, name consistency, valid agent-type values, security-baseline section), skill SKILL.md format, hooks.json validity and script existence, and personal-path leak detection.

CI runs automatically on PRs and pushes to main (`.github/workflows/ci.yml`).

---

## ⬆️ Upgrading from 13 or earlier

No migration is needed. Delete or keep the old `.bb-spec/` directory in your project — either way, start your next requirement with `/prd` right after upgrading.

If you keep the old directory (`.bb-spec/docs/` below is the default location; if you changed `base_dir` in `.bb-spec.yaml`, use yours):

- The old `.bb-spec/docs/spec/`, `.bb-spec/docs/prd/.archive/` and `.bb-spec/docs/plan/INDEX.md` are never read or modified.
- Until `.bb-spec/docs/prd/GLOSSARY.md` exists, `/prd` uses the terms in `.bb-spec/docs/spec/GLOSSARY.md`; the first time it records a term, it copies the whole table to the new location and leaves the old one untouched.
- Plans left unfinished under 13 can't be resumed — start again with `/prd`. Once you no longer need them, remove `plan/INDEX.md` and the topic directories it lists with `git rm -r`.

Code written before you adopted bb-spec has no `Requirement:` marker in its commits, so there is no PRD to look up. Fix its bugs with `/revise`, using the expected behavior you describe as the reference; to change its design or behavior, start a new PRD with `/prd`.

Two things outside `.bb-spec/` need manual action:

1. If you installed `bb-spec-product`, uninstall it with `/plugin uninstall bb-spec-product@0xbb2b`. `/prd` now lives in `bb-spec-workflow`.
2. If you copied the old `CLAUDE.template.md` into a CLAUDE.md (global `~/.claude/CLAUDE.md` or the project root), change item 4 of "任务分流" (task routing) from `/spec → /plan → /exec` to `/prd`, and in item 3 change "有现成 spec/plan/代码可对照" (existing spec/plan/code to compare against) to "有现成 PRD 或代码可对照" (existing PRD or code to compare against).

---

## 📜 License

MIT — see [LICENSE](./LICENSE).

<p align="center">
  <sub>Built with ❤️ for the Claude Code community.</sub>
</p>
