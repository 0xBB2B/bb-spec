const COPY = {
  zh: {
    title: 'bb-spec — PRD 驱动的 Claude Code 流水线',
    nav: { problem: '[解决什么]', pipeline: '[流水线]', install: '[安装]', github: '[GitHub]' },
    kicker: '# Claude Code 插件',
    tag: '一条 PRD 驱动的 Claude Code 流水线，把模糊需求一路带到可交付的代码。',
    sub: '每个阶段可追溯、可断点恢复、经对抗验证。',
    ctaInstall: '安装', ctaGithub: '在 GitHub 上查看',
    copy: '复制', copied: '已复制',
    problemTitle: '它解决什么问题',
    problemLead: '每次交接物都是磁盘上的文档，不是会话里的临时记忆。所以它能断点续、能换 AI 接手、能逐级追溯。',
    problems: [
      ['三 Agent 隔离执行', '写实现的 Agent 看不到 PRD，只看测试，没法“照着意图蒙混”。测试、实现、审查由互相看不见的三方分别完成。'],
      ['磁盘文档是唯一交接物', '每个阶段交接的是文件，不是会话记忆。跨会话、/clear 之后，甚至换一个模型接手，都能无损续接。'],
      ['代码和 PRD 经 git 双向可查', '代码是唯一事实来源，PRD 只写为什么，TECH.md 记技术决策和是谁定的。每个 commit 带需求标记，从功能能找到代码，从函数能查回当时的需求与取舍。'],
    ],
    pipeTitle: '流水线怎么走',
    pipeLead: '你选定技术选型和算法、读完 PRD 批准需求；plan 里新增或修改表结构、接口、数据格式、配置时再逐字段确认一次，其余自动跑完。/git-push 由你手动触发。',
    stages: [
      ['/prd', '做什么', '质疑、澄清、拆解，请你选定技术选型和算法，落盘 PRD（有技术决策时连同 TECH.md），请你读完确认。'],
      ['/plan', '怎么做', '把 PRD 变成函数级实施计划。只用项目已在用的和 TECH.md 定下的技术和算法；新增或修改表结构、接口、数据格式、配置时，逐字段列出请你确认。'],
      ['/exec', 'Red → Green → Review', '三个互相隔离的 Agent 依次写测试、写实现、做审查。进度写进 PROGRESS.md，中断后能接着跑。'],
      ['/doc-update', '文档追平代码', '代码是事实，让本次 PRD 和 README 等文档追平实际交付。'],
      ['/git-push', 'pre-review + 开 PR', '跑全量测试，用 /quiz 做推送前理解检查，分支规范自查，推送，开 PR。'],
    ],
    auto: '自动衔接', manual: '由你手动触发',
    quiz: '/quiz 随时自测：按本分支 PRD 和代码改动出选择题，考你清不清楚这个分支实际做了什么、是不是你要的。答错时你选是自己没看懂，还是 AI 做偏了；每个分支最多挑 3 个最重要的核心点出题，尽量功能点、算法点、分支判断点各一道。/git-push 跑完测试后自动检查：有没处理的偏差，先逐处选去修还是撤回、接受现在的做法，选了去修就不推送，这时不给跳过；还有没考或没答对的题就考一轮，这一轮没答对就不推送，开考前可以选「本次跳过」；都已通过或没有可出的题就直接放行。之后的修复改到考过的地方，先核对原来的答案，答案变了才重考。结果写进 PR 描述。',
    revise: '/revise 随时介入：有 bug 或结果和预期不符时，按根因诊断、定向修正、回归验证。',
    installTitle: '安装',
    installLead: '在 Claude Code 里执行这三行：',
    installNote: '这两个子插件给你纪律和工作流。后端、前端的技术栈约束按需再装。',
    th: ['子插件', '装了得到什么'],
    plugins: [
      ['bb-spec-core', '推荐基座', 'TDD / 版本策略 / Git 纪律，加 3 个被动 hook'],
      ['bb-spec-workflow', '核心功能', 'prd → plan → exec → doc-update → revise → git-push，quiz 理解检查，加 8 个 subagent'],
      ['bb-spec-backend', '', 'Go / REST API / 数据库 / 认证 / 授权 / 可观测性 / 服务治理 / 配置约束'],
      ['bb-spec-frontend', '', 'Vue 3 + TS + Vite + Tailwind + bun 技术栈与工程约定'],
    ],
    more: '完整说明在 README →',
    readme: 'https://github.com/0xBB2B/bb-spec#readme',
  },
  en: {
    title: 'bb-spec — A PRD-driven Claude Code pipeline',
    nav: { problem: '[Why]', pipeline: '[Pipeline]', install: '[Install]', github: '[GitHub]' },
    kicker: '# Claude Code plugin',
    tag: 'A PRD-driven Claude Code pipeline that carries fuzzy requirements all the way to shipped code.',
    sub: 'Every stage traceable, resumable, and adversarially verified.',
    ctaInstall: 'Install', ctaGithub: 'View on GitHub',
    copy: 'Copy', copied: 'Copied',
    problemTitle: 'What it solves',
    problemLead: 'Every handoff is a file on disk, not a memory in the chat. That is what makes it resumable, AI-swappable, and auditable end to end.',
    problems: [
      ['Three-agent isolated execution', 'The Impl agent never sees the PRD, only the tests, so it cannot quietly “teach to intent”. Tests, implementation, and review are written by mutually-blind agents.'],
      ['Disk documents as the only handoff', 'Every stage hands off a file, not chat memory, so a run resumes losslessly across sessions, /clear, or even a different model picking up the work.'],
      ['Code and PRD, traceable both ways through git', 'Code is the single source of truth, the PRD only records why, and TECH.md records each tech decision and who made it. Every commit carries a requirement trailer, so you can go from a feature to its code and from a function back to the requirement and trade-offs behind it.'],
    ],
    pipeTitle: 'How the pipeline runs',
    pipeLead: 'You pick the tech stack and algorithms, then read the PRD and approve the requirement. Any new or changed table schema, API, data format or config is confirmed field by field once the plan is done; everything else runs on its own. /git-push is triggered by you.',
    stages: [
      ['/prd', 'what', 'Challenge, clarify, break down, have you pick the tech stack and algorithms, then write the PRD (plus TECH.md when there are tech decisions) for you to read and confirm.'],
      ['/plan', 'how', 'Turns the PRD into a function-level plan using only tech already in the project and the tech and algorithms settled in TECH.md, and lists every field of any new or changed table schema, API, data format or config for you to confirm.'],
      ['/exec', 'Red → Green → Review', 'Three isolated agents write tests, implementation and review in turn. Progress goes to PROGRESS.md, so an interrupted run resumes.'],
      ['/doc-update', 'docs sync', 'Code is the truth: this PRD and docs like README are mirrored to what was actually delivered.'],
      ['/git-push', 'pre-review + open PR', 'Full test run, pre-push understanding check via /quiz, branch self-check, push, open the PR.'],
    ],
    auto: 'chained automatically', manual: 'triggered by you',
    quiz: '/quiz anytime: multiple-choice questions built from this branch’s PRD and code changes, to check you know what the branch actually does and whether it is what you wanted. When you get one wrong, you say whether you misunderstood or the AI went off track; each branch asks about at most 3 of its most important points, ideally one feature, one algorithm and one decision point. /git-push checks automatically after tests: while a deviation you flagged is unhandled, it first asks you, one deviation at a time, whether to go fix it or withdraw it and accept the current behavior (choosing to fix stops the push), and “skip this time” is not offered at this point; if any questions are still unasked or not yet answered correctly, it runs one round and does not push if you miss a question this round, and before the round starts you can choose “skip this time”; if everything has already passed or there is nothing to ask, it lets the push through. If a later fix touches something you were already quizzed on, the original answer is checked first, and you are asked again only if it changed. The result goes into the PR description.',
    revise: '/revise anytime: for a bug or results that don’t match expectations, diagnose by root cause, apply a targeted fix, run a regression check.',
    installTitle: 'Install',
    installLead: 'Run these three lines inside Claude Code:',
    installNote: 'These two sub-plugins give you the disciplines and the workflow. Add the backend and frontend stack constraints when you need them.',
    th: ['Sub-plugin', 'What it gives you'],
    plugins: [
      ['bb-spec-core', 'recommended base', 'TDD / version-policy / git-workflow discipline, plus 3 passive hooks'],
      ['bb-spec-workflow', 'core', 'prd → plan → exec → doc-update → revise → git-push, quiz understanding check, plus 8 subagents'],
      ['bb-spec-backend', '', 'Go / REST API / DB / authN / authZ / observability / service / config constraints'],
      ['bb-spec-frontend', '', 'Vue 3 + TS + Vite + Tailwind + bun stack & engineering conventions'],
    ],
    more: 'Full details are in the README →',
    readme: 'https://github.com/0xBB2B/bb-spec/blob/main/README.en.md',
  },
};
const COMMANDS = [
  '/plugin marketplace add 0xBB2B/bb-spec',
  '/plugin install bb-spec-core@0xbb2b',
  '/plugin install bb-spec-workflow@0xbb2b',
];

const LANG_KEY = 'bb-spec-lang';
const COPIED_RESET_MS = 1600;
let currentLang = 'zh';

function pickLang(saved, languages) {
  if (saved === 'zh' || saved === 'en') return saved;
  const first = languages && languages[0];
  return typeof first === 'string' && /^zh/i.test(first) ? 'zh' : 'en';
}

function readSavedLang() {
  try {
    return localStorage.getItem(LANG_KEY);
  } catch (e) {
    return null;
  }
}

function saveLang(lang) {
  try {
    localStorage.setItem(LANG_KEY, lang);
  } catch (e) {}
}

function applyLang(lang) {
  currentLang = lang;
  const copy = COPY[lang];
  document.querySelectorAll('[data-i18n]').forEach((el) => {
    const key = el.copied ? 'copied' : el.getAttribute('data-i18n');
    el.textContent = key.split('.').reduce((o, k) => o[k], copy);
  });
  document.querySelectorAll('[data-readme]').forEach((a) => a.setAttribute('href', copy.readme));
  document.querySelectorAll('[data-lang]').forEach((b) => b.setAttribute('aria-pressed', String(b.getAttribute('data-lang') === lang)));
  document.title = copy.title;
  document.documentElement.setAttribute('lang', lang === 'zh' ? 'zh-CN' : 'en');
}

function copyCommands(button) {
  if (!navigator.clipboard) return;
  navigator.clipboard.writeText(COMMANDS.join('\n')).then(() => {
    button.copied = true;
    button.textContent = COPY[currentLang].copied;
    clearTimeout(button.resetTimer);
    button.resetTimer = setTimeout(() => {
      button.copied = false;
      button.textContent = COPY[currentLang].copy;
    }, COPIED_RESET_MS);
  }, () => {});
}

function init() {
  const languages = navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language];
  applyLang(pickLang(readSavedLang(), languages));
  document.querySelectorAll('[data-lang]').forEach((b) => b.addEventListener('click', () => {
    const lang = b.getAttribute('data-lang');
    applyLang(lang);
    saveLang(lang);
  }));
  document.querySelectorAll('[data-copy]').forEach((b) => b.addEventListener('click', () => copyCommands(b)));
}

window.BBHomepage = { COPY, COMMANDS, pickLang, applyLang, copyCommands };
init();
