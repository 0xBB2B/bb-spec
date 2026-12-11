#!/usr/bin/env bash
# ui-preview-shell.html 校验：固定文案、无外部引用、行为（假 DOM + vm）、框内与外壳隔离
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
SHELL_HTML="$ROOT/plugins/bb-spec-workflow/templates/ui-preview-shell.html"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

if [[ ! -f "$SHELL_HTML" ]]; then
  echo "ERROR: 界面原型外壳不存在：$SHELL_HTML"
  echo "请先新增 plugins/bb-spec-workflow/templates/ui-preview-shell.html 再跑本测试"
  exit 1
fi
if ! command -v node >/dev/null 2>&1; then
  echo "ERROR: 本机没有 node，行为测试无法运行（需要 node 自带的 vm 模块）"
  exit 1
fi

echo "[固定文案]"
for phrase in \
  "设计说明 · 不属于页面" \
  "这一栏上线后不存在" \
  "▼ 被设计的页面：只有这个框里的内容要实现"; do
  if grep -qF -- "$phrase" "$SHELL_HTML"; then pass; else fail "缺少固定文案「${phrase}」"; fi
done
for phrase in "这一块上线后不存在" "这个画面的说明" "只在原型里成立" "还没确认的问题"; do
  if grep -qF -- "$phrase" "$SHELL_HTML"; then fail "不应再有固定文案「${phrase}」"; else pass; fi
done
if awk '/<aside/,/<\/aside>/' "$SHELL_HTML" | grep -E '<h2[ >]' >/dev/null; then fail "左栏里不应有小标题 <h2>：当前方案下面直接是页面和状态切换"; else pass; fi

echo "[单文件、不联网、不引用外部资源]"
for pattern in 'http://' 'https://' '<link' '<script[^>]*[[:space:]]src[[:space:]]*=' '@import'; do
  if grep -qiE -- "$pattern" "$SHELL_HTML"; then fail "出现外部资源引用：$pattern"; else pass; fi
done

echo "[结构：iframe、填写区标记、单套配色]"
if grep -qE '<iframe[^>]*id="stage"|<iframe[^>]*id='"'"'stage'"'" "$SHELL_HTML"; then pass; else fail "正式页面没有放在 id=stage 的 iframe 里"; fi
if grep -qE 'prefers-color-scheme' "$SHELL_HTML"; then fail "外壳不应有 prefers-color-scheme"; else pass; fi
if grep -qF '[data-theme="dark"]' "$SHELL_HTML"; then fail "外壳不应有 [data-theme=\"dark\"] 样式块"; else pass; fi
if [[ "$(grep -cF '/* PROTOTYPE-START' "$SHELL_HTML")" == "1" ]]; then pass; else fail "填写区起点标记应恰好出现一次"; fi
if [[ "$(grep -cF '/* PROTOTYPE-END */' "$SHELL_HTML")" == "1" ]]; then pass; else fail "填写区终点标记应恰好出现一次"; fi

echo "[外壳里的元素都写在 HTML 里]"
for id in schemeBar schemeCurrent schemePick pagePick statePick stateLabel frameTitle stage sideTitle sideVersion; do
  if grep -qE "<[a-z0-9]+[^>]*[[:space:]]id=\"${id}\"" "$SHELL_HTML"; then pass; else fail "HTML 里没有 id=\"${id}\" 的元素"; fi
done
for id in schemeBox schemeHint frameScheme dock noteList fakeList openList themeLight themeDark; do
  if grep -qF "id=\"${id}\"" "$SHELL_HTML"; then fail "HTML 里不应有 id=\"${id}\""; else pass; fi
done

echo "[改动标记：固定文案与颜色]"
for phrase in "新增" "修改" "已删除：" "原来：" \
  "■ 标出改动：开" "□ 标出改动：关" "本次改动" \
  "这个状态没有改动" "标记关着，占位条不显示" "整页新增"; do
  if grep -qF -- "$phrase" "$SHELL_HTML"; then pass; else fail "缺少改动标记文案「${phrase}」"; fi
done
for color in '#6366F1' '#C7D2FE' '#1E1B4B' '#E2E8F0'; do
  if grep -qiF -- "$color" "$SHELL_HTML"; then pass; else fail "缺少改动标记颜色 ${color}"; fi
done
if grep -qiE '2px[[:space:]]+dashed[[:space:]]+#6366F1' "$SHELL_HTML"; then pass; else fail "本次改动应是 2px #6366F1 虚线框"; fi
for gone in 'data-round' 'data-prev' '#0D9488' '#99F6E4' '#042F2E' '本轮' '上一版' 'chg-group' 'swatch' 'mk-flash' 'rgba(99, 102, 241, .35)'; do
  if grep -qiF -- "$gone" "$SHELL_HTML"; then fail "外壳里不应再有「${gone}」"; else pass; fi
done
if grep -qF 'line-through' "$SHELL_HTML"; then pass; else fail "占位条文字应带删除线"; fi
if grep -qF 'prefers-reduced-motion' "$SHELL_HTML"; then pass; else fail "应处理系统的减少动态效果设置"; fi
for phrase in "1300ms" "120ms" "200ms" "rgba(0, 0, 0, .6)"; do
  if grep -qF -- "$phrase" "$SHELL_HTML"; then pass; else fail "缺少遮罩参数 ${phrase}"; fi
done

echo "[并排：固定文案]"
for phrase in "■ 并排：开" "□ 并排：关" "全部并排" "个方案并排" "缩到" "放大" "各方案相同，只显示一份" "14px"; do
  if grep -qF -- "$phrase" "$SHELL_HTML"; then pass; else fail "缺少并排文案或数值「${phrase}」"; fi
done

TMPDIR_T="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_T"' EXIT
JS="$TMPDIR_T/behavior.js"

cat > "$JS" <<'JSEOF'
const fs = require('fs');
const vm = require('vm');

const HTML = fs.readFileSync(process.env.SHELL_HTML, 'utf8');
let pass = 0, fail = 0;

const ok = (cond, label) => {
  if (cond) pass++;
  else { fail++; console.log('  FAIL: ' + label); }
};
const eq = (got, want, label) =>
  ok(JSON.stringify(got) === JSON.stringify(want),
    `${label}：预期 ${JSON.stringify(want)}，实际 ${JSON.stringify(got)}`);
const group = (name, fn) => {
  console.log('[' + name + ']');
  try { fn(); } catch (err) { fail++; console.log('  FAIL: 异常：' + (err && err.stack || err)); }
};

class El {
  constructor(tag) {
    this.tagName = String(tag).toUpperCase();
    this.children = [];
    this.parent = null;
    this.attributes = {};
    this.style = {};
    this.listeners = {};
    this.hidden = false;
    this.srcdoc = '';
    this._text = '';
  }
  focus() { this.ownerDocument.activeElement = this; }
  get textContent() { return this.children.length ? this.children.map((c) => c.textContent).join('') : this._text; }
  set textContent(v) { this.children = []; this._text = String(v); }
  get dataset() {
    const out = {};
    Object.keys(this.attributes).filter((k) => k.startsWith('data-')).forEach((k) => {
      out[k.slice(5).replace(/-(\w)/g, (_, c) => c.toUpperCase())] = this.attributes[k];
    });
    return out;
  }
  setAttribute(k, v) { this.attributes[k] = String(v); }
  getAttribute(k) { return k in this.attributes ? this.attributes[k] : null; }
  replaceChildren(...ns) {
    const doc = this.ownerDocument;
    if (doc && this.children.includes(doc.activeElement)) doc.activeElement = doc.body;
    this.children = ns;
    ns.forEach((n) => { n.parent = this; });
    this._text = '';
  }
  addEventListener(t, f) { (this.listeners[t] = this.listeners[t] || []).push(f); }
  click() {
    const ev = { type: 'click', target: this, preventDefault() {}, stopPropagation() {} };
    (this.listeners.click || []).forEach((f) => f(ev));
  }
  append(...ns) { this.replaceChildren(...this.children, ...ns); }
  get options() { return this.children.filter((c) => c.tagName === 'OPTION'); }
  get selectedIndex() { return this._si ?? 0; }
  set selectedIndex(i) { this._si = Number(i); }
  change(index) {
    this.selectedIndex = index;
    const ev = { type: 'change', target: this, currentTarget: this, preventDefault() {}, stopPropagation() {} };
    (this.listeners.change || []).forEach((f) => f(ev));
  }
  closest(selector) {
    const parts = selector.split(',').map((s) => s.trim());
    for (let n = this; n; n = n.parent) {
      if (parts.some((p) => n.matches(p))) return n;
    }
    return null;
  }
  matches(sel) {
    const m = /^([a-z]*)(?:\[([\w-]+)\])?$/i.exec(sel);
    if (!m) throw new Error('假 DOM 不支持选择器 ' + sel);
    return (!m[1] || this.tagName === m[1].toUpperCase()) && (!m[2] || m[2] in this.attributes);
  }
}

class Doc extends El {
  constructor(html) {
    super('#document');
    this.title = '';
    this.byId = {};
    this.documentElement = new El('html');
    this.body = new El('body');
    this.activeElement = this.body;
    const markup = html.slice(0, Math.max(html.indexOf('<script'), 0));
    for (const m of markup.matchAll(/<(\w+)([^>]*)>/g)) {
      const id = /\bid="([^"]+)"/.exec(m[2]);
      if (!id && m[1] !== 'main') continue;
      const e = new El(m[1]);
      e.id = id ? id[1] : '__main';
      e.ownerDocument = this;
      e.hidden = /(?:^|\s)hidden(?=[\s>]|$)/.test(m[2]);
      if (m[1] === 'iframe') e.contentWindow = { __stage: true, sent: [], postMessage(msg) { this.sent.push(msg); } };
      this.byId[e.id] = e;
    }
  }
  createElement(tag) {
    const e = new El(tag);
    e.ownerDocument = this;
    if (String(tag).toLowerCase() === 'iframe') e.contentWindow = { sent: [], postMessage(msg) { this.sent.push(msg); } };
    return e;
  }
  getElementById(id) { return this.byId[id] || null; }
}

const hiddenUpEl = (e) => {
  for (let n = e; n; n = n.parent) {
    if (n.hidden === true || n.style.display === 'none' || n.getAttribute('hidden') !== null) return true;
  }
  return false;
};
const runScripts = (ctx, scripts, onError) => {
  vm.createContext(ctx);
  scripts.forEach((code, i) => {
    try { new vm.Script(code, { filename: 'script-' + i + '.js' }).runInContext(ctx); } catch (err) { onError(err); }
  });
};
const extractScripts = (html) => {
  const out = [];
  const re = /<script(?![^>]*\bsrc\b)[^>]*>([\s\S]*?)<\/script>/gi;
  let m;
  while ((m = re.exec(html))) out.push(m[1]);
  return out;
};

const START = '/* PROTOTYPE-START';
const END = '/* PROTOTYPE-END */';
const withFill = (code) => {
  const s = HTML.indexOf(START);
  const e = HTML.indexOf(END);
  if (s < 0 || e < 0) throw new Error('填写区标记缺失');
  return HTML.slice(0, s) + code + HTML.slice(e + END.length);
};
const withData = (data, extra = '') => withFill('const PROTOTYPE = ' + JSON.stringify(data) + ';' + extra);

const makeMedia = (initial) => {
  const subs = [];
  const mql = {
    matches: initial,
    media: '(prefers-color-scheme: dark)',
    addEventListener: (type, fn) => { if (type === 'change') subs.push(fn); },
    listenerCount: () => subs.length,
    set: (next) => {
      mql.matches = next;
      subs.forEach((fn) => fn({ matches: next, media: mql.media }));
    },
  };
  return mql;
};


const HTML_ENTITIES = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ', mdash: '—' };
const decodeEntities = (v) => v.replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (m, k) => {
  if (k[0] === '#') return String.fromCodePoint(k[1].toLowerCase() === 'x' ? parseInt(k.slice(2), 16) : parseInt(k.slice(1), 10));
  return k in HTML_ENTITIES ? HTML_ENTITIES[k] : m;
});
class FakeDOMParser {
  parseFromString(html) {
    const clean = String(html).replace(/<!--[\s\S]*?-->/g, '');
    const all = [];
    for (const m of clean.matchAll(/<([a-zA-Z][\w-]*)((?:\s+[^\s"'<>\/=]+(?:\s*=\s*(?:"[^"]*"|'[^']*'|[^\s"'=<>`]+))?)*)\s*\/?>/g)) {
      const attrs = {};
      for (const x of m[2].matchAll(/([^\s"'<>\/=]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+)))?/g)) {
        const k = x[1].toLowerCase();
        if (k in attrs) continue;
        attrs[k] = decodeEntities(x[2] ?? x[3] ?? x[4] ?? '');
      }
      const rest = clean.slice(m.index + m[0].length);
      const end = rest.indexOf('</' + m[1] + '>');
      all.push({
        tagName: m[1].toUpperCase(),
        attributes: attrs,
        getAttribute: (k) => (k.toLowerCase() in attrs ? attrs[k.toLowerCase()] : null),
        hasAttribute: (k) => k.toLowerCase() in attrs,
        textContent: decodeEntities((end < 0 ? '' : rest.slice(0, end)).replace(/<[^>]*>/g, '')),
      });
    }
    const query = (sel) => all.filter((e) => sel.split(',').some((part) => {
      const q = /^\s*\[([\w-]+)(?:="([^"]*)")?\]\s*$/.exec(part);
      return q ? q[1] in e.attributes && (q[2] === undefined || e.attributes[q[1]] === q[2]) : part.trim().toUpperCase() === e.tagName;
    }));
    const root = { querySelectorAll: query, querySelector: (sel) => query(sel)[0] || null };
    return Object.assign(root, { body: root, documentElement: root });
  }
}

const loadHtml = (html, media, innerWidth) => {
  const doc = new Doc(html);
  const L = {};
  const errors = [];
  const ctx = { document: doc, console, DOMParser: FakeDOMParser };
  if (innerWidth) ctx.innerWidth = innerWidth;
  ctx.window = ctx;
  if (media) ctx.matchMedia = () => media;
  ctx.addEventListener = (t, f) => { (L[t] = L[t] || []).push(f); };
  const fireError = (message) => (L.error || []).forEach((f) => f({ message }));
  const raise = (err) => { errors.push(err); fireError(err.message); };
  runScripts(ctx, extractScripts(html), raise);

  const $ = (id) => doc.getElementById(id);
  const buttons = (g) => $(g).children.filter((c) => c.tagName === 'BUTTON');
  const api = {
    $,
    run: (code) => vm.runInContext(code, ctx),
    buttons,
    errors,
    fireError,
    broken: () => ctx.prototypeBroken,
    txt: (id) => $(id).textContent,
    theme: () => doc.documentElement.getAttribute('data-theme'),
    pick: (g, i) => {
      const b = buttons(g)[i];
      if (!b) throw new Error(`${g} 没有第 ${i} 个按钮（共 ${buttons(g).length} 个）`);
      try { b.click(); } catch (err) { raise(err); }
    },
    pressed: (g) => buttons(g).map((b) => b.getAttribute('aria-pressed') === 'true'),
    srcdoc: () => $('stage').srcdoc,
    post: (go, source) => {
      const ev = { source: source === undefined ? $('stage').contentWindow : source, data: { go } };
      try { (L.message || []).forEach((f) => f(ev)); } catch (err) { raise(err); }
    },
    snap: () => JSON.stringify({
      title: $('frameTitle').textContent,
      current: $('schemeCurrent').textContent,
      barHidden: $('schemeBar').hidden,
      currentHidden: $('schemeCurrent').hidden,
      srcdoc: $('stage').srcdoc,
      pressed: [api.pressed('schemePick'), api.pressed('pagePick'), api.pressed('statePick')],
    }),
    send: (data) => {
      const ev = { source: $('stage').contentWindow, data };
      try { (L.message || []).forEach((f) => f(ev)); } catch (err) { raise(err); }
    },
    sent: () => $('stage').contentWindow.sent,
    frames: () => {
      const out = [];
      const seen = new Set();
      const rec = (e) => { if (seen.has(e)) return; seen.add(e); if (e.tagName === 'IFRAME' && e.srcdoc && !hiddenUpEl(e)) out.push(e); e.children.forEach(rec); };
      Object.values(doc.byId).concat([doc.body]).forEach(rec);
      return out;
    },
    resize: (width) => {
      ctx.innerWidth = width;
      try { (L.resize || []).forEach((f) => f({ type: 'resize' })); } catch (err) { raise(err); }
    },
    sendFrom: (win, data) => {
      const ev = { source: win, data };
      try { (L.message || []).forEach((f) => f(ev)); } catch (err) { raise(err); }
    },
    all: () => Object.values(doc.byId).concat([doc.body]),
    activeElement: () => doc.activeElement,
    shellText: () => Object.values(doc.byId).map((e) => e.textContent).join('\n'),
  };
  return api;
};
const load = (data, media) => enterSingleA(loadHtml(data ? withData(data) : HTML, media));

const frameOf = (srcdoc) => {
  const doc = new Doc('');
  const L = {};
  const posts = [];
  const errors = [];
  const parent = { postMessage: (m) => posts.push(m) };
  const ctx = { document: doc, console, parent, top: parent };
  ctx.window = ctx;
  ctx.addEventListener = (t, f) => { (L[t] = L[t] || []).push(f); };
  runScripts(ctx, extractScripts(srcdoc), (err) => errors.push(err));
  const fire = (type, target) => {
    const ev = { type, target, prevented: 0, preventDefault() { ev.prevented++; }, stopPropagation() {} };
    [].concat(doc.listeners[type] || [], L[type] || []).forEach((f) => f(ev));
    return ev;
  };
  return { posts, errors, fire };
};
const elem = (tag, attrs) => {
  const e = new El(tag);
  Object.entries(attrs || {}).forEach(([k, v]) => e.setAttribute(k, v));
  return e;
};

const FORBIDDEN = ['设计说明', '被设计的页面', '只在原型里成立', '--shell-bg', '--accent',
  'var(--', '--shell-', '--grid', 'ui-monospace', '.tag', '.dock', '.pick'];

const SCH = [
  { id: 'a', label: '方案 A', desc: '表格' },
  { id: 'b', label: '方案 B', desc: '卡片' },
  { id: 'c', label: '方案 C', desc: '列表' },
];
const schemeLabels = (a) => a.buttons('schemePick').map((b) => b.textContent);
const THEMES = [
  { id: 'dark', label: '☾ 暗黑' },
  { id: 'light', label: '☀ 浅色' },
  { id: 'soft', label: '◐ 柔和' },
  { id: 'contrast', label: '◉ 高对比' },
];
const findSelect = (e) => {
  if (e.tagName === 'SELECT') return e;
  for (const c of e.children) { const f = findSelect(c); if (f) return f; }
  return null;
};
const selectOf = (a, g) => findSelect(a.$(g));
const ALL_SIDE = '全部并排';
const realOptions = (a, g) => selectOf(a, g).options.map((o, k) => ({ text: o.textContent, k })).filter((o) => !(g === 'schemePick' && o.text === ALL_SIDE));
const optTexts = (a, g) => realOptions(a, g).map((o) => o.text);
const chosen = (a, g) => realOptions(a, g).findIndex((o) => o.k === selectOf(a, g).selectedIndex);
const choose = (a, g, i) => {
  try { selectOf(a, g).change(realOptions(a, g)[i].k); } catch (err) { a.errors.push(err); a.fireError(err.message); }
};
const enterSingleA = (a) => {
  if (a.broken() || !a.$('schemePick')) return a;
  if (selectOf(a, 'schemePick')) choose(a, 'schemePick', 0);
  else if (a.buttons('schemePick').length) a.pick('schemePick', 0);
  return a;
};
const loadRaw = (data, media, innerWidth) => loadHtml(data ? withData(data) : HTML, media, innerWidth);
const THEME_TXT = (n) => THEMES.slice(0, n).map((t) => t.label);
const mkT = (n, themes, over) => mk(n, Object.assign({ themes: themes.map((t) => ({ ...t })) }, over || {}));
const SCH4 = [
  { id: 'a', label: '方案 A', desc: '表格' },
  { id: 'b', label: '方案 B', desc: '卡片' },
  { id: 'c', label: '方案 C', desc: '紧凑列表' },
  { id: 'd', label: '方案 D', desc: '看板' },
];
const mk4 = (themes) => {
  const d = mkT(3, themes);
  d.schemes = SCH4.map((s) => ({ ...s }));
  d.pages[0].states[0].html = Object.fromEntries(SCH4.map((s) => [s.id, '<p>HTML_' + s.id + '</p>']));
  return d;
};
const themeOf = (srcdoc) => (/<html[^>]*\sdata-theme="([^"]*)"/.exec(srcdoc) || [])[1];
const mk = (n, over) => {
  const schemes = SCH.slice(0, n).map((scheme) => ({ ...scheme }));
  return Object.assign({
    title: '自定义标题',
    version: 3,
    css: '.CSS_MARK_XYZ{color:#123456}',
    schemes,
    pages: [
      {
        id: 'p1', name: '页一', states: [
          { id: 's1', name: '态一', html: Object.fromEntries(schemes.map((s) => [s.id, '<p>HTML_' + s.id + '</p>'])) },
          { id: 's2', name: '态二', html: '<p>SAME</p><a data-go="p2:t2">跳</a>' },
        ],
      },
      {
        id: 'p2', name: '页二', states: [
          { id: 't1', name: '甲', html: '<p>P2T1</p>' },
          { id: 't2', name: '乙', html: '<p>P2T2</p>' },
        ],
      },
      {
        id: 'p3', name: '终端页', stateLabel: '步骤', terminal: true, states: [
          { id: 'u1', name: '第一步', html: 'TERM_LINE_ONE' },
        ],
      },
    ],
  }, over || {});
};

group('默认数据：初始画面', () => {
  const a = load();
  eq(a.txt('sideTitle'), '订单导出（示例）', '左栏标题');
  eq(a.txt('sideVersion'), '第 1 版 · 这一栏上线后不存在', '版本文字');
  eq(a.txt('schemeCurrent'), '当前：方案 A：表格', '左栏当前方案');
  eq(schemeLabels(a), ['方案 A：表格', '方案 B：卡片'], '框上方方案按钮文字');
  eq(a.txt('frameTitle'), '订单列表 · 正常', '框上方左侧标题');
  eq(a.txt('stateLabel'), '状态', '普通页面的第二组标题');
  ok(a.$('schemeBar').hidden === false, '2 个方案时框上方方案区显示');
  ok(a.$('schemeCurrent').hidden === false, '2 个方案时左栏当前方案显示');
  eq([a.buttons('schemePick').length, a.buttons('pagePick').length, a.buttons('statePick').length], [2, 3, 4], '按钮数量');
  eq([a.pressed('schemePick'), a.pressed('pagePick'), a.pressed('statePick')],
    [[true, false], [true, false, false], [true, false, false, false]], '选中态 aria-pressed');
  ok(a.srcdoc().length > 0, '正式页面写入了 srcdoc');
});

group('默认数据：方案、页面、状态切换', () => {
  const a = load();
  const before = a.srcdoc();
  a.pick('schemePick', 1);
  eq(a.txt('schemeCurrent'), '当前：方案 B：卡片', '切方案后左栏当前方案');
  eq(a.txt('frameTitle'), '订单列表 · 正常', '切方案后页面和状态不变');
  ok(a.srcdoc() !== before, '各方案不同的画面切方案后 srcdoc 变化');

  a.pick('statePick', 1);
  a.pick('schemePick', 0);
  eq(a.txt('schemeCurrent'), '当前：方案 A：表格', '切回方案 A');

  a.pick('statePick', 3);
  eq(a.txt('frameTitle'), '订单列表 · 出错', '切状态');
  a.pick('pagePick', 1);
  eq(a.txt('frameTitle'), '订单详情 · 正常', '切页面后状态回到第一项');
  eq(a.buttons('statePick').length, 3, '详情页状态数');
  a.pick('pagePick', 2);
  eq(a.txt('stateLabel'), '步骤', '终端页面第二组叫步骤');
  ok(a.txt('frameTitle').startsWith('终端界面（举例） · '), '终端页框上方标题');
  eq(a.buttons('statePick').length, 3, '终端页步骤数');
  a.pick('pagePick', 0);
  eq(a.txt('stateLabel'), '状态', '回到普通页面叫状态');
});

group('默认数据：框内跳转', () => {
  const a = load();
  const viaBtn = load();
  a.pick('schemePick', 1);
  a.pick('statePick', 3);
  a.post('detail:normal');
  viaBtn.pick('schemePick', 1);
  viaBtn.pick('pagePick', 1);
  eq(a.txt('frameTitle'), '订单详情 · 正常', '跳转后标题');
  eq(a.txt('schemeCurrent'), '当前：方案 B：卡片', '跳转后方案不变');
  eq(a.snap(), viaBtn.snap(), '跳转与点按钮结果一致（框、提示两处同步）');
  const b = load();
  b.pick('schemePick', 1);
  b.pick('statePick', 2);
  const snap = b.snap();
  ['nope:normal', 'detail:nope', 'garbage', ''].forEach((go) => {
    b.post(go);
    eq(b.snap(), snap, `go=${JSON.stringify(go)} 不变化`);
  });
  [123, {}, ['detail', 'normal'], null, true].forEach((go) => {
    b.post(go);
    eq(b.snap(), snap, `非字符串 go=${JSON.stringify(go)} 不变化`);
  });
  b.post('detail:normal', {});
  eq(b.snap(), snap, '来源不是 stage.contentWindow 时不变化');
  b.post('detail:normal', undefined);
  eq(b.txt('frameTitle'), '订单详情 · 正常', '来源为 stage.contentWindow 时生效');
});

group('自定义数据：初始画面', () => {
  const a = load(mk(2));
  eq(a.txt('sideTitle'), '自定义标题', '标题');
  eq(a.txt('sideVersion'), '第 3 版 · 这一栏上线后不存在', '版本');
  eq(a.txt('schemeCurrent'), '当前：方案 A：表格', '左栏当前方案');
  eq(schemeLabels(a), ['方案 A：表格', '方案 B：卡片'], '方案按钮文字');
  eq(a.txt('frameTitle'), '页一 · 态一', '框上方标题');
  ok(a.srcdoc().includes('HTML_a') && !a.srcdoc().includes('HTML_b'), '方案 A 的内容');
  ok(a.srcdoc().includes('CSS_MARK_XYZ'), '普通页面带 PROTOTYPE.css');
});

group('自定义数据：切换保持与重置', () => {
  const a = load(mk(2));
  a.pick('schemePick', 1);
  ok(a.srcdoc().includes('HTML_b') && !a.srcdoc().includes('HTML_a'), '方案 B 的内容');
  a.pick('statePick', 1);
  ok(a.srcdoc().includes('SAME'), '相同画面内容');
  a.pick('schemePick', 0);
  eq(a.txt('frameTitle'), '页一 · 态二', '切方案页面和状态不变');
  eq(a.pressed('statePick'), [false, true], '状态选中态保持');
  a.pick('schemePick', 1);
  a.pick('pagePick', 1);
  eq(a.txt('frameTitle'), '页二 · 甲', '切页面回到第一项');
  eq(a.txt('schemeCurrent'), '当前：方案 B：卡片', '切页面方案不变');
  eq(a.pressed('pagePick'), [false, true, false], '页面选中态');
  a.pick('pagePick', 0);
  eq(a.txt('frameTitle'), '页一 · 态一', '回到页一');
});

group('自定义数据：终端页面', () => {
  const a = load(mk(2));
  a.pick('pagePick', 2);
  const s = a.srcdoc();
  eq(a.txt('stateLabel'), '步骤', '步骤标签');
  ok(s.includes('<pre>'), '终端 srcdoc 含 <pre>');
  ok(s.includes('80ch'), '终端 srcdoc 含 80ch');
  ok(s.includes('box-sizing: border-box'), '终端 srcdoc 含 box-sizing: border-box');
  ok(s.includes('monospace'), '终端 srcdoc 用等宽字体');
  ok(/\.r\s*\{\s*color:/.test(s), '终端 srcdoc 有红色');
  ok(s.includes('TERM_LINE_ONE'), '终端内容');
  ok(!s.includes('CSS_MARK_XYZ'), '终端 srcdoc 不含 PROTOTYPE.css');
  ok(s.includes('padding: 8px'), '终端 srcdoc 有 padding: 8px');
  ok(s.includes('white-space: pre-wrap'), '终端 srcdoc 有 white-space: pre-wrap');
  ok(s.includes('background: #0b1730'), '终端 srcdoc 底色 background: #0b1730');
  [['g', '#7ee7c1'], ['y', '#ffd479'], ['b', '#7fd4ff'], ['r', '#ff8f8f']].forEach(([cls, color]) => {
    ok(new RegExp('\\.' + cls + '\\s*\\{\\s*color:\\s*' + color + '\\s*;?\\s*\\}').test(s), `终端 srcdoc 里 .${cls} 的文字色是 ${color}`);
  });
  ok(/pre\s*\{[^}]*(?:^|[;\s])color:\s*#d7e6ff/.test(s), '终端 srcdoc 里 pre 的文字色是 #d7e6ff');
  ok(!s.includes('#2563eb') && !s.includes('.card') && !s.includes('.alert'), '终端 srcdoc 不含默认页面样式');
  ok(s.includes('overflow-wrap: anywhere'), '终端 srcdoc 有 overflow-wrap: anywhere');
  eq(a.txt('frameTitle'), '终端页 · 第一步', '终端框上方标题');
  a.pick('pagePick', 0);
  eq(a.txt('stateLabel'), '状态', '普通页面状态标签');
  ok(a.srcdoc().includes('CSS_MARK_XYZ'), '回普通页面带 css');
});

group('自定义数据：跳转', () => {
  const a = load(mk(2));
  a.pick('schemePick', 1);
  a.post('p2:t2');
  eq(a.txt('frameTitle'), '页二 · 乙', '跳转标题');
  eq(a.txt('schemeCurrent'), '当前：方案 B：卡片', '跳转方案不变');
  eq(a.pressed('pagePick'), [false, true, false], '跳转后页面选中');
  eq(a.pressed('statePick'), [false, true], '跳转后状态选中');
  ok(a.srcdoc().includes('P2T2'), '跳转后内容');
});

group('方案切换在框上方右侧', () => {
  const a = load(mk(2));
  ok(a.$('schemeBar').hidden === false, '2 个方案时 schemeBar 显示');
  eq(schemeLabels(a), ['方案 A：表格', '方案 B：卡片'], '方案按钮文字是「短名：特点」');
  eq(a.buttons('schemePick').map((b) => b.getAttribute('aria-pressed')), ['true', 'false'], '当前方案按钮 aria-pressed 为 true');
  eq(a.txt('schemeCurrent'), '当前：方案 A：表格', '左栏当前方案');
  a.pick('pagePick', 1);
  a.pick('statePick', 1);
  const titleBefore = a.txt('frameTitle');
  a.pick('schemePick', 1);
  eq(a.txt('frameTitle'), titleBefore, '点方案 B 后 frameTitle 不变');
  eq(a.txt('schemeCurrent'), '当前：方案 B：卡片', '点方案 B 后左栏当前方案跟着变');
  eq([a.pressed('pagePick'), a.pressed('statePick')], [[false, true, false], [false, true]], '点方案 B 后页面和状态选中项不变');
  eq(a.pressed('schemePick'), [false, true], '点方案 B 后方案按钮选中项跟着变');

  const b = load(mk(2));
  b.pick('statePick', 0);
  const before = b.srcdoc();
  b.pick('schemePick', 1);
  ok(b.srcdoc().includes('HTML_b') && b.srcdoc() !== before, '方案 A 的状态点方案 B 后 srcdoc 换成方案 B 的内容');
  eq(b.txt('frameTitle'), '页一 · 态一', '框上方标题不变');
});

group('3 个方案', () => {
  const a = load(mk(3));
  eq(schemeLabels(a), ['方案 A：表格', '方案 B：卡片', '方案 C：列表'], '3 个方案按钮文字');
  eq(a.txt('schemeCurrent'), '当前：方案 A：表格', '初始当前方案');
  a.pick('schemePick', 2);
  eq(a.txt('schemeCurrent'), '当前：方案 C：列表', '切到方案 C 后当前方案');
  eq(a.pressed('schemePick'), [false, false, true], '方案 C 选中');
});

group('只有 1 个方案', () => {
  const a = load(mk(1));
  ok(a.$('schemeBar').hidden === true, 'schemeBar 隐藏');
  ok(a.$('schemeCurrent').hidden === true, 'schemeCurrent 隐藏');
  eq(a.errors.length, 0, '1 个方案不报错');
});

const sweep = (a, label) => {
  const schemeCount = a.buttons('schemePick').length;
  const pageCount = a.buttons('pagePick').length;
  for (let i = 0; i < schemeCount; i++) {
    a.pick('schemePick', i);
    for (let j = 0; j < pageCount; j++) {
      a.pick('pagePick', j);
      const stateCount = a.buttons('statePick').length;
      for (let k = 0; k < stateCount; k++) {
        a.pick('statePick', k);
        const s = a.srcdoc();
        ok(s.length > 0, `${label} 方案${i} 页面${j} 状态${k} srcdoc 非空`);
        FORBIDDEN.forEach((w) => ok(!s.includes(w), `${label} 方案${i} 页面${j} 状态${k} 的 srcdoc 含「${w}」`));
      }
    }
  }
};

group('框内与外壳隔离', () => {
  sweep(load(), '默认数据');
  sweep(load(mk(3)), '自定义3方案');
  sweep(load(mk(1)), '自定义1方案');
});

group('框内 data-go 桥接', () => {
  const a = load(mk(2));
  a.pick('statePick', 1);
  const s = a.srcdoc();
  ok(s.includes('data-go="p2:t2"'), 'srcdoc 保留 data-go 元素');
  const f = frameOf(s);
  eq(f.errors.length, 0, '框内脚本运行不报错');
  f.fire('click', elem('a', { 'data-go': 'p2:t2' }));
  ok(f.posts.some((m) => m && m.go === 'p2:t2'), '点击 data-go 元素向外壳 postMessage({ go })');
  const inside = elem('span');
  const holder = elem('div', { 'data-go': 'p2:t2' });
  holder.replaceChildren(inside);
  const g = frameOf(s);
  g.fire('click', inside);
  ok(g.posts.some((m) => m && m.go === 'p2:t2'), '点击 data-go 元素里面的子元素也发消息');
});

group('框内链接不离开页面，不监听 submit', () => {
  const s = load(mk(2)).srcdoc();

  const link = frameOf(s);
  const linkEv = link.fire('click', elem('a', { href: 'next.html' }));
  ok(linkEv.prevented > 0, '点 a[href] 调用了 preventDefault');
  eq(link.posts, [], '普通链接不向外壳发消息');

  const nested = frameOf(s);
  const a = elem('a', { href: 'next.html' });
  const span = elem('span');
  a.replaceChildren(span);
  ok(nested.fire('click', span).prevented > 0, '点链接里面的子元素也调用 preventDefault');

  const plain = frameOf(s);
  const plainEv = plain.fire('click', elem('div'));
  eq(plainEv.prevented, 0, '点普通元素没调 preventDefault');
  eq(plain.posts, [], '点普通元素不发消息');

  const goLink = frameOf(s);
  const goEv = goLink.fire('click', elem('a', { href: '#', 'data-go': 'p2:t2' }));
  ok(goEv.prevented > 0, '带 data-go 的链接调用了 preventDefault');
  ok(goLink.posts.some((m) => m && m.go === 'p2:t2'), '带 data-go 的链接照常发消息');

  ok(!/['"]submit['"]/.test(s), 'srcdoc 里没有 submit 监听');
});

const ERR_TEXT = '原型填写有误，这不是正式页面。';
const ERR_TITLE = '原型填写有误';
const TEXT_IDS = ['schemeCurrent', 'stateLabel'];
const untouched = (a, label) => TEXT_IDS.forEach((id) => eq(a.txt(id), '', `${label}：${id} 在抛错前不应被更新`));

group('错误提示：监听器在填写区之前注册', () => {
  const m = /window\.addEventListener\(\s*['"]error['"]/.exec(HTML);
  ok(m !== null, '文件里注册了 window 的 error 监听器');
  ok(m !== null && m.index < HTML.indexOf(START), 'error 监听器写在填写区之前');
});

group('错误提示：显示原因并转义', () => {
  const a = load();
  a.fireError('原因 <x-reason> & more');
  const s = a.srcdoc();
  ok(s.includes(ERR_TEXT), '框里显示固定提示');
  ok(s.includes('&lt;x-reason&gt;'), '原因里的 < > 被转义');
  ok(s.includes('&amp; more'), '原因里的 & 被转义');
  ok(!s.includes('<x-reason>'), '原因里的标签没有原样出现');
  eq(a.txt('frameTitle'), ERR_TITLE, '框上方右边显示原型填写有误');
});

group('错误提示：缺方案内容、省略 html', () => {
  const d = mk(2);
  d.pages[0].states[0].html = { b: '<p>only b</p>' };
  const a = load(d);
  eq(a.errors.length, 1, '缺当前方案内容时 render 抛错');
  const msg = a.errors.length ? a.errors[0].message : '';
  ok(msg.includes('页一') && msg.includes('态一') && msg.includes('缺少方案 A 的内容'), `错误信息含页面名、状态名、缺少方案 A 的内容：${msg}`);
  ok(a.srcdoc().includes(ERR_TEXT), '框里显示固定提示');
  ok(a.srcdoc().includes(msg), '框里显示错误原因');
  eq(a.txt('frameTitle'), ERR_TITLE, '框上方右边显示原型填写有误');
  untouched(a, '缺方案内容');
  eq(a.$('schemeBar').hidden, true, '首屏出错时框上方方案区隐藏');
  eq(a.$('schemeCurrent').hidden, true, '首屏出错时左栏当前方案隐藏');

  const c = mk(2);
  c.pages[0].states = [
    { id: 's0', name: '全', html: '<p>ALL_OK</p>' },
    { id: 's1', name: '缺 B', html: { a: '<p>only a</p>' } },
  ];
  const side = loadRaw(Object.assign(mk(2), { pages: [{ id: 'p1', name: '页一', states: [{ id: 's1', name: '缺 B', html: { a: '<p>only a</p>' } }] }] }));
  eq(side.txt('frameTitle'), ERR_TITLE, '并排时另一方案缺内容：显示原型填写有误');
  ok(side.frames().length === 1 && side.frames()[0].srcdoc.includes(ERR_TEXT), '并排时另一方案缺内容：只显示出错画面');
  const b = loadRaw(c);
  eq(b.errors.length, 0, '并排打开时全部有内容不报错');
  b.pick('schemePick', 0);
  b.pick('statePick', 1);
  eq(b.errors.length, 0, '单个视图只看当前方案，当前方案有内容时不报错');
  ok(b.frames().length === 1 && b.frames()[0].srcdoc.includes('only a') && !b.frames()[0].srcdoc.includes(ERR_TEXT), '单个视图正常显示当前方案');
  const current = b.txt('schemeCurrent');
  b.pick('schemePick', 1);
  eq(b.errors.length, 1, '切到缺内容的方案时抛错');
  ok(b.errors.length === 1 && b.errors[0].message.includes('缺少方案 B 的内容'), '错误信息含缺少方案 B 的内容');
  ok(b.srcdoc().includes(ERR_TEXT), '切换后框里显示固定提示');
  eq(b.txt('schemeCurrent'), current, '抛错前没有更新当前方案');

  const e = mk(2);
  delete e.pages[0].states[0].html;
  const h = load(e);
  eq(h.errors.length, 1, '省略 html 时 render 抛错');
  const hm = h.errors.length ? h.errors[0].message : '';
  ok(hm.includes('页一') && hm.includes('态一') && hm.includes('缺少'), `省略 html 的错误信息含页面名、状态名、缺少：${hm}`);
  ok(h.srcdoc().includes(ERR_TEXT), '省略 html 时框里显示固定提示');
  eq(h.txt('frameTitle'), ERR_TITLE, '省略 html 时框上方右边显示原型填写有误');
  untouched(h, '省略 html');
});

group('错误提示：填写区语法错误', () => {
  const a = loadHtml(withFill('const PROTOTYPE = 1 2;'));
  eq(a.errors.length, 1, '只有填写区报错，外壳脚本不报错');
  const msg = a.errors.length ? a.errors[0].message : '';
  ok(a.srcdoc().includes(ERR_TEXT), '框里显示固定提示');
  ok(msg !== '' && a.srcdoc().includes(msg), '框里显示语法错误原因');
  eq(a.txt('frameTitle'), ERR_TITLE, '外壳脚本没有覆盖框上方的错误提示');
  untouched(a, '语法错误');
});

group('错误提示：填写区运行时报错，第一条原因不被盖掉', () => {
  const init = loadHtml(withFill('const PROTOTYPE = { title: skelton };'));
  eq(init.errors.length, 1, 'PROTOTYPE 初始化报错时只有 1 个错误');
  ok(init.srcdoc().includes('skelton is not defined'), '框里显示第一条原因');
  ok(init.srcdoc().includes(ERR_TEXT), '框里显示固定提示');
  eq(init.txt('frameTitle'), ERR_TITLE, '框上方是原型填写有误');
  ok(init.broken() === true, 'error 监听把 window.prototypeBroken 设为 true');

  const later = loadHtml(withData(mk(2), 'boom();'));
  eq(later.errors.length, 1, 'PROTOTYPE 之后报错时只有 1 个错误');
  ok(later.srcdoc().includes('boom is not defined'), '框里显示 boom is not defined');
  ok(later.srcdoc().includes(ERR_TEXT), '外壳没有渲染原型盖掉错误提示');
  eq(later.txt('frameTitle'), ERR_TITLE, '框上方仍是原型填写有误');
  eq(later.txt('sideTitle'), '', '外壳没有继续渲染左栏');

  const missing = loadHtml(withFill('const PROTOTYP = {};'));
  ok(missing.errors.length >= 1, '没有 PROTOTYPE 时外壳脚本抛错');
  ok(missing.srcdoc().includes('PROTOTYPE is not defined'), '框里显示含 PROTOTYPE is not defined 的原因');
  ok(missing.srcdoc().includes(ERR_TEXT), '不是空白页');
  eq(missing.txt('frameTitle'), ERR_TITLE, '框上方是原型填写有误');

  const pre = loadHtml(withFill('window.prototypeBroken = true; const PROTOTYPE = ' + JSON.stringify(mk(2)) + ';'));
  eq(pre.errors.length, 0, 'prototypeBroken 为真时外壳脚本不报错');
  eq(pre.srcdoc(), '', 'prototypeBroken 为真时外壳脚本直接返回，不写框');
  eq(pre.txt('sideTitle'), '', 'prototypeBroken 为真时不渲染左栏');
});

group('错误提示：抛错后能恢复', () => {
  const d = mk(2);
  d.pages[0].states[0].html = { a: '<p>only a</p>' };
  const a = load(d);
  a.pick('schemePick', 1);
  eq(a.errors.length, 1, '切到缺内容的方案时抛错');
  a.pick('statePick', 1);
  eq(a.txt('frameTitle'), '页一 · 态二', '再点别的状态后 frameTitle 恢复');
  ok(a.srcdoc().includes('SAME') && !a.srcdoc().includes(ERR_TEXT), '再点别的状态后 srcdoc 恢复');
  a.pick('pagePick', 1);
  eq(a.txt('frameTitle'), '页二 · 甲', '再点别的页面后 frameTitle 恢复');
  ok(a.srcdoc().includes('P2T1') && !a.srcdoc().includes(ERR_TEXT), '再点别的页面后 srcdoc 恢复');
});

group('旧写法字段：原型照常显示，note、fake、openQuestions 不显示', () => {
  const MARK = 'LEGACY_MARK';
  const cases = [
    ['状态 note 字符串', (d) => { d.pages[0].states[0].note = MARK; }],
    ['状态 note 数组', (d) => { d.pages[0].states[0].note = [MARK]; }],
    ['状态 note 对象', (d) => { d.pages[0].states[0].note = { m: MARK }; }],
    ['状态 note 数字', (d) => { d.pages[0].states[0].note = 5; }],
    ['页面 fake 字符串', (d) => { d.pages[1].fake = MARK; }],
    ['页面 fake 对象', (d) => { d.pages[1].fake = { m: MARK }; }],
    ['页面 fake 数字', (d) => { d.pages[1].fake = 5; }],
    ['页面 fake 数组', (d) => { d.pages[1].fake = [MARK]; }],
    ['openQuestions 字符串', (d) => { d.openQuestions = MARK; }],
    ['openQuestions 对象', (d) => { d.openQuestions = { m: MARK }; }],
    ['openQuestions 数字', (d) => { d.openQuestions = 5; }],
    ['openQuestions 数组', (d) => { d.openQuestions = [MARK]; }],
    ['方案 note 字符串', (d) => { d.schemes[1].note = MARK; }],
    ['方案 note 对象', (d) => { d.schemes[1].note = { m: MARK }; }],
    ['方案 note 数字', (d) => { d.schemes[1].note = 5; }],
    ['方案 note 数组', (d) => { d.schemes[1].note = [MARK]; }],
  ];
  cases.forEach(([label, build]) => {
    const d = mk(2);
    build(d);
    const a = load(d);
    eq(a.errors.length, 0, `${label}：不报错`);
    ok(!a.broken(), `${label}：prototypeBroken 不为真`);
    ok(a.srcdoc().includes('HTML_a') && !a.srcdoc().includes(ERR_TEXT), `${label}：srcdoc 是正常画面，不是错误提示`);
    eq(a.txt('frameTitle'), '页一 · 态一', `${label}：框上方标题`);
    ok(!a.shellText().includes(MARK) && !a.srcdoc().includes(MARK), `${label}：刚加载时外壳和框里都不显示这些内容`);
    a.pick('schemePick', 1);
    ok(!a.shellText().includes(MARK) && !a.srcdoc().includes(MARK), `${label}：切到方案 B 后外壳和框里都不显示这些内容`);
    a.pick('pagePick', 1);
    eq(a.errors.length, 0, `${label}：切换后不报错`);
    ok(a.srcdoc().includes('P2T1'), `${label}：切换后画面正常`);
    ok(!a.shellText().includes(MARK) && !a.srcdoc().includes(MARK), `${label}：外壳和框里都不显示这些内容`);
  });
});

group('方案字段：只有 id、label、desc', () => {
  const clone = () => JSON.parse(JSON.stringify(mk(2)));
  const a = load(clone());
  eq(a.errors.length, 0, '方案只有 id、label、desc 时正常显示');
  eq(a.txt('frameTitle'), '页一 · 态一', '方案没有 note 时原型照常显示');

  [[0, '方案 A'], [1, '方案 B']].forEach(([idx, label]) => {
    const d = clone();
    delete d.schemes[idx].desc;
    const b = load(d);
    eq(b.errors.length, 1, `多方案 ${label} 漏写 desc 时加载抛错`);
    const bm = b.errors.length ? b.errors[0].message : '';
    ok(bm.includes(label) && bm.includes('缺少'), `错误信息含方案 label 和缺少：${bm}`);
    ok(b.srcdoc().includes(ERR_TITLE) && b.srcdoc().includes(label), `${label} 漏写 desc 时框里显示「${ERR_TITLE}」和 ${label}`);
  });

  const single = clone();
  single.schemes = single.schemes.slice(0, 1);
  delete single.schemes[0].desc;
  eq(load(single).errors.length, 0, '只有 1 个方案时漏写 desc 不报错');
});

group('出错时方案区隐藏', () => {
  const tag = (id) => (new RegExp('<\\w+[^>]*\\sid="' + id + '"[^>]*>').exec(HTML) || [''])[0];
  ok(/\shidden(?=[\s>])/.test(tag('schemeBar')), 'HTML 里 schemeBar 开始标签带 hidden');
  ok(/\shidden(?=[\s>])/.test(tag('schemeCurrent')), 'HTML 里 schemeCurrent 开始标签带 hidden');

  const bad = loadHtml(withFill('const PROTOTYPE = 1 2;'));
  ok(bad.$('schemeBar').hidden === true, '语法错误时 schemeBar 隐藏');
  ok(bad.$('schemeCurrent').hidden === true, '语法错误时 schemeCurrent 隐藏');

  const good = load(mk(2));
  ok(good.$('schemeBar').hidden === false, '多方案正常加载后 schemeBar 不隐藏');
  ok(good.$('schemeCurrent').hidden === false, '多方案正常加载后 schemeCurrent 不隐藏');
});

group('填写区用了和外壳内部相同的名字', () => {
  const extra = 'const pages = []; const schemes = []; const el = 1; const render = 1; const select = 1; const current = 1;';
  const a = loadHtml(withData(mk(2), extra));
  eq(a.errors.length, 0, '不报错');
  eq(a.txt('frameTitle'), '页一 · 态一', '原型照常显示');
  eq(a.frames().map((f) => (/HTML_([ab])/.exec(f.srcdoc) || [])[1]), ['a', 'b'], '并排的两格分别是方案 A、B 的内容');
  a.pick('schemePick', 1);
  ok(a.frames().length === 1 && a.frames()[0].srcdoc.includes('HTML_b'), '切换方案照常工作');
  a.pick('pagePick', 1);
  eq(a.txt('frameTitle'), '页二 · 甲', '切换页面照常工作');
  eq(a.errors.length, 0, '切换后仍不报错');
});

group('结构与样式（按区块）', () => {
  const iframeTag = (/<iframe[^>]*>/.exec(HTML) || [''])[0];
  ok(iframeTag.includes('sandbox="allow-scripts"'), 'iframe 带 sandbox="allow-scripts"');
  ok(!HTML.includes('allow-same-origin'), '文件不含 allow-same-origin');

  const aside = (/<aside[\s\S]*?<\/aside>/.exec(HTML) || [''])[0];
  ok(aside.includes('设计说明 · 不属于页面'), '左栏有设计说明标签');
  ok(aside.includes('<h3>页面</h3>'), '左栏有页面小标题');
  ['这个画面的说明', '只在原型里成立', '还没确认的问题', '这一块上线后不存在'].forEach((p) => ok(!HTML.includes(p), `外壳全文不含「${p}」`));

  const css = (/<style>([\s\S]*?)<\/style>/.exec(HTML) || ['', ''])[1];
  const block = (sel) => [...css.matchAll(new RegExp('(?:^|[\\s,}])' + sel + '\\s*\\{([^}]*)\\}', 'g'))].map((m) => m[1]).join('\n');
  ok(/background-image/.test(block('body')) && /ui-monospace/.test(block('body')), 'body 有网格 background-image 和等宽字体 ui-monospace');
  ok(/border-right:\s*1px dashed var\(--accent\)/.test(block('\\.side')), '.side 右边 1px 强调色虚线');
  const tagCss = block('\\.tag');
  ok(/dashed/.test(tagCss), '.tag 是虚线框');
  ok(/(?:^|[;\s])color:\s*var\(--accent\)/.test(tagCss), '.tag 文字色是 var(--accent)');
  ok(!/background/.test(tagCss), '.tag 没有背景');
  ok(/outline:\s*1px dashed var\(--accent\)/.test(block('iframe')), 'iframe 有 outline: 1px dashed var(--accent)');
  ok(!/\.dock/.test(css), 'CSS 里没有 .dock');
  ok(/\[hidden\]\s*\{\s*display:\s*none\s*!important;?\s*\}/.test(css), '[hidden] 强制隐藏');
  const pressedRule = /([^{}]*aria-pressed="true"[^{}]*)\{([^}]*)\}/.exec(css) || ['', '', ''];
  const pressed = pressedRule[2];
  ok(/border-color:\s*var\(--accent\)/.test(pressed) || /border:[^;]*var\(--accent\)/.test(pressed), '选中按钮边框用 var(--accent)');
  ok(/background:\s*var\(--pick-bg\)/.test(pressed), '选中按钮背景用 var(--pick-bg)');
  ok(/(?:^|[;\s])color:\s*var\(--pick-text\)/.test(pressed), '选中按钮文字色用 var(--pick-text)');
  ok(/font-weight:\s*(?:600|700|bold)/.test(pressed), '选中按钮字加粗');
  const menuRule = [...css.matchAll(/([^{}]+)\{([^}]*)\}/g)].find((m) => /\.pick select/.test(m[1]));
  ok(menuRule && /border:\s*1px solid var\(--accent\)/.test(menuRule[2]), '下拉菜单细线框用强调色');
  ok(menuRule && /background:\s*var\(--shell-bg\)/.test(menuRule[2]), '下拉菜单底色用外壳底色');
  ok(menuRule && /font:\s*inherit/.test(menuRule[2]), '下拉菜单字体继承');
  ok(/\.pick button/.test(pressedRule[1]), '左栏切换按钮有选中样式');
  const idleRule = [...css.matchAll(/([^{}]+)\{([^}]*)\}/g)].find((m) => /\.pick button\s*(?:,|$)/.test(m[1].trim()));
  ok(idleRule && /background:\s*transparent/.test(idleRule[2]) && /border:\s*1px solid var\(--shell-line\)/.test(idleRule[2]), '左栏切换按钮未选中样式：细线框、透明底');
  ok(!/border-radius/.test(css), '外壳 CSS 不含 border-radius');

  ok(/min-width:\s*960px/.test(block('body')), 'body 规则块里有 min-width: 960px');
  ok(/grid-template-columns:\s*240px 1fr/.test(block('body')), 'body 规则块里有 grid-template-columns: 240px 1fr');
  ok(/grid-template-rows:\s*auto minmax\(0, 1fr\)\s*;/.test(block('main')), 'main 规则块里 grid-template-rows 只有两行：auto minmax(0, 1fr)');
  ok(/padding:\s*0 6px 6px\s*;/.test(block('main')), 'main 下内边距 6px 保留');
  const frameRight = block('\\.frame-right');
  ok(/flex-wrap:\s*wrap/.test(frameRight), '.frame-right 有 flex-wrap: wrap');
  ok(/justify-content:\s*flex-end/.test(frameRight), '.frame-right 有 justify-content: flex-end');
  ok(/flex-wrap:\s*wrap/.test(block('\\.frame-bar')), '.frame-bar 有 flex-wrap: wrap，左边标题太长时右侧按钮组整组换到下一行');
  ok(/min-width:\s*260px/.test(frameRight) && /(?:^|[;\s])flex:\s*1 1 260px/.test(frameRight), '.frame-right 至少保留 260px（flex: 1 1 260px; min-width: 260px），按钮不被挤出窗口');
  const frameLeft = block('\\.frame-left');
  ok(/(?:^|[;\s])flex:\s*0 1 auto/.test(frameLeft) && /min-width:\s*0/.test(frameLeft), '.frame-left 能缩到可用宽度内（flex: 0 1 auto; min-width: 0），超长标题不把页面撑宽');
  ok(!/nowrap/.test(frameLeft) && !/nowrap/.test(block('#frameTitle')), '「页面名 · 状态名」放不下时能折行（.frame-left、#frameTitle 都不写 nowrap）');
  ok(/white-space:\s*nowrap/.test(block('\\.frame-left strong')) && /(?:^|[;\s])flex:\s*none/.test(block('\\.frame-left strong')), '「▼ 被设计的页面…」提示始终一行（flex: none; white-space: nowrap）');
  ['\\.frame-bar', '\\.frame-left', '\\.frame-left strong', '\\.frame-right', '#frameTitle'].forEach((sel) => {
    ok(!/text-overflow:\s*ellipsis/.test(block(sel)), `框上方那一行的 ${sel.replace(/\\/g, '')} 规则没有 text-overflow: ellipsis（放不下折行、不截断）`);
  });

  const at = (needle, from = 0) => HTML.indexOf(needle, from);
  ok(at('<aside') >= 0 && at('<aside') < at('<main>'), '<aside 在 <main> 之前');
  ok(at('class="frame-bar"') >= 0 && at('class="frame-bar"') < at('id="stage"'), 'frame-bar 在 stage 之前');
  ok(at('id="stage"') < at('id="changeList"') && at('id="changeList"') < at('</main>'), '框下面是改动列表：#changeList 在 #stage 之后、main 之内');
  ok(!HTML.includes('class="dock"') && !HTML.includes('id="dock"'), 'HTML 里没有 dock');
  const side = [aside.indexOf('id="sideTitle"'), aside.indexOf('id="schemeCurrent"'), aside.indexOf('id="pagePick"')];
  ok(side.every((i, k) => i >= 0 && (k === 0 || i > side[k - 1])), `左栏里 sideTitle、schemeCurrent、pagePick 依次出现：${side}`);
  ok(!aside.includes('id="schemePick"') && !aside.includes('id="schemeBar"'), '左栏里没有方案按钮');
  const leftAt = at('class="frame-left"', at('class="frame-bar"'));
  const rightAt = at('class="frame-right"', leftAt);
  ok(leftAt >= 0 && rightAt > leftAt, `frame-left 在 frame-right 之前：${leftAt},${rightAt}`);
  const left = HTML.slice(leftAt, rightAt);
  const leftOrder = [left.indexOf('被设计的页面'), left.indexOf('id="frameTitle"')];
  ok(leftOrder.every((i, k) => i >= 0 && (k === 0 || i > leftOrder[k - 1])), `.frame-left 里被设计的页面、frameTitle 依次出现：${leftOrder}`);
  const right = HTML.slice(rightAt, at('id="stage"'));
  ok(!right.includes('id="frameTitle"') && !right.includes('被设计的页面'), '.frame-right 里没有 frameTitle 和被设计的页面');
  ok(right.includes('id="schemeBar"'), '.frame-right 里有 schemeBar');
  ok(/id="schemeBar"[^]*?>方案<[^]*?id="schemePick"/.test(right), '#schemeBar 里先是文字「方案」，后面是 #schemePick');
  ok(!right.includes('themeLight') && !right.includes('themeDark') && !/class="theme"/.test(right), '.frame-right 里没有明暗按钮');
});

group('外壳只有一套配色：CSS', () => {
  const css = (/<style>([\s\S]*?)<\/style>/.exec(HTML) || ['', ''])[1];
  const roots = [...css.matchAll(/:root[^{]*\{([^}]*)\}/g)];
  eq(roots.length, 1, 'CSS 里只有一个 :root 规则块');
  eq((css.match(/--shell-bg\s*:/g) || []).length, 1, '--shell-bg 只定义一次');
  const body = roots.length ? roots[0][1] : '';
  const want = {
    '--shell-bg': '#26282c', '--shell-line': '#3a3d43', '--shell-text': '#d4d4d4', '--shell-muted': '#8f949b',
    '--accent': '#8e9aa8', '--pick-bg': '#33363c', '--pick-text': '#e6e6e6', '--grid': 'rgba(255,255,255,.03)',
  };
  Object.entries(want).forEach(([k, v]) => {
    const m = new RegExp('(?:^|[;\\s])' + k + ':\\s*([^;]+);').exec(body);
    eq(m ? m[1].replace(/\s+/g, '') : null, v, k);
  });
  ok(!/prefers-color-scheme/.test(HTML), '文件里没有 prefers-color-scheme');
  ok(!/data-theme/.test(css), 'CSS 里没有 data-theme 样式块');
});

group('外壳不随系统外观变化', () => {
  [[false, '浅色'], [true, '深色']].forEach(([dark, name]) => {
    const m = makeMedia(dark);
    const a = load(null, m);
    eq(a.errors.length, 0, `系统${name}：加载不报错`);
    eq(a.theme(), null, `系统${name}：根元素没有 data-theme`);
    m.set(!dark);
    eq(a.theme(), null, `系统${name}：系统外观变化后根元素仍没有 data-theme`);
    m.set(dark);
    eq(a.theme(), null, `系统${name}：系统外观变回后根元素仍没有 data-theme`);
    eq(m.listenerCount(), 0, `系统${name}：没有注册系统外观 change 监听`);
    eq(load(mk(2), makeMedia(dark)).theme(), null, `系统${name}：自定义数据根元素没有 data-theme`);
  });

  const old = makeMedia(true);
  delete old.addEventListener;
  const o = load(null, old);
  eq(o.errors.length, 0, 'matchMedia 没有 addEventListener 时不报错');
  eq(o.theme(), null, 'matchMedia 没有 addEventListener 时根元素没有 data-theme');

  [['默认数据', loadHtml(HTML)], ['自定义数据', loadHtml(withData(mk(2)))]].forEach(([name, a]) => {
    eq(a.theme(), null, name + '：没有 matchMedia 时根元素没有 data-theme');
    eq(a.errors.length, 0, name + '：没有 matchMedia 时不报错');
    ok(!a.broken(), name + '：没有 matchMedia 时 prototypeBroken 不为真');
    ok(a.frames().length > 0 && a.frames().every((f) => f.srcdoc.length > 0), name + '：没有 matchMedia 时照常渲染');
  });

  const syntax = loadHtml(withFill('const PROTOTYPE = 1 2;'), makeMedia(true));
  eq(syntax.theme(), null, '填写区语法错误时根元素没有 data-theme');
  const data = mk(2);
  delete data.schemes[1].desc;
  const bad = load(data, makeMedia(true));
  ok(bad.broken(), '方案缺 desc 时外壳报错');
  eq(bad.theme(), null, '外壳报错时根元素没有 data-theme');
});

const DEFAULT_MARKS = ['.card', '.alert', '#2563eb'];
const withoutCss = (d) => { const c = JSON.parse(JSON.stringify(d)); delete c.css; return c; };

group('默认页面样式', () => {
  const fill = HTML.slice(HTML.indexOf(START), HTML.indexOf(END));
  ok(!/\bcss\s*:/.test(fill), '外壳自带的示例数据不写 css');
  const sample = load();
  DEFAULT_MARKS.forEach((m) => ok(sample.srcdoc().includes(m), `示例数据普通页面 srcdoc 含默认样式 ${m}`));

  [['不写 css', withoutCss(mk(2))], ['css 为空字符串', mk(2, { css: '' })],
    ['css 只有空格', mk(2, { css: '   ' })], ['css 是换行加空格', mk(2, { css: '\n  ' })]].forEach(([label, d]) => {
    const a = load(d);
    eq(a.errors.length, 0, `${label}不报错`);
    DEFAULT_MARKS.forEach((m) => ok(a.srcdoc().includes(m), `${label}：srcdoc 含默认样式 ${m}`));
    ok(a.srcdoc().includes('HTML_a'), `${label}：页面内容仍在`);
    a.pick('pagePick', 1);
    DEFAULT_MARKS.forEach((m) => ok(a.srcdoc().includes(m), `${label}：切到别的页面仍含默认样式 ${m}`));
  });

  const rule = (src, sel) => { const m = new RegExp('(?:^|[}\\s])' + sel + '\\s*\\{([^}]*)\\}').exec(src); return m ? m[1] : ''; };
  const base = sample.srcdoc();
  ok(/background:\s*#f5f7fa/.test(rule(base, 'body')), '默认页面 body 底色 background: #f5f7fa');
  ok(/background:\s*#fff\b/.test(rule(base, '\\.card')), '默认页面 .card 背景 background: #fff');
  ok(/background:\s*#2563eb/.test(rule(base, 'button')), '默认页面 button 背景 background: #2563eb');

  const own = load(mk(2));
  ok(own.srcdoc().includes('CSS_MARK_XYZ'), '写了 css 时 srcdoc 含项目样式');
  DEFAULT_MARKS.forEach((m) => ok(!own.srcdoc().includes(m), `写了 css 时 srcdoc 不含默认样式 ${m}`));
  own.pick('pagePick', 1);
  ok(!own.srcdoc().includes('#2563eb'), '写了 css 时切页面后仍不含默认样式');

  const commentOnly = load(mk(2, { css: '/* 项目样式 */' }));
  ok(commentOnly.srcdoc().includes('/* 项目样式 */'), 'css 只写了注释也算写了：srcdoc 含这段样式');
  DEFAULT_MARKS.forEach((m) => ok(!commentOnly.srcdoc().includes(m), `css 只写了注释：srcdoc 不含默认样式 ${m}`));

  const term = load(withoutCss(mk(2)));
  term.pick('pagePick', 2);
  DEFAULT_MARKS.forEach((m) => ok(!term.srcdoc().includes(m), `不写 css 时终端页面 srcdoc 也不含默认样式 ${m}`));
});

group('框内与外壳隔离：不写 css 的默认样式', () => {
  sweep(load(withoutCss(mk(2))), '不写css');
  sweep(load(mk(2, { css: '' })), 'css留空');
  sweep(load(mk(2, { css: '  \n ' })), 'css只有空白');
});

const TERM_CSS = 'body{background:#123456} .ok{color:#abcdef}';
const mkTerm = (termCss) => {
  const d = mk(2, { css: '.CSS_MARK_XYZ{color:#654321}' });
  d.pages[2].terminalCss = termCss;
  d.pages[2].states[0].html = 'TERM_A <span class="ok">ok</span> <a data-go="p2:t2">跳</a>';
  d.pages.push({
    id: 'p4', name: '终端页B', terminal: true, states: [
      { id: 'v1', name: '第一步', html: 'TERM_B' },
    ],
  });
  return d;
};
const DEFAULT_TERM = ['#0b1730', '.g { color: #7ee7c1; }'];

group('终端页面：terminalCss 指定项目自己的终端样式', () => {
  const a = load(mkTerm(TERM_CSS));
  eq(a.errors.length, 0, '不报错');
  a.pick('pagePick', 2);
  const s = a.srcdoc();
  ok(s.includes('#123456') && s.includes('.ok{color:#abcdef}'), '终端页 A 的 srcdoc 含 terminalCss');
  ok(!s.includes('#0b1730'), '终端页 A 的 srcdoc 不含外壳默认终端底色');
  ok(!s.includes('CSS_MARK_XYZ'), '终端页 A 的 srcdoc 不含项目 css');
  ok(s.includes('width: 80ch') && s.includes('white-space: pre-wrap') && s.includes('monospace'), '终端页 A 写了 terminalCss 后仍按 80 列换行、用等宽字体');
  ok(s.includes('TERM_A'), '终端页 A 内容仍在');

  a.pick('pagePick', 3);
  const b = a.srcdoc();
  DEFAULT_TERM.forEach((m) => ok(b.includes(m), `终端页 B 的 srcdoc 含默认终端样式 ${m}`));
  ok(!b.includes('#123456'), '终端页 B 的 srcdoc 不含 A 的 terminalCss');

  a.pick('pagePick', 0);
  const c = a.srcdoc();
  ok(c.includes('CSS_MARK_XYZ'), '普通页 C 的 srcdoc 含项目 css');
  ok(!c.includes('#123456') && !c.includes('#0b1730'), '普通页 C 的 srcdoc 不含 terminalCss 和默认终端底色');

  a.pick('pagePick', 2);
  ok(a.srcdoc().includes('#123456') && !a.srcdoc().includes('#0b1730'), '切回终端页 A 仍用 terminalCss');
});

group('终端页面：terminalCss 写了排版属性时外壳的 80 列排版仍生效', () => {
  const layoutCss = 'pre{width:120ch;white-space:pre;font:13px serif}';
  const a = load(mkTerm(layoutCss));
  eq(a.errors.length, 0, '不报错');
  a.pick('pagePick', 2);
  const s = a.srcdoc();
  const own = s.indexOf(layoutCss);
  ok(own >= 0, 'srcdoc 含 terminalCss');
  ['width: 80ch', 'white-space: pre-wrap', 'monospace'].forEach((m) =>
    ok(s.indexOf(m) > own, `外壳排版 ${m} 写在 terminalCss 后面，同一选择器下以它为准`));
});

group('终端页面：terminalCss 为空或只有空白时用默认终端样式', () => {
  ['', '   ', '\n  '].forEach((v) => {
    const a = load(mkTerm(v));
    eq(a.errors.length, 0, `terminalCss=${JSON.stringify(v)} 不报错`);
    a.pick('pagePick', 2);
    DEFAULT_TERM.forEach((m) => ok(a.srcdoc().includes(m), `terminalCss=${JSON.stringify(v)}：srcdoc 含默认终端样式 ${m}`));
    ok(a.srcdoc().includes('TERM_A'), `terminalCss=${JSON.stringify(v)}：内容仍在`);
  });
});

group('终端页面：terminalCss 页面仍包在 pre 里，data-go 可用', () => {
  const a = load(mkTerm(TERM_CSS));
  a.pick('pagePick', 2);
  const s = a.srcdoc();
  ok(/<pre>[^]*TERM_A[^]*<\/pre>/.test(s), '终端页 A 的 html 包在 <pre> 里');
  ok(s.includes('data-go="p2:t2"'), 'srcdoc 保留 data-go 元素');
  const f = frameOf(s);
  eq(f.errors.length, 0, '框内脚本不报错');
  f.fire('click', elem('a', { 'data-go': 'p2:t2' }));
  ok(f.posts.some((m) => m && m.go === 'p2:t2'), '点 data-go 元素向外壳发 go');
  a.post('p2:t2');
  eq(a.txt('frameTitle'), '页二 · 乙', '外壳收到 go 后跳转');
});

group('终端页面：terminalCss 页面不随系统外观变化', () => {
  const open = (dark) => {
    const a = load(mkTerm(TERM_CSS), makeMedia(dark));
    a.pick('pagePick', 2);
    return a;
  };
  const light = open(false);
  const dark = open(true);
  ok(light.srcdoc().includes('#123456'), 'srcdoc 含 terminalCss');
  eq(light.srcdoc() === dark.srcdoc(), true, '系统浅色与深色 srcdoc 相同');
});

group('终端页面：terminalCss 页面通过隔离检查', () => {
  sweep(load(mkTerm(TERM_CSS)), 'terminalCss');
});

group('填写区说明：terminalCss 与 css 的文字', () => {
  const fill = HTML.slice(HTML.indexOf(START), HTML.indexOf(END));
  ['terminalCss', '只对这一页生效', '默认配色只在项目没有命令行输出代码时用',
    '照项目根目录 DESIGN.md 和项目现有样式写', '终端页面用 terminalCss，不用 css。',
    '照 DESIGN.md「终端界面」和项目实际输出写', '只换配色，80 列宽度、等宽字体和自动换行由外壳固定'].forEach((p) => ok(fill.includes(p), `填写区说明含「${p}」`));
  ['项目没有自己的设计时不写这一项', '终端页面固定用外壳自带的样式'].forEach((p) => ok(!HTML.includes(p), `外壳全文不含「${p}」`));
});
group('填写区说明与示例数据：没有 note、fake、openQuestions', () => {
  const fill = HTML.slice(HTML.indexOf(START), HTML.indexOf(END));
  ['note', 'fake', 'openQuestions'].forEach((w) => ok(!new RegExp('(?<![-\\w])' + w + '(?![-\\w])').test(fill), `填写区里搜不到 ${w}`));
  const a = load();
  eq(a.errors.length, 0, '示例原型不报错');
  const keys = (code) => JSON.parse(a.run(code));
  eq(keys('JSON.stringify(PROTOTYPE.schemes.map((s) => Object.keys(s).sort()))'), [['desc', 'id', 'label'], ['desc', 'id', 'label']], '示例方案只有 id、label、desc');
  eq(keys("JSON.stringify(PROTOTYPE.pages.some((p) => 'fake' in p))"), false, '示例页面没有 fake');
  eq(keys("JSON.stringify(PROTOTYPE.pages.some((p) => p.states.some((s) => 'note' in s)))"), false, '示例状态没有 note');
  eq(keys("JSON.stringify('openQuestions' in PROTOTYPE)"), false, '示例没有 openQuestions');
  eq(keys('JSON.stringify([PROTOTYPE.pages.length, PROTOTYPE.pages.map((p) => p.states.length), PROTOTYPE.pages.some((p) => p.terminal)])'), [3, [4, 3, 3], true], '示例保留 3 个页面、各自状态和终端页面');
});
group('示例数据：每个状态都有改动或属于整页新增', () => {
  const a = load();
  const chg = JSON.parse(a.run(`JSON.stringify(PROTOTYPE.pages.map((p) => p.isNew === true || p.states.every((s) => (typeof s.html === 'string' ? [s.html] : Object.values(s.html)).every((h) => h.includes('data-chg')))))`));
  ok(chg.length === 3 && chg.every((v) => v === true), '每页要么 isNew，要么每个状态的 html 都含 data-chg');
  eq(JSON.parse(a.run("JSON.stringify(PROTOTYPE.pages.filter((p) => p.isNew).map((p) => p.id))")), ['detail', 'cli'], 'isNew 页面是 detail、cli');
  const listNormal = JSON.parse(a.run('JSON.stringify(PROTOTYPE.pages[0].states[0].html)'));
  ok(/<tbody data-chg="mod"[^>]*>(?:(?!<\/tbody>)[\s\S])*data-go="detail:normal"/.test(listNormal.a), '方案 A：带标记的 tbody 自己的内容里有 data-go="detail:normal"');
  const divInner = (html, openRe) => {
    const m = openRe.exec(html);
    if (!m) return '';
    const start = m.index + m[0].length;
    const tag = /<div\b|<\/div>/g;
    tag.lastIndex = start;
    let depth = 1;
    let t;
    while ((t = tag.exec(html))) {
      depth += t[0] === '</div>' ? -1 : 1;
      if (depth === 0) return html.slice(start, t.index);
    }
    return '';
  };
  ok(divInner(listNormal.b, /<div class="cards"[^>]*data-chg="mod"[^>]*>/).includes('data-go="detail:normal"'), '方案 B：带标记的 cards 自己的内容里有 data-go="detail:normal"');
  ok(/<tbody data-chg="mod" data-was="点订单行没有反应" data-note="点订单行进入订单详情页">/.test(listNormal.a), '方案 A 订单行标记：data-was 点订单行没有反应、data-note 点订单行进入订单详情页');
  ok(/<div class="cards" data-chg="mod" data-was="订单是表格，点订单行没有反应" data-note="订单改成卡片，点卡片进入订单详情页">/.test(listNormal.b), '方案 B 订单卡片标记：data-was 订单是表格，点订单行没有反应、data-note 订单改成卡片，点卡片进入订单详情页');
  const listStates = JSON.parse(a.run("JSON.stringify(PROTOTYPE.pages[0].states.slice(1).map((s) => s.html))"));
  ok(listStates.length === 3 && listStates.every((h) => (typeof h === 'string' ? [h] : Object.values(h)).every((x) => /<button disabled class="plain"/.test(x) || /<button class="plain" disabled/.test(x))), '订单列表空数据、加载中、出错状态里 disabled 导出按钮都带 class="plain"');
  const fill = HTML.slice(HTML.indexOf(START), HTML.indexOf(END));
  ['只放和现在产品不一样的页面，所有状态都和现在一样的页面不放。', '只放和现在产品不一样的状态，每个状态至少有一处 data-chg；整页新加的页面放它自己的各种状态。'].forEach((p) => ok(fill.includes(p), `填写区说明含「${p}」`));
});
group('主题与方案：显示规则 0 或 1 个时整组隐藏', () => {
  const none = load(mk(1));
  ok(none.$('schemeBar').hidden === true && none.$('themeBar').hidden === true, '1 个方案、没写 themes：两组都隐藏');
  const empty = load(mkT(1, []));
  ok(empty.$('schemeBar').hidden === true && empty.$('themeBar').hidden === true, '1 个方案、themes 为空数组：两组都隐藏');
  const one = load(mkT(1, THEMES.slice(0, 1)));
  ok(one.$('schemeBar').hidden === true && one.$('themeBar').hidden === true, '1 个方案、1 套主题：两组都隐藏');
  eq(one.errors.length, 0, '1 套主题不报错');
  const m1 = load(mkT(2, THEMES.slice(0, 1)));
  ok(m1.$('schemeBar').hidden === false && m1.$('themeBar').hidden === true, '2 个方案、1 套主题：只有方案组显示');
  const t2 = load(mkT(1, THEMES.slice(0, 2)));
  ok(t2.$('schemeBar').hidden === true && t2.$('themeBar').hidden === false, '1 个方案、2 套主题：只有主题组显示');
  eq(t2.buttons('themePick').length, 2, '只有主题组时是 2 个按钮');
  ok(/id="themeBar"[^>]*>\s*<span[^>]*>主题<\/span>/.test(HTML), '主题组带「主题」文字');
  ok(/id="schemeBar"[^>]*>\s*<span[^>]*>方案<\/span>/.test(HTML), '方案组带「方案」文字');
  ok(load(mk(2)).$('themeBar').hidden === true, '示例没写 themes 时主题组隐藏');
});

group('主题与方案：2～3 个时平铺按钮', () => {
  const a = load(mkT(3, THEMES.slice(0, 2)));
  ok(a.$('schemeBar').hidden === false && a.$('themeBar').hidden === false, '3 个方案、2 套主题：两组都显示');
  eq(schemeLabels(a), ['方案 A：表格', '方案 B：卡片', '方案 C：列表'], '方案按钮文字是「短名：特点」');
  eq(a.buttons('themePick').map((b) => b.textContent), THEME_TXT(2), '主题按钮文字等于 label');
  eq(a.pressed('schemePick'), [true, false, false], '当前方案 aria-pressed');
  eq(a.pressed('themePick'), [true, false], '当前主题 aria-pressed');
  eq([selectOf(a, 'schemePick'), selectOf(a, 'themePick')], [null, null], '2～3 个时没有下拉菜单');
  const b = load(mkT(2, THEMES.slice(0, 3)));
  eq(b.buttons('themePick').map((x) => x.textContent), THEME_TXT(3), '3 套主题平铺按钮');
  eq(selectOf(b, 'themePick'), null, '3 套主题没有下拉菜单');
  b.pick('themePick', 2);
  eq(b.pressed('themePick'), [false, false, true], '点第 3 个主题后选中项跟着变');
});

group('主题与方案：4 个及以上时下拉菜单', () => {
  const a = load(mk4(THEMES));
  ok(a.$('schemeBar').hidden === false && a.$('themeBar').hidden === false, '4 个方案、4 套主题：两组都显示');
  ok(selectOf(a, 'schemePick') !== null && selectOf(a, 'themePick') !== null, '两组都是 select');
  eq([a.buttons('schemePick').length, a.buttons('themePick').length], [0, 0], '下拉菜单时没有平铺按钮');
  eq(optTexts(a, 'schemePick'), ['方案 A：表格', '方案 B：卡片', '方案 C：紧凑列表', '方案 D：看板'], '方案选项按填写顺序列全部项');
  eq(optTexts(a, 'themePick'), THEME_TXT(4), '主题选项按填写顺序列全部项');
  eq([chosen(a, 'schemePick'), chosen(a, 'themePick')], [0, 0], '初始选中第一项');

  const five = load(mkT(1, THEMES.concat([{ id: 'x5', label: '第五套' }])));
  ok(selectOf(five, 'themePick') !== null, '5 套主题也是下拉菜单');
  eq(optTexts(five, 'themePick').length, 5, '5 套主题列出 5 项');
});

group('主题与方案：下拉菜单切换', () => {
  const a = load(mk4(THEMES));
  choose(a, 'schemePick', 2);
  eq(a.txt('schemeCurrent'), '当前：方案 C：紧凑列表', '下拉菜单选方案 C 后左栏当前方案');
  eq(a.txt('frameTitle'), '页一 · 态一', '选方案 C 后页面和状态不变');
  ok(a.srcdoc().includes('HTML_c') && !a.srcdoc().includes('HTML_a'), '框里是方案 C 同一页面和状态的内容');
  eq(chosen(a, 'schemePick'), 2, '收起时显示方案 C');
  eq(themeOf(a.srcdoc()), 'dark', '换方案后主题不变');

  choose(a, 'themePick', 3);
  eq(themeOf(a.srcdoc()), 'contrast', '下拉菜单选第 4 套主题后框带该主题 id');
  eq(chosen(a, 'themePick'), 3, '收起时显示第 4 套主题');
  eq(a.txt('schemeCurrent'), '当前：方案 C：紧凑列表', '换主题后方案不变');
  eq(a.txt('frameTitle'), '页一 · 态一', '换主题后页面和状态不变');
  ok(a.srcdoc().includes('HTML_c'), '换主题后仍是方案 C 的内容');
  eq(a.errors.length, 0, '下拉菜单操作不报错');
});

group('主题与方案：下拉菜单的无障碍名称', () => {
  const a = load(mk4(THEMES));
  eq(selectOf(a, 'schemePick').getAttribute('aria-label'), '方案', '方案下拉菜单 aria-label');
  eq(selectOf(a, 'themePick').getAttribute('aria-label'), '主题', '主题下拉菜单 aria-label');
});

group('主题与方案：下拉菜单换项后焦点留在菜单上', () => {
  [['schemePick', 2], ['themePick', 2]].forEach(([g, i]) => {
    const a = load(mk4(THEMES));
    selectOf(a, g).focus();
    ok(a.activeElement() === selectOf(a, g), `${g}：换项前焦点在菜单上`);
    choose(a, g, i);
    eq(a.errors.length, 0, `${g}：换项不报错`);
    ok(selectOf(a, g) !== null && a.activeElement() === selectOf(a, g), `${g}：换项后焦点仍在该组的下拉菜单上`);
    eq(chosen(a, g), i, `${g}：换项后选中第 3 项`);
    choose(a, g, 3);
    ok(selectOf(a, g) !== null && a.activeElement() === selectOf(a, g), `${g}：接着再换一项焦点仍在菜单上`);
    eq(chosen(a, g), 3, `${g}：接着选中第 4 项`);
  });
  const other = load(mk4(THEMES));
  selectOf(other, 'themePick').focus();
  choose(other, 'schemePick', 1);
  eq(chosen(other, 'schemePick'), 1, '焦点在主题菜单时换方案：方案换了');
  ok(other.activeElement() === selectOf(other, 'themePick'), '焦点在主题菜单时换方案：焦点仍在主题菜单');
  const idle = load(mk4(THEMES));
  eq(idle.activeElement().tagName, 'BODY', '刚加载时焦点不在菜单上');
  choose(idle, 'schemePick', 1);
  choose(idle, 'themePick', 1);
  eq(idle.errors.length, 0, '焦点不在菜单上时换项不报错');
  eq([chosen(idle, 'schemePick'), chosen(idle, 'themePick')], [1, 1], '焦点不在菜单上时换项照常生效');
  eq(idle.activeElement().tagName, 'BODY', '焦点不在菜单上时换项不抢焦点');
});

group('主题：只声明 1 套时不显示主题组，框里仍带主题 id', () => {
  const a = load(mkT(2, THEMES.slice(0, 1)));
  ok(a.$('themeBar').hidden === true, '主题组隐藏');
  ok(a.srcdoc().includes('<html data-theme="dark">'), '网页页面带 data-theme="dark"');
  a.pick('pagePick', 2);
  ok(a.srcdoc().includes('<pre>') && a.srcdoc().includes('TERM_LINE_ONE'), '切到了终端页面');
  ok(a.srcdoc().includes('<html data-theme="dark">'), '终端页面也带 data-theme="dark"');
  eq(a.errors.length, 0, '不报错');
});

group('主题与方案：页面、状态始终平铺按钮', () => {
  const d = mkT(2, THEMES.slice(0, 2));
  d.pages.push({ id: 'p4', name: '页四', states: [{ id: 'q1', name: '一', html: '<p>Q</p>' }] });
  d.pages[0].states = ['1', '2', '3', '4', '5'].map((n) => ({ id: 's' + n, name: '态' + n, html: '<p>X' + n + '</p>' }));
  const a = load(d);
  eq(a.errors.length, 0, '4 个页面、5 个状态不报错');
  eq(a.buttons('pagePick').length, 4, '4 个页面仍是 4 个按钮');
  eq(a.buttons('statePick').length, 5, '5 个状态仍是 5 个按钮');
  eq([selectOf(a, 'pagePick'), selectOf(a, 'statePick')], [null, null], '页面和状态没有下拉菜单');
});

group('主题：打开时用第一项，不看系统外观', () => {
  const dark = load(mkT(2, THEMES.slice(0, 2)), makeMedia(false));
  eq(themeOf(dark.srcdoc()), 'dark', '暗黑排第一、系统浅色：框带 data-theme="dark"');
  ok(dark.srcdoc().includes('<html data-theme="dark">'), 'srcdoc 里是 <html data-theme="dark">');
  eq(dark.pressed('themePick'), [true, false], '系统浅色时当前主题仍是暗黑');
  const light = load(mkT(2, [THEMES[1], THEMES[0]]), makeMedia(true));
  eq(themeOf(light.srcdoc()), 'light', '浅色排第一、系统深色：框带 data-theme="light"');
  const m = makeMedia(false);
  const a = load(mkT(2, THEMES.slice(0, 2)), m);
  m.set(true);
  eq(themeOf(a.srcdoc()), 'dark', '系统外观变化后主题不变');
});

group('主题：框里页面根元素带主题 id', () => {
  const a = load(mkT(2, THEMES.slice(0, 2)));
  ok(a.srcdoc().includes('<html data-theme="dark">'), '网页页面带 data-theme');
  a.pick('pagePick', 2);
  ok(a.srcdoc().includes('<pre>') && a.srcdoc().includes('TERM_LINE_ONE'), '切到了终端页面');
  ok(a.srcdoc().includes('<html data-theme="dark">'), '终端页面也带 data-theme');
  a.pick('themePick', 1);
  ok(a.srcdoc().includes('<html data-theme="light">'), '终端页面切主题后带新主题 id');

  const none = load(mk(2));
  ok(!none.srcdoc().includes('data-theme'), '没有声明主题：网页页面 srcdoc 不含 data-theme');
  none.pick('pagePick', 2);
  ok(!none.srcdoc().includes('data-theme'), '没有声明主题：终端页面 srcdoc 不含 data-theme');
  ok(!load(mkT(2, [])).srcdoc().includes('data-theme'), 'themes 为空数组：srcdoc 不含 data-theme');
  ok(!load().srcdoc().includes('data-theme'), '示例原型 srcdoc 不含 data-theme');
});

group('主题：切换只换主题，其余不变', () => {
  const a = load(mkT(3, [THEMES[1], THEMES[0]]));
  a.pick('schemePick', 1);
  a.pick('pagePick', 1);
  a.pick('statePick', 1);
  const before = {
    title: a.txt('frameTitle'),
    current: a.txt('schemeCurrent'),
    pressed: [a.pressed('schemePick'), a.pressed('pagePick'), a.pressed('statePick')],
  };
  ok(a.srcdoc().includes('data-theme="light"') && a.srcdoc().includes('P2T2'), '切换前是浅色、页二乙');
  a.pick('themePick', 1);
  ok(a.srcdoc().includes('<html data-theme="dark">'), '切到暗黑后 srcdoc 带暗黑标记');
  eq(a.theme(), null, '切主题后外壳根元素不带主题标记，外壳配色不变');
  ok(a.srcdoc().includes('P2T2'), '内容不变');
  eq(a.txt('frameTitle'), before.title, '切主题后框上方标题不变');
  eq(a.txt('schemeCurrent'), before.current, '切主题后左栏当前方案不变');
  eq([a.pressed('schemePick'), a.pressed('pagePick'), a.pressed('statePick')], before.pressed, '切主题后方案、页面、状态选中项不变');
  eq(a.pressed('themePick'), [false, true], '主题选中项跟着变');
  eq(a.errors.length, 0, '切主题不报错');
});

group('主题：切方案、页面、状态、data-go 后主题不变', () => {
  const a = load(mkT(3, [THEMES[1], THEMES[0]]));
  a.pick('themePick', 1);
  a.pick('schemePick', 2);
  eq(themeOf(a.srcdoc()), 'dark', '切方案后仍是暗黑');
  a.pick('statePick', 1);
  eq(themeOf(a.srcdoc()), 'dark', '切状态后仍是暗黑');
  a.pick('pagePick', 1);
  eq(themeOf(a.srcdoc()), 'dark', '切页面后仍是暗黑');
  a.pick('pagePick', 0);
  a.pick('statePick', 1);
  a.post('p2:t2');
  eq(a.txt('frameTitle'), '页二 · 乙', 'data-go 跳转生效');
  eq(themeOf(a.srcdoc()), 'dark', 'data-go 跳转后仍是暗黑');
  eq(a.pressed('themePick'), [false, true], '主题按钮选中项仍是暗黑');
});

group('主题：填写有误', () => {
  const reason = (a) => String(a.srcdoc().split('<br>')[1] || '');
  const noLabel = load(mkT(2, [THEMES[0], { id: 'light' }]));
  ok(noLabel.srcdoc().includes('原型填写有误'), '主题缺 label：框里显示「原型填写有误」');
  ok(reason(noLabel).includes('第 2 项') && reason(noLabel).includes('label'), '主题缺 label：说明第 2 项缺 label');
  const noId = load(mkT(2, [{ label: '无 id' }, THEMES[1]]));
  ok(noId.srcdoc().includes('原型填写有误'), '主题缺 id：框里显示「原型填写有误」');
  ok(reason(noId).includes('第 1 项') && reason(noId).includes('id'), '主题缺 id：说明第 1 项缺 id');
  const dup = load(mkT(2, [{ id: 'same_id', label: '甲' }, { id: 'same_id', label: '乙' }]));
  ok(dup.srcdoc().includes('原型填写有误'), '主题 id 重复：框里显示「原型填写有误」');
  ok(reason(dup).includes('same_id'), '主题 id 重复：出错项含重复的 id');
  ok(noLabel.broken() && noId.broken() && dup.broken(), '三种出错都走外壳统一的出错画面');
});

group('主题：外壳结构与竖线样式', () => {
  const tag = (id) => (new RegExp('<\\w+[^>]*\\sid="' + id + '"[^>]*>').exec(HTML) || [''])[0];
  ok(tag('themeBar') !== '', 'HTML 里有 id=themeBar 的元素');
  ok(tag('themePick') !== '', 'HTML 里有 id=themePick 的元素');
  ok(/\shidden(?=[\s>])/.test(tag('themeBar')), 'themeBar 初始带 hidden');
  const at = (s) => HTML.indexOf(s);
  ok(at('id="schemeBar"') > at('frame-right') && at('id="schemeBar"') < at('id="themeBar"') && at('id="themeBar"') < at('id="stage"'),
    '方案组在前、主题组在后，都在框上方');
  const themeBar = /id="themeBar"[\s\S]*?id="themePick"/.test(HTML);
  ok(themeBar, 'themePick 在 themeBar 里面');

  const css = (/<style>([\s\S]*?)<\/style>/.exec(HTML) || ['', ''])[1];
  const rules = [...css.matchAll(/([^{}]+)\{([^}]*)\}/g)]
    .filter((m) => /border-left:\s*1px\s+solid\s+var\(--shell-line\)/.test(m[2]));
  ok(rules.length > 0, '样式里有 border-left: 1px solid var(--shell-line) 的竖线规则');
  ok(rules.every((m) => m[1].includes('#themeBar') && m[1].includes('#schemeBar') && m[1].includes(':not([hidden])')),
    '竖线只作用于主题组，并且依赖方案组没有隐藏');
  ok(rules.some((m) => /#schemeBar:not\(\[hidden\]\)\s*\+\s*#themeBar/.test(m[1])), '竖线选择器是 #schemeBar:not([hidden]) + #themeBar');
});

group('主题：填写区说明', () => {
  const fill = HTML.slice(HTML.indexOf(START), HTML.indexOf(END));
  ['themes', 'data-theme', '第一套'].forEach((p) => ok(fill.includes(p), `填写区说明含「${p}」`));
  const a = load();
  eq(JSON.parse(a.run("JSON.stringify('themes' in PROTOTYPE)")), false, '示例数据里没有 themes');
});
const walkAll = (a) => {
  const seen = new Set();
  const out = [];
  const rec = (e) => { if (seen.has(e)) return; seen.add(e); out.push(e); e.children.forEach(rec); };
  a.all().forEach(rec);
  return out;
};
const norm = (e) => e.textContent.replace(/\s+/g, ' ').trim();
const toggleEl = (a) => walkAll(a).find((e) => (e.listeners.click || []).length && norm(e).includes('标出改动'));
const flip = (a) => { const t = toggleEl(a); if (t) t.click(); };
const toggleText = (a) => { const t = toggleEl(a); return t ? norm(t) : '(找不到开关)'; };
const entryEl = (a, note) => {
  const hits = walkAll(a).filter((e) => norm(e).includes(note));
  const deepest = hits.filter((e) => !e.children.some((c) => norm(c).includes(note)));
  const leaf = deepest[0];
  if (!leaf) return null;
  for (let n = leaf; n; n = n.parent) {
    if (n.tagName === 'BUTTON' || (n.listeners.click || []).length) return n;
  }
  return leaf;
};
const entryCount = (a, note) => walkAll(a).filter((e) => norm(e).includes(note) && !e.children.some((c) => norm(c).includes(note))).length;
const isDisabled = (e) => e.disabled === true || e.getAttribute('disabled') !== null || e.getAttribute('aria-disabled') === 'true';
const canClick = (e) => !!e && !isDisabled(e) && (e.listeners.click || []).length > 0;
const listText = (a) => walkAll(a).map(norm).join('\n');
const has = (a, s) => walkAll(a).some((e) => norm(e).includes(s));

const stubEl = (tag, attrs, text) => {
  const e = elem(tag, attrs);
  e._text = text || '';
  e.style = {};
  e.classList = { add() {}, remove() {}, toggle() {}, contains: () => false };
  e.getBoundingClientRect = () => ({ top: 100, left: 10, right: 110, bottom: 130, width: 100, height: 30, x: 10, y: 100 });
  ['scrollIntoView', 'remove', 'before', 'after', 'prepend', 'append', 'appendChild', 'insertBefore',
    'insertAdjacentElement', 'insertAdjacentHTML', 'removeAttribute'].forEach((n) => { e[n] = (x) => x; });
  e.appendChild = (x) => { x.parent = e; return x; };
  e.append = e.appendChild;
  e.remove = () => { e.removed = true; };
  e.parentElement = null;
  e.offsetParent = null;
  e.contains = () => false;
  e.querySelector = () => null;
  e.querySelectorAll = () => [];
  return e;
};
const richFrame = (srcdoc, opts = {}) => {
  const doc = new Doc('');
  const L = {};
  const posts = [];
  const errors = [];
  const parent = { postMessage: (m) => posts.push(m) };
  const bodyHtml = srcdoc.replace(/<script[\s\S]*?<\/script>/gi, '').replace(/<style[\s\S]*?<\/style>/gi, '');
  const els = [...bodyHtml.matchAll(/<(\w+)((?:\s+[\w-]+(?:="[^"]*")?)*)\s*>/g)]
    .filter((m) => /data-(chg|round)(?=[\s=]|$)/i.test(m[2]))
    .map((m) => {
      const attrs = {};
      [...m[2].matchAll(/([\w-]+)(?:="([^"]*)")?/g)].forEach((x) => { attrs[x[1].toLowerCase()] = x[2] === undefined ? '' : x[2]; });
      const rest = bodyHtml.slice(m.index + m[0].length);
      const end = rest.indexOf('</' + m[1] + '>');
      const e = stubEl(m[1], attrs, (end < 0 ? '' : rest.slice(0, end)).replace(/<[^>]*>/g, ''));
      const plain = e.getBoundingClientRect;
      e.getBoundingClientRect = () => (opts.rectOf && opts.rectOf(e)) || plain();
      return e;
    });
  const matchSel = (e, sel) => {
    const m = /^\[([\w-]+)(?:="([^"]*)")?\]$/.exec(sel);
    if (m) return m[1] in e.attributes && (m[2] === undefined || e.attributes[m[1]] === m[2]);
    return sel === '*' || sel.toUpperCase() === e.tagName;
  };
  const query = (sel) => els.filter((e) => sel.split(',').some((p) => matchSel(e, p.trim())));
  doc.querySelectorAll = query;
  doc.querySelector = (sel) => query(sel)[0] || null;
  doc.head = stubEl('head');
  doc.readyState = 'complete';
  const created = [];
  const timers = [];
  const ros = [];
  const frames = [];
  const flushFrames = () => { frames.splice(0).forEach((cb) => { if (cb) cb(16); }); };
  doc.createElement = (t) => {
    const e = stubEl(t);
    const plain = e.getBoundingClientRect;
    e.getBoundingClientRect = () => (opts.rectOf && opts.rectOf(e)) || plain();
    created.push(e);
    return e;
  };
  const height = opts.height ?? 3000;
  const scrolls = [];
  const maxScroll = () => Math.max(0, height - ctx.innerHeight);
  const fireScroll = () => [].concat(L.scroll || [], doc.listeners.scroll || []).forEach((f) => { try { f({ type: 'scroll' }); } catch (err) { errors.push(err); } });
  const moveTo = (y) => {
    if (typeof y !== 'number') return;
    scrolls.push(y);
    const target = Math.min(Math.max(y, 0), maxScroll());
    const moved = target !== ctx.scrollY;
    ctx.scrollY = target;
    if (moved) fireScroll();
  };
  [doc.documentElement, doc.body].forEach((e) => {
    Object.assign(e, { scrollHeight: height, offsetHeight: height, clientHeight: opts.innerHeight ?? 800 });
    e.getBoundingClientRect = () => ({ top: -ctx.scrollY, left: 0, right: 1000, bottom: height - ctx.scrollY, width: 1000, height, x: 0, y: -ctx.scrollY });
    Object.defineProperty(e, 'scrollTop', { get: () => ctx.scrollY, set: moveTo });
  });
  doc.scrollingElement = doc.documentElement;
  const root = doc.documentElement;
  root.className = opts.rootClass || '';
  const tokens = () => String(root.className).split(/\s+/).filter(Boolean);
  const setTokens = (list) => { root.className = list.join(' '); };
  root.classList = {
    add: (...c) => setTokens([...new Set([...tokens(), ...c])]),
    remove: (...c) => setTokens(tokens().filter((t) => !c.includes(t))),
    contains: (c) => tokens().includes(c),
    toggle: (c, force) => {
      const on = force === undefined ? !tokens().includes(c) : force;
      setTokens(on ? [...new Set([...tokens(), c])] : tokens().filter((t) => t !== c));
      return on;
    },
  };
  Object.assign(doc.body, { style: {}, appendChild: (x) => { x.parent = doc.body; return x; }, append: (x) => x, querySelectorAll: query, querySelector: (s) => query(s)[0] || null });
  const ctx = {
    document: doc, console, parent, top: parent, innerWidth: opts.innerWidth ?? 1000, innerHeight: opts.innerHeight ?? 800, scrollX: 0, scrollY: 0,
    scrollTo: (x, y) => moveTo(typeof x === 'object' ? x.top : y), scroll: (x, y) => moveTo(typeof x === 'object' ? x.top : y), getComputedStyle: (el) => (opts.computedOf && opts.computedOf(el)) || {},
    requestAnimationFrame(cb) { if (!opts.raf) return 0; frames.push(cb); return frames.length; }, cancelAnimationFrame(id) { if (frames[id - 1]) frames[id - 1] = null; },
    setTimeout: (fn, ms) => { timers.push({ fn, ms }); return timers.length; }, clearTimeout: (id) => { if (timers[id - 1]) timers[id - 1].cleared = true; }, setInterval() { return 0; }, clearInterval() {},
    matchMedia: (q) => ({ matches: !!opts.reducedMotion && /prefers-reduced-motion/.test(q), addEventListener() {}, removeEventListener() {} }),
    MutationObserver: class { observe() {} disconnect() {} }, ResizeObserver: class { constructor(cb) { ros.push(cb); } observe() {} disconnect() {} },
  };
  ctx.window = ctx;
  ctx.addEventListener = (t, f) => { (L[t] = L[t] || []).push(f); };
  if (opts.setup) opts.setup({ doc, els, stubEl });
  runScripts(ctx, extractScripts(srcdoc), (err) => errors.push(err));
  const scrollInside = (sc, y) => {
    sc.scrollTop = y;
    const ev = { type: 'scroll', target: sc };
    [].concat(L.scroll || [], doc.listeners.scroll || [], sc.listeners.scroll || []).forEach((f) => { try { f(ev); } catch (err) { errors.push(err); } });
  };
  const resize = () => {
    [].concat(L.resize || [], doc.listeners.resize || []).forEach((f) => { try { f({ type: 'resize' }); } catch (err) { errors.push(err); } });
    ros.forEach((cb) => { try { cb([], {}); } catch (err) { errors.push(err); } });
  };
  const receive = (data) => {
    const ev = { data, source: parent, origin: 'null', type: 'message' };
    [].concat(L.message || [], doc.listeners.message || []).forEach((f) => { try { f(ev); } catch (err) { errors.push(err); } });
  };
  const scrollAt = (y) => {
    ctx.scrollY = y;
    fireScroll();
  };
  const lastScroll = () => (scrolls.length ? Math.min(scrolls[scrolls.length - 1], maxScroll()) : 0);
  const fire = (type) => [].concat(L[type] || [], doc.listeners[type] || []).forEach((f) => { try { f({ type }); } catch (err) { errors.push(err); } });
  return { posts, errors, receive, created, root: doc.documentElement, scrolls, scrollAt, scrollInside, resize, flushFrames, lastScroll, height, els, timers, fire };
};
const settle = (a) => {
  const fr = richFrame(a.srcdoc());
  fr.posts.filter((p) => typeof p?.go !== 'string').forEach((p) => a.send(p));
  return fr;
};

const CHG_ALL = '<header><h1>订单</h1><button data-chg="add" data-note="导出按钮">导出</button></header>'
  + '<main><p data-chg="mod" data-was="蓝色保存" data-note="保存按钮改色">保存</p><div data-chg="del" data-note="打印按钮"></div></main>';
const CHG_ROUND = '<main><p data-chg="add" data-note="筛选栏">筛</p><p data-chg="mod" data-was="旧标题" data-note="标题文字">标</p>'
  + '<p data-round="add" data-note="按意见加的提示">示</p></main>';
const CHG_BOTH = '<main><p data-chg="add" data-note="只带本次的块">甲</p>'
  + '<p data-chg="add" data-round="mod" data-prev="上一版样子" data-note="同时带两种的块">乙</p></main>';
const chgData = (over) => Object.assign({
  title: '标记', version: 1, schemes: [{ id: 'a', label: '方案 A', desc: '甲' }, { id: 'b', label: '方案 B', desc: '乙' }],
  themes: [{ id: 'dark', label: '暗' }, { id: 'light', label: '亮' }],
  pages: [
    { id: 'p1', name: '订单页', states: [
      { id: 'all', name: '三处', html: CHG_ALL },
      { id: 'none', name: '无改动', html: '<main><p>平平无奇</p></main>' },
      { id: 'round', name: '带意见', html: CHG_ROUND },
      { id: 'both', name: '两种都有', html: CHG_BOTH },
      { id: 'delround', name: '删除加意见', html: '<main><p data-chg="del" data-note="删甲"></p><p data-chg="add" data-note="加乙">乙</p><p data-round="add" data-note="轮丙">丙</p><p data-round="del" data-note="轮删"></p></main>' },
      { id: 'twodel', name: '两处删除', html: '<main><p data-chg="del" data-note="删一"></p><p data-chg="del" data-note="删二"></p></main>' },
    ] },
    { id: 'p2', name: '新页', isNew: true, states: [
      { id: 'n1', name: '默认', html: '<main><p data-chg="add" data-note="某个块">块</p></main>' },
    ] },
    { id: 'p3', name: '终端页', terminal: true, states: [
      { id: 't1', name: '一步', html: '前缀 <span data-chg="mod" data-was="旧文字" data-note="提示那句话">新文字</span>\n<span data-chg="del" data-note="旧提示行"></span>' },
    ] },
  ],
}, over || {});
const oneState = (html) => chgData({ pages: [{ id: 'p1', name: '页', states: [{ id: 's', name: '态', html }] }] });

group('改动标记：开关', () => {
  const a = load(chgData());
  eq(toggleText(a), '■ 标出改动：开', '打开原型时开关文字');
  const before = a.srcdoc();
  const sent0 = a.sent().length;
  flip(a);
  eq(toggleText(a), '□ 标出改动：关', '点一下变成关');
  eq(a.srcdoc(), before, '关标记不重载框（滚动位置才不会丢）');
  ok(a.sent().length > sent0, '关标记时要通知框');
  a.pick('statePick', 1);
  eq(toggleText(a), '□ 标出改动：关', '切状态后仍是关');
  a.pick('pagePick', 1);
  eq(toggleText(a), '□ 标出改动：关', '切页面后仍是关');
  a.pick('schemePick', 1);
  eq(toggleText(a), '□ 标出改动：关', '切方案后仍是关');
  a.pick('themePick', 1);
  eq(toggleText(a), '□ 标出改动：关', '切主题后仍是关');
  const sent1 = a.sent().length;
  flip(a);
  eq(toggleText(a), '■ 标出改动：开', '再点一下变回开');
  ok(a.sent().length > sent1, '开标记时要通知框');
  eq(a.errors.length, 0, '开关不报错');
});

group('改动标记：开关保持开时切换', () => {
  const a = load(chgData());
  a.pick('statePick', 2);
  a.pick('schemePick', 1);
  eq(toggleText(a), '■ 标出改动：开', '开着时切状态、方案后仍是开');
});

group('改动列表：只有本次改动不分组', () => {
  const a = load(chgData());
  settle(a);
  ok(!a.broken(), '声明正确时不报填写有误');
  ok(has(a, '本次改动 3 处'), '标题「本次改动 3 处」');
  ok(!has(a, '相对现在的产品'), '只有本次改动时没有「相对现在的产品」分组');
  ok(!has(a, '这一轮按意见改的'), '只有本次改动时没有「这一轮按意见改的」分组');
  const add = entryEl(a, '导出按钮');
  const mod = entryEl(a, '保存按钮改色');
  const del = entryEl(a, '打印按钮');
  ok(add && norm(add).includes('新增') && norm(add).indexOf('新增') < norm(add).indexOf('导出按钮'), '新增条目：类型角标在前、描述在后');
  ok(mod && norm(mod).includes('修改') && norm(mod).indexOf('修改') < norm(mod).indexOf('保存按钮改色'), '修改条目：类型角标在前、描述在后');
  ok(del && norm(del).includes('删除'), '删除条目带「删除」角标');
});

group('改动列表：切状态后 N 随当前状态变', () => {
  const a = load(chgData());
  a.pick('statePick', 1);
  settle(a);
  ok(!has(a, '本次改动'), '无改动状态：不显示标题');
  ok(has(a, '这个状态没有改动'), '无改动状态：「这个状态没有改动」');
  a.pick('statePick', 0);
  settle(a);
  ok(has(a, '本次改动 3 处'), '回到三处的状态后 N 变回 3');
  ok(!has(a, '这个状态没有改动'), '有改动的状态没有「这个状态没有改动」');
});

group('改动列表：data-round 按普通属性对待', () => {
  const a = load(chgData());
  a.pick('statePick', 2);
  settle(a);
  ok(!a.broken(), '带 data-round 的页面不报填写有误');
  ok(has(a, '本次改动 2 处'), '只算 data-chg 的 2 处');
  ok(!entryEl(a, '按意见加的提示'), 'data-round 的元素不进列表');
  ok(!has(a, '相对现在的产品') && !has(a, '这一轮按意见改的'), '没有分组小标题');
  ok(!/本轮/.test(listText(a)), '列表里没有「本轮」字样');
  ok(!a.srcdoc().includes('#0D9488'), '框里没有青色样式');
});

group('改动列表：同一元素带 data-chg 和 data-round 只按 data-chg', () => {
  const a = load(chgData());
  a.pick('statePick', 3);
  settle(a);
  ok(!a.broken(), '不报填写有误');
  ok(has(a, '本次改动 2 处'), '两个 data-chg 元素共 2 处');
  eq(entryCount(a, '同时带两种的块'), 1, '同时带两种的元素只出现一条');
  const both = entryEl(a, '同时带两种的块');
  ok(both && norm(both).includes('新增') && !norm(both).includes('本轮'), '条目角标是「新增」，不是本轮角标');
  ok(!has(a, '相对现在的产品') && !has(a, '这一轮按意见改的'), '没有分组小标题');
});

group('改动列表：data-round 不触发填写有误、不画标记', () => {
  [
    '<p data-round="mod" data-note="n">x</p>',
    '<p data-round="bar" data-note="n">x</p>',
    '<p data-round="add">x</p>',
    '<p data-prev="旧" data-note="n">x</p>',
  ].forEach((html) => {
    const a = load(oneState(html));
    settle(a);
    ok(!a.broken(), `${html}：不报填写有误`);
    eq(a.txt('frameTitle'), '页 · 态', `${html}：框标题正常`);
    ok(has(a, '这个状态没有改动') && !has(a, '本次改动'), `${html}：不进改动列表`);
    ok(!a.srcdoc().includes('#6366F1'), `${html}：不画标记`);
  });
});

group('填写区注释：改动标记一段只讲紫色的改动', () => {
  const fill = HTML.slice(HTML.indexOf(START), HTML.indexOf(END));
  ['相对现在产品的改动', '紫色', '现在产品里原来的样子', 'data-was', 'data-note', 'data-chg'].forEach((p) => ok(fill.includes(p), `填写区注释含「${p}」`));
  ['data-round', 'data-prev', '本轮'].forEach((p) => ok(!fill.includes(p), `填写区注释不含「${p}」`));
});

group('改动列表：点击定位', () => {
  const a = load(chgData());
  settle(a);
  const n0 = a.sent().length;
  ok(canClick(entryEl(a, '导出按钮')), '新增条目可点');
  if (entryEl(a, '导出按钮')) entryEl(a, '导出按钮').click();
  const n1 = a.sent().length;
  ok(n1 > n0, '点新增条目后外壳通知框定位');
  const first = JSON.stringify(a.sent()[n1 - 1]);
  ok(canClick(entryEl(a, '保存按钮改色')), '修改条目可点');
  if (entryEl(a, '保存按钮改色')) entryEl(a, '保存按钮改色').click();
  const n2 = a.sent().length;
  ok(n2 > n1, '点修改条目后外壳通知框定位');
  ok(JSON.stringify(a.sent()[n2 - 1]) !== first, '不同条目发给框的定位消息不同');
  ok(canClick(entryEl(a, '打印按钮')), '标记开着时删除条目可点');
  if (entryEl(a, '打印按钮')) entryEl(a, '打印按钮').click();
  ok(a.sent().length > n2, '点删除条目也能定位到占位条');
  ok(!has(a, '标记关着，占位条不显示'), '标记开着时没有关着的提示');
  const fr = richFrame(a.srcdoc());
  a.sent().forEach((m) => fr.receive(m));
  eq(fr.errors.length, 0, '框收到外壳消息不报错');
});

group('改动列表：标记关着时删除条目', () => {
  const a = load(chgData());
  settle(a);
  flip(a);
  const del = entryEl(a, '打印按钮');
  ok(!!del && isDisabled(del), '标记关着时删除条目 disabled');
  ok(has(a, '标记关着，占位条不显示'), '下面有提示「标记关着，占位条不显示」');
  ok(canClick(entryEl(a, '导出按钮')), '标记关着时新增条目仍可点');
  flip(a);
  ok(canClick(entryEl(a, '打印按钮')), '标记打开后删除条目恢复可点');
  ok(!has(a, '标记关着，占位条不显示'), '标记打开后提示消失');
});

group('改动列表：整页新增的页面', () => {
  const a = load(chgData());
  ok(norm(a.buttons('pagePick')[1]).includes('新增'), '整页新增页面的按钮带「新增」标签');
  ok(!norm(a.buttons('pagePick')[0]).includes('新增'), '普通页面的按钮没有「新增」标签');
  a.pick('pagePick', 1);
  settle(a);
  ok(has(a, '本次改动 1 处'), '标题「本次改动 1 处」');
  const e = entryEl(a, '整页新增');
  ok(e && norm(e).includes('新增'), '有一条「新增 整页新增」');
  ok(!canClick(e), '这一条不能点');
  ok(!has(a, '某个块'), 'html 里写的改动属性不进列表');
});

group('改动列表：终端页面', () => {
  const a = load(chgData());
  a.pick('pagePick', 2);
  settle(a);
  ok(!a.broken(), '终端页面声明正确不报错');
  ok(has(a, '本次改动 2 处'), '终端页面 span 上的改动计入「本次改动 2 处」');
  ok(entryEl(a, '提示那句话') && norm(entryEl(a, '提示那句话')).includes('修改'), '终端页面的修改条目');
  ok(entryEl(a, '旧提示行') && norm(entryEl(a, '旧提示行')).includes('删除'), '终端页面的删除条目');
});

group('改动标记：填写有误', () => {
  const reason = (a) => String(a.srcdoc().split('<br>')[1] || '');
  const cases = [
    ['data-chg 值不是 add/mod/del', '<p data-chg="foo" data-note="n">x</p>', 'data-chg'],
    ['mod 缺 data-was', '<p data-chg="mod" data-note="n">x</p>', 'data-was'],
    ['缺 data-note', '<p data-chg="add">x</p>', 'data-note'],
  ];
  cases.forEach(([name, html, attr]) => {
    const a = load(oneState(html));
    settle(a);
    eq(a.txt('frameTitle'), '原型填写有误', `${name}：框标题`);
    ok(a.srcdoc().includes('原型填写有误'), `${name}：框里显示「原型填写有误」`);
    ok(reason(a).includes(attr), `${name}：出错原因里写明 ${attr}`);
    ok(a.broken(), `${name}：走统一的出错画面`);
  });
});
const hiddenWhenOff = (srcdoc) => {
  const css = [...srcdoc.matchAll(/<style>([\s\S]*?)<\/style>/g)].map((m) => m[1]).join('\n');
  const out = new Set();
  [...css.matchAll(/([^{}]+)\{([^}]*)\}/g)].filter((m) => /display:\s*none/.test(m[2])).forEach((m) => {
    m[1].split(',').forEach((sel) => { const c = /^\s*\.marks-off\s+\.([\w-]+)\s*$/.exec(sel); if (c) out.add(c[1]); });
  });
  return out;
};
const rootOff = (fr) => String(fr.root.className || '').split(/\s+/).includes('marks-off');

group('改动标记：框根元素随开关变化', () => {
  const a = load(chgData());
  const fr = settle(a);
  ok(!rootOff(fr), '初始标记开，框根元素没有 marks-off');
  const n0 = a.sent().length;
  flip(a);
  a.sent().slice(n0).forEach((m) => fr.receive(m));
  ok(rootOff(fr), '关标记后把外壳消息转给框，框根元素带 marks-off');
  const n1 = a.sent().length;
  flip(a);
  a.sent().slice(n1).forEach((m) => fr.receive(m));
  ok(!rootOff(fr), '再开标记后 marks-off 去掉');
  eq(fr.errors.length, 0, '框处理开关消息不报错');
});

group('改动列表：标记关着时点新增、修改条目照样出遮罩', () => {
  ['导出按钮', '保存按钮改色'].forEach((note) => {
    const a = load(chgData());
    const fr = settle(a);
    flip(a);
    a.sent().forEach((m) => fr.receive(m));
    ok(rootOff(fr), `${note}：框里标记已关`);
    const hidden = hiddenWhenOff(a.srcdoc());
    const sentBefore = a.sent().length;
    const createdBefore = fr.created.length;
    const e = entryEl(a, note);
    ok(canClick(e), `${note}：标记关着时仍可点`);
    if (e) e.click();
    a.sent().slice(sentBefore).forEach((m) => fr.receive(m));
    const fresh = fr.created.slice(createdBefore);
    ok(fresh.length >= 1, `${note}：框里新增了遮罩元素`);
    ok(fresh.every((x) => {
      for (let n = x; n; n = n.parent) {
        if (String(n.className || '').split(/\s+/).some((c) => hidden.has(c))) return false;
      }
      return true;
    }), `${note}：遮罩元素及其祖先不在标记关时被隐藏的层里`);
    eq(fr.errors.length, 0, `${note}：框处理定位消息不报错`);
  });
});

group('改动列表：标记关着时提示只在标题行里写一次', () => {
  const HINT = '标记关着，占位条不显示';
  const titleRow = (a, title, desc) => walkAll(a).find((e) => norm(e).includes(title) && norm(e).includes(HINT) && !norm(e).includes(desc));
  const a = load(chgData());
  a.pick('statePick', 4);
  settle(a);
  ok(!has(a, HINT), '标记开着时没有提示');
  flip(a);
  ok(!!titleRow(a, '本次改动 2 处', '删甲'), '提示和「本次改动 N 处」在同一行，这一行里没有小块');
  eq(entryCount(a, HINT), 1, '只有一条删除，提示 1 处');
  const del = entryEl(a, '删甲');
  ok(del && !norm(del).includes(HINT), '删除小块里没有提示');
  const sibs = del && del.parent ? del.parent.children : [];
  ok(!sibs.some((c) => norm(c).includes(HINT)), '删除小块旁边没有单独一行提示');
  ok(!!del && isDisabled(del), '删除小块点了没有反应');
  ok(canClick(entryEl(a, '加乙')), '新增小块照常可点');
  const b = load(chgData());
  b.pick('statePick', 5);
  settle(b);
  flip(b);
  eq(entryCount(b, HINT), 1, '两条删除，提示仍只在标题行出现 1 次');
  ok(!!titleRow(b, '本次改动 2 处', '删一') && !!titleRow(b, '本次改动 2 处', '删二'), '提示在标题行里');
  flip(b);
  ok(!has(b, HINT), '标记打开后提示消失');
});

group('改动标记：属性写法', () => {
  const noValue = load(oneState('<p data-chg data-note="x">x</p>'));
  settle(noValue);
  eq(noValue.txt('frameTitle'), '原型填写有误', '不带值的 data-chg：框标题');
  ok(noValue.srcdoc().includes('原型填写有误'), '不带值的 data-chg：框里显示「原型填写有误」');
  const upper = load(oneState('<p DATA-CHG="add" DATA-NOTE="大写属性">x</p>'));
  settle(upper);
  ok(!upper.broken(), '大写属性名是合法写法，不报填写有误');
  ok(has(upper, '本次改动 1 处'), '大写属性名：本次改动 1 处');
  ok(entryEl(upper, '大写属性') && norm(entryEl(upper, '大写属性')).includes('新增'), '大写属性名：列表里有新增条目');
});
const NONE = { f: { srcdoc: '', listeners: {} }, win: { sent: [] }, fr: { errors: [], scrolls: [], posts: [], scrollAt() {}, lastScroll: () => -1, receive() {} } };
const C = (list, i) => list[i] || NONE;
const SIDE_H = { A: 3000, B: 2000, C: 4000, D: 2500 };
const perScheme = (schemes, fn) => Object.fromEntries(schemes.map((s) => [s.id, fn(s.id.toUpperCase())]));
const SIDE_CHG = {
  A: '<p>SIDE_A</p><p data-chg="add" data-note="A块一">一</p><p data-chg="mod" data-was="旧" data-note="A块二">二</p>',
  B: '<p>SIDE_B</p><p data-chg="add" data-note="B块一">一</p>',
};
const mkSide = (schemes, over) => Object.assign({
  title: '并排', version: 1,
  schemes: schemes.map((s) => ({ ...s })),
  themes: [{ id: 'dark', label: '暗' }, { id: 'light', label: '亮' }],
  pages: [
    { id: 'p1', name: '页一', states: [
      { id: 'diff', name: '差异', html: perScheme(schemes, (k) => `<p>SIDE_${k}</p>`) },
      { id: 'same', name: '相同', html: '<p>SAME_ONE</p>' },
      { id: 'chg', name: '改动', html: perScheme(schemes, (k) => SIDE_CHG[k] || `<p>SIDE_${k}</p>`) },
    ] },
    { id: 'p2', name: '页二', states: [{ id: 'x1', name: '甲', html: perScheme(schemes, (k) => `<p>SIDE_${k}</p><p>P2</p>`) }] },
  ],
}, over || {});
const SIDE3 = SCH;
const visibleFrames = (a) => a.frames();
const subtree = (root) => { const out = new Set(); const rec = (e) => { out.add(e); e.children.forEach(rec); }; rec(root); return out; };
const sideToggleEl = (a) => walkAll(a).find((e) => (e.listeners.click || []).length && /并排：/.test(norm(e)));
const zoomButtons = (a) => walkAll(a).filter((e) => (e.listeners.click || []).length && norm(e) === '放大');
const startCell = (f, opts = {}) => {
  const win = f.contentWindow;
  const mark = win.sent.length;
  const letter = (/(?:SIDE|P2)_([A-D])/.exec(f.srcdoc) || [])[1];
  const fr = richFrame(f.srcdoc, { height: (opts.heights || SIDE_H)[letter] || 3000, innerHeight: opts.innerHeight ?? 0 });
  (f.listeners.load || []).forEach((fn) => fn({ type: 'load', target: f }));
  return { f, win, fr, seen: mark, posted: 0, letter };
};
const pump = (a, cells) => {
  for (let round = 0; round < 6; round++) {
    let moved = false;
    cells.forEach((c) => {
      while (c.seen < c.win.sent.length) { c.fr.receive(c.win.sent[c.seen++]); moved = true; }
      while (c.posted < c.fr.posts.length) { a.sendFrom(c.win, c.fr.posts[c.posted++]); moved = true; }
    });
    if (!moved) break;
  }
  return cells;
};
const cellsOf = (a, opts) => pump(a, visibleFrames(a).map((f) => startCell(f, opts)));
const near = (got, want) => Math.abs(got - want) <= 2;

group('并排：打开时的画面', () => {
  const a = loadRaw(mkSide(SIDE3));
  const cells = cellsOf(a);
  eq(cells.length, 3, '3 个方案打开时有 3 格');
  eq(cells.map((c) => (/SIDE_([A-C])/.exec(c.f.srcdoc) || [])[1]), ['A', 'B', 'C'], '每格是对应方案的内容，顺序 A B C');
  eq(sideToggleEl(a) && norm(sideToggleEl(a)), '■ 并排：开', '「并排」开关显示「■ 并排：开」');
  ok(toggleEl(a), '「标出改动」开关仍在');
  eq(a.buttons('schemePick').map((b) => b.getAttribute('aria-pressed')).includes('true'), false, '方案按钮都不是选中样式');
  eq(a.txt('schemeCurrent'), '当前：3 个方案并排', '左栏顶部');
  eq(a.txt('frameTitle'), '页一 · 差异', '各方案内容不同时标题不加后缀');
  const schemeBox = subtree(a.$('schemePick'));
  ['方案 A：表格', '方案 B：卡片', '方案 C：列表'].forEach((t) => {
    ok(walkAll(a).some((e) => !schemeBox.has(e) && norm(e) === t), `格子上方有标题「${t}」`);
  });
  eq(walkAll(a).filter((e) => /^缩到 \d+%$/.test(norm(e))).length, 3, '每格有「缩到 N%」');
  eq(zoomButtons(a).length, 3, '每格有「放大」按钮');
  const t = sideToggleEl(a);
  if (t && t.id && a.$('markToggle')) {
    const at = (id) => HTML.indexOf('id="' + id + '"');
    ok(at('markToggle') < at(t.id) && at(t.id) < at('schemeBar'), '框上方顺序：标出改动、并排、方案组');
  }
  eq(cells.every((c) => c.fr.errors.length === 0), true, '各格框脚本不报错');
});

group('并排：各方案相同只显示一份', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('statePick', 1);
  eq(visibleFrames(a).length, 1, '状态 html 是字符串时只有一个框');
  eq(a.txt('frameTitle'), '页一 · 相同 · 各方案相同，只显示一份', '标题后加说明');
  ok(visibleFrames(a)[0] && visibleFrames(a)[0].srcdoc.includes('SAME_ONE'), '框里是这份内容');
  a.pick('statePick', 0);
  eq(visibleFrames(a).length, 3, '切回各方案不同的状态又是 3 格');
  eq(a.txt('frameTitle'), '页一 · 差异', '说明去掉');
});

group('并排：4 个方案的下拉菜单与 1 个方案', () => {
  const a = loadRaw(mkSide(SCH4));
  const menu = selectOf(a, 'schemePick');
  ok(!!menu, '4 个方案是下拉菜单');
  ok(menu && menu.options[menu.selectedIndex] && menu.options[menu.selectedIndex].textContent === '全部并排', '并排时收起显示「全部并排」');
  eq(optTexts(a, 'schemePick'), SCH4.map((s) => `${s.label}：${s.desc}`), '菜单里仍列出 4 个方案');
  eq(a.txt('schemeCurrent'), '当前：4 个方案并排', '左栏顶部 4 个方案并排');
  choose(a, 'schemePick', 2);
  eq(a.txt('schemeCurrent'), '当前：方案 C：紧凑列表', '选方案 C 后进入单个视图');
  eq(chosen(a, 'schemePick'), 2, '收起显示方案 C');

  const one = loadRaw(mkSide(SIDE3.slice(0, 1)));
  ok(!sideToggleEl(one), '1 个方案没有「并排」开关');
  eq(one.$('schemeBar').hidden, true, '1 个方案没有方案切换');
  ok(toggleEl(one), '1 个方案只有「标出改动」开关');
  eq(visibleFrames(one).length, 1, '1 个方案只有一个框');
});

group('并排：滚动按百分比同步', () => {
  const a = loadRaw(mkSide(SIDE3));
  const cells = cellsOf(a);
  const before = cells.map((c) => c.win.sent.length);
  C(cells, 0).fr.scrollAt(1500);
  pump(a, cells);
  eq(C(cells, 0).win.sent.length, before[0], '上报的那一格没有收到消息');
  ok(near(C(cells, 1).fr.lastScroll(), 1000), `B 格滚到自己页面的一半，实际 ${C(cells, 1).fr.lastScroll()}`);
  ok(near(C(cells, 2).fr.lastScroll(), 2000), `C 格滚到自己页面的一半，实际 ${C(cells, 2).fr.lastScroll()}`);
  eq(cells.every((c) => c.fr.errors.length === 0), true, '同步不报错');
});

group('并排：放大进单个视图，再回并排', () => {
  const a = loadRaw(mkSide(SIDE3));
  const cells = cellsOf(a);
  C(cells, 1).fr.scrollAt(1000);
  pump(a, cells);
  zoomButtons(a)[1]?.click();
  const single = cellsOf(a);
  eq(single.length, 1, '点放大后只有一个框');
  eq(sideToggleEl(a) && norm(sideToggleEl(a)), '□ 并排：关', '开关变成「□ 并排：关」');
  eq(a.pressed('schemePick'), [false, true, false], '该方案选中');
  eq(a.txt('schemeCurrent'), '当前：方案 B：卡片', '左栏顶部');
  ok(C(single, 0) && C(single, 0).f.srcdoc.includes('SIDE_B'), '框里是方案 B');
  ok(C(single, 0) && near(C(single, 0).fr.lastScroll(), 1000), `滚到切换前同样的百分比，实际 ${C(single, 0) && C(single, 0).fr.lastScroll()}`);

  sideToggleEl(a)?.click();
  const back = cellsOf(a);
  eq(back.length, 3, '点「□ 并排：关」回到 3 格');
  eq(sideToggleEl(a) && norm(sideToggleEl(a)), '■ 并排：开', '开关变回「■ 并排：开」');
  eq(a.txt('schemeCurrent'), '当前：3 个方案并排', '左栏顶部回到并排');
  eq(back.map((c) => c.fr.lastScroll()).map((y, i) => near(y, [1500, 1000, 2000][i])), [true, true, true], '每格滚到同样的百分比');
});

group('并排：并排时选右上角方案', () => {
  const a = loadRaw(mkSide(SIDE3));
  const cells = cellsOf(a);
  C(cells, 0).fr.scrollAt(1200);
  pump(a, cells);
  a.pick('schemePick', 2);
  const single = cellsOf(a);
  eq(single.length, 1, '只有一个框');
  eq(a.pressed('schemePick'), [false, false, true], '方案 C 选中');
  eq(sideToggleEl(a) && norm(sideToggleEl(a)), '□ 并排：关', '开关「□ 并排：关」');
  ok(C(single, 0) && near(C(single, 0).fr.lastScroll(), 0.4 * 4000), `按百分比 0.4 滚到 C 的 1600，实际 ${C(single, 0) && C(single, 0).fr.lastScroll()}`);
});

group('并排：单个视图切方案保持像素位置', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('schemePick', 0);
  const one = cellsOf(a);
  C(one, 0).fr.scrollAt(800);
  pump(a, one);
  a.pick('schemePick', 1);
  const next = cellsOf(a);
  ok(C(next, 0) && C(next, 0).f.srcdoc.includes('SIDE_B'), '换成方案 B');
  eq(C(next, 0) && C(next, 0).fr.lastScroll(), 800, '新框停在 800 像素');
  C(next, 0).fr.scrollAt(2500);
  pump(a, next);
  a.pick('schemePick', 0);
  const longer = cellsOf(a);
  eq(C(longer, 0) && C(longer, 0).fr.lastScroll(), 2500, '换到更长的方案时位置不变');
  a.pick('schemePick', 1);
  const shorter = cellsOf(a);
  eq(C(shorter, 0) && C(shorter, 0).fr.lastScroll(), 2000, '新方案更短时停在底部');
  a.pick('statePick', 2);
  const fresh = cellsOf(a);
  eq(C(fresh, 0) && C(fresh, 0).fr.lastScroll(), 0, '切状态后从顶部开始');
});

group('并排：切页面、状态保持视图，从顶部显示', () => {
  const a = loadRaw(mkSide(SIDE3));
  let cells = cellsOf(a);
  C(cells, 0).fr.scrollAt(900);
  pump(a, cells);
  a.pick('pagePick', 1);
  cells = cellsOf(a);
  eq(cells.length, 3, '切页面后仍是并排');
  eq(sideToggleEl(a) && norm(sideToggleEl(a)), '■ 并排：开', '开关仍是开');
  eq(cells.map((c) => c.fr.lastScroll()), [0, 0, 0], '切页面后各格从顶部显示');
  a.pick('schemePick', 1);
  a.pick('pagePick', 0);
  const one = cellsOf(a);
  eq(one.length, 1, '单个视图切页面后仍是单个视图');
  eq(a.pressed('schemePick'), [false, true, false], '方案选中不变');
  eq(C(one, 0).fr.lastScroll(), 0, '单个视图切页面后从顶部显示');
});

group('并排：切主题保持视图和滚动位置', () => {
  const a = loadRaw(mkSide(SIDE3));
  let cells = cellsOf(a);
  C(cells, 0).fr.scrollAt(1500);
  pump(a, cells);
  a.pick('themePick', 1);
  cells = cellsOf(a);
  eq(cells.map((c) => themeOf(c.f.srcdoc)), ['light', 'light', 'light'], '所有格换成新主题');
  eq(cells.map((c) => c.fr.lastScroll()).map((y, i) => near(y, [1500, 1000, 2000][i])), [true, true, true], '各格滚动位置不变');
  eq(sideToggleEl(a) && norm(sideToggleEl(a)), '■ 并排：开', '视图模式不变');
  a.pick('schemePick', 0);
  const one = cellsOf(a);
  C(one, 0).fr.scrollAt(800);
  pump(a, one);
  a.pick('themePick', 0);
  const again = cellsOf(a);
  eq(again.length === 1 && themeOf(C(again, 0).f.srcdoc), 'dark', '单个视图换主题');
  eq(C(again, 0) && C(again, 0).fr.lastScroll(), 800, '单个视图换主题后位置不变');
});

group('并排：改动标记与改动列表', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('statePick', 2);
  const cells = cellsOf(a);
  eq(cells.length, 3, '有改动的状态也是 3 格');
  ok(C(cells, 0).f.srcdoc.includes('#6366F1') && C(cells, 1).f.srcdoc.includes('#6366F1'), '有改动的格带标记样式');
  ok(walkAll(a).some((e) => norm(e) === '本次改动 2 处') && walkAll(a).some((e) => norm(e) === '本次改动 1 处'), '并排时每格列表各写自己的标题「本次改动 2 处」「本次改动 1 处」');
  ok(!/·\s*\d+\s*处/.test(listText(a)), '不按方案分段：没有「<短名> · N 处」');
  ok(entryEl(a, 'A块二') && norm(entryEl(a, 'A块二')).includes('修改'), '每格列明细');
  const before = cells.map((c) => c.win.sent.length);
  if (entryEl(a, 'A块二')) entryEl(a, 'A块二').click();
  ok(C(cells, 0).win.sent.length > before[0], '点 A 段的条目：A 格收到定位消息');
  eq([C(cells, 1).win.sent.length, C(cells, 2).win.sent.length], [before[1], before[2]], '其他格不直接收到定位消息');
  pump(a, cells);
  eq(cells.every((c) => c.fr.errors.length === 0), true, '各格处理消息不报错');

  zoomButtons(a)[1]?.click();
  cellsOf(a);
  ok(has(a, '本次改动 1 处'), '单个视图：标题是本方案的改动数');
  ok(!!entryEl(a, 'B块一') && !has(a, 'A块一'), '单个视图只列这个方案的条目');
});

group('并排：填写有误', () => {
  const bad = mkSide(SIDE3);
  bad.pages[0].states[0].html.b = '<p data-chg="foo" data-note="n">x</p>';
  const a = loadRaw(bad);
  cellsOf(a);
  eq(a.txt('frameTitle'), '原型填写有误', '某一格声明写错：框标题');
  ok(a.broken(), '走统一的出错画面');
  const shown = visibleFrames(a);
  ok(shown.length === 1 && shown[0].srcdoc.includes('原型填写有误'), '只显示出错画面，不显示并排格子');

  const missing = mkSide(SIDE3);
  delete missing.pages[0].states[0].html.c;
  const b = loadRaw(missing);
  eq(b.txt('frameTitle'), '原型填写有误', '缺某个方案的内容：框标题');
  ok(visibleFrames(b).length === 1 && visibleFrames(b)[0].srcdoc.includes('原型填写有误'), '缺内容：只显示出错画面');
});
const orderKey = (e) => {
  const path = [];
  let n = e;
  while (n && !n.id) {
    if (!n.parent) return [Infinity];
    path.unshift(n.parent.children.indexOf(n));
    n = n.parent;
  }
  return n ? [HTML.indexOf('id="' + n.id + '"'), ...path] : [Infinity];
};
const before = (x, y) => {
  const [p, q] = [orderKey(x), orderKey(y)];
  for (let i = 0; i < Math.max(p.length, q.length); i++) {
    if ((p[i] ?? -1) !== (q[i] ?? -1)) return (p[i] ?? -1) < (q[i] ?? -1);
  }
  return false;
};
const emptySpans = (a) => walkAll(a).filter((e) => e.tagName === 'SPAN' && !e.id && norm(e) === '' && !e.children.length && !hiddenUpEl(e));

group('并排：框上方开关顺序和竖线', () => {
  const a = loadRaw(mkSide(SIDE3));
  const mark = toggleEl(a);
  const side = sideToggleEl(a);
  ok(mark && side && before(mark, side), '「标出改动」在「并排」前面');
  const sibs = side && side.parent ? side.parent.children : [];
  const sep = sibs[sibs.indexOf(side) + 1];
  ok(sep && norm(sep) === '' && !(sep.listeners.click || []).length && sep.tagName !== 'BUTTON', '「并排」开关后面紧接的是分隔元素，不是方案按钮');
  ok(sep && before(side, a.$('schemeBar')) && before(sep, a.$('schemeBar')), '分隔元素在方案组前面');
  ok(emptySpans(a).length >= 1, '有一条竖线');
  const one = loadRaw(mkSide(SIDE3.slice(0, 1)));
  eq(emptySpans(one).map((e) => e.id || e.tagName), [], '1 个方案没有竖线');
});

group('并排：点「标出改动」每一格都收到', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('statePick', 2);
  const cells = cellsOf(a);
  const sent = cells.map((c) => c.win.sent.length);
  flip(a);
  eq(cells.map((c, i) => c.win.sent.length > sent[i]), [true, true, true], '三格的框都收到开关消息');
  pump(a, cells);
  ok(rootOff(C(cells, 0).fr) && rootOff(C(cells, 1).fr), '有改动的格关标记后根元素带 marks-off');
  eq(toggleText(a), '□ 标出改动：关', '开关文字变关');
  flip(a);
  pump(a, cells);
  ok(!rootOff(C(cells, 0).fr) && !rootOff(C(cells, 1).fr), '再开后 marks-off 去掉');
});

group('并排：隐藏的 #stage 不加载内容', () => {
  const a = loadRaw(mkSide(SIDE3));
  eq(a.$('stage').hidden, true, '并排时 #stage 隐藏');
  ok(a.$('stage').srcdoc === '', '并排时 #stage 没有 srcdoc');
  a.pick('statePick', 1);
  eq(a.$('stage').hidden, false, '各方案相同时只显示一份，用 #stage');
  ok(a.$('stage').srcdoc.includes('SAME_ONE'), '#stage 里是这份内容');
  a.pick('statePick', 0);
  ok(a.$('stage').srcdoc === '', '回到并排后 #stage 的 srcdoc 清空');
});

const traceStageChain = (a) => {
  const stage = a.$('stage');
  const box = a.$('stageBox');
  const single = a.$('single');
  box.parent = single;
  stage.parent = box;
  const chain = [stage, box, single];
  const log = [];
  chain.forEach((e) => {
    let hid = e.hidden;
    Object.defineProperty(e, 'hidden', { get: () => hid, set: (v) => {
      if (hid && !v) log.push({ kind: 'show' });
      hid = v;
    } });
    ['offsetWidth', 'offsetHeight', 'clientWidth', 'clientHeight'].forEach((k) => {
      Object.defineProperty(e, k, { get: () => { log.push({ kind: 'read' }); return 800; } });
    });
    e.getBoundingClientRect = () => { log.push({ kind: 'read' }); return { top: 0, left: 0, right: 800, bottom: 800, width: 800, height: 800, x: 0, y: 0 }; };
  });
  let held = stage.srcdoc;
  Object.defineProperty(stage, 'srcdoc', { get: () => held, set: (v) => {
    log.push({ kind: 'srcdoc', visible: !hiddenUpEl(stage) });
    held = v;
  } });
  return log;
};
const judgeStageWrite = (log, label) => {
  const writeAt = log.map((x) => x.kind).lastIndexOf('srcdoc');
  ok(writeAt >= 0, `${label}：给 #stage 设置了 srcdoc`);
  if (writeAt < 0) return;
  ok(log[writeAt].visible, `${label}：设置 srcdoc 时 #stage 及其祖先都已显示`);
  const showAt = log.slice(0, writeAt).map((x) => x.kind).lastIndexOf('show');
  ok(showAt >= 0, `${label}：设置 srcdoc 之前 #stage 或其祖先从隐藏改成了显示`);
  ok(log.slice(showAt + 1, writeAt).some((x) => x.kind === 'read'),
    `${label}：最后一次取消隐藏之后、设置 srcdoc 之前读过一次框或其祖先的布局尺寸`);
};

group('并排切回单个视图：设置 srcdoc 前先读一次布局', () => {
  const viaZoom = loadRaw(mkSide(SIDE3));
  cellsOf(viaZoom);
  const zoomLog = traceStageChain(viaZoom);
  zoomButtons(viaZoom)[1].click();
  judgeStageWrite(zoomLog, '点放大');

  const viaPick = loadRaw(mkSide(SIDE3));
  cellsOf(viaPick);
  const pickLog = traceStageChain(viaPick);
  viaPick.pick('schemePick', 2);
  judgeStageWrite(pickLog, '并排时点右上角方案');

  const viaToggle = loadRaw(mkSide(SIDE3));
  cellsOf(viaToggle);
  const toggleLog = traceStageChain(viaToggle);
  sideToggleEl(viaToggle).click();
  judgeStageWrite(toggleLog, '点「并排：开」');

  const broken = mkSide(SIDE3);
  broken.pages[0].states.push({ id: 'miss', name: '缺内容', html: { a: '<p>SIDE_A</p>', b: '<p>SIDE_B</p>' } });
  const viaError = loadRaw(broken);
  cellsOf(viaError);
  const errorLog = traceStageChain(viaError);
  viaError.pick('statePick', 3);
  ok(viaError.broken(), '并排时切到缺某个方案内容的状态，进入报错页');
  judgeStageWrite(errorLog, '并排时出现填写错误');
});

group('并排：位置不被短页面清零', () => {
  const o = { innerHeight: 600, heights: { A: 3000, B: 2000, C: 400 } };
  const want = [1200, 700, 0];
  const a = loadRaw(mkSide(SIDE3));
  let cells = cellsOf(a, o);
  C(cells, 0).fr.scrollAt(1200);
  pump(a, cells);
  eq(cells.map((c) => c.fr.lastScroll()).slice(1).map((y, i) => near(y, want[i + 1])), [true, true], 'B、C 格跟着滚（C 页面比可视高度短，停在 0）');
  a.pick('themePick', 1);
  cells = cellsOf(a, o);
  eq(cells.map((c) => c.fr.lastScroll()).map((y, i) => near(y, want[i])), [true, true, true], '切主题后各格回到一半的位置');
  zoomButtons(a)[1]?.click();
  const one = cellsOf(a, o);
  ok(near(C(one, 0).fr.lastScroll(), 700), `切主题后点放大，B 仍在一半，实际 ${C(one, 0).fr.lastScroll()}`);
  sideToggleEl(a)?.click();
  const back = cellsOf(a, o);
  eq(back.map((c) => c.fr.lastScroll()).map((y, i) => near(y, want[i])), [true, true, true], '回到并排各格仍是一半');

  const b = loadRaw(mkSide(SIDE3));
  let cb = cellsOf(b, o);
  C(cb, 0).fr.scrollAt(1200);
  pump(b, cb);
  b.pick('themePick', 1);
  cellsOf(b, o);
  b.pick('themePick', 0);
  cb = cellsOf(b, o);
  eq(cb.map((c) => c.fr.lastScroll()).map((y, i) => near(y, want[i])), [true, true, true], '连换两次主题位置仍不变');
});

group('单个视图：旧框迟到的滚动上报不改新框位置', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('schemePick', 0);
  const one = cellsOf(a);
  C(one, 0).fr.scrollAt(800);
  const late = C(one, 0).fr.posts[C(one, 0).fr.posts.length - 1];
  pump(a, one);
  a.pick('statePick', 2);
  a.sendFrom(C(one, 0).win, late);
  a.pick('schemePick', 1);
  const next = cellsOf(a);
  eq(C(next, 0).fr.lastScroll(), 0, '切状态后旧上报迟到，新框初始位置仍是 0');
});
const styleOf = (srcdoc) => [...srcdoc.matchAll(/<style>([\s\S]*?)<\/style>/g)].map((m) => m[1]).join('\n');
const rulesOf = (css) => [...css.matchAll(/([^{}]+)\{([^{}]*)\}/g)].map((m) => ({ parts: m[1].split(',').map((x) => x.trim()), body: m[2] }));
const declOf = (body, prop) => {
  const all = [...body.matchAll(new RegExp('(?:^|[;\\s])' + prop + ':\\s*([^;]+)', 'g'))];
  return all.length ? all[all.length - 1][1].trim() : null;
};
const displayOf = (css, selector) => {
  const hits = rulesOf(css).filter((r) => r.parts.includes(selector)).map((r) => declOf(r.body, 'display')).filter(Boolean);
  return hits.length ? hits[hits.length - 1] : null;
};

group('改动标记：删除占位条是行内小条', () => {
  const a = load(chgData());
  const css = styleOf(a.srcdoc());
  eq(displayOf(css, '[data-chg="del"]'), 'inline-block', '本次删除占位条 display');
  const t = load(chgData());
  t.pick('pagePick', 2);
  eq(displayOf(styleOf(t.srcdoc()), '[data-chg="del"]'), 'inline-block', '终端页占位条也只和文字一样宽');
});

group('改动标记：悬停或聚焦的角标提到最上层', () => {
  const a = load(chgData());
  const css = styleOf(a.srcdoc());
  const raised = rulesOf(css).some((r) => r.parts.some((x) => /:(hover|focus|focus-within)/.test(x) && /mk-|badge/.test(x)) && Number(declOf(r.body, 'z-index')) > 0);
  const fr = richFrame(a.srcdoc());
  const badges = fr.created.filter((e) => ['新增', '修改'].includes(String(e.textContent)));
  const [first, second] = badges;
  if (second) (second.listeners.focus || []).forEach((f) => f({ type: 'focus', target: second }));
  const byScript = !!second && Number(second.style.zIndex) > Number(first.style.zIndex || 0);
  ok(raised || byScript, '悬停或聚焦的角标有提层规则（样式里 z-index 或聚焦后 style.zIndex 高于其他角标）');
});

group('改动标记：提示折到角标下面时宽度按剩余空间收窄', () => {
  const a = load(chgData());
  const below = rulesOf(styleOf(a.srcdoc())).filter((r) => r.parts.some((x) => x.includes('mk-below')));
  ok(below.length > 0 && below.every((r) => !/^\d+px$/.test(declOf(r.body, 'width') || '')), '折到下面的提示样式里没有写死的 px 宽度');
  const rectOf = (e) => {
    const text = String(e.textContent);
    if (/^原来：/.test(text)) return { top: 0, left: 0, right: 220, bottom: 18, width: 220, height: 18 };
    if (text === '修改') return { top: 100, left: 150, right: 250, bottom: 118, width: 100, height: 18 };
    return null;
  };
  const fr = richFrame(a.srcdoc(), { innerWidth: 300, rectOf });
  const badge = fr.created.find((e) => String(e.textContent) === '修改');
  const tip = fr.created.find((e) => /^原来：/.test(String(e.textContent)));
  ok(!!badge && !!tip, '框里有「修改」角标和提示');
  if (badge) (badge.listeners.focus || []).forEach((f) => f({ type: 'focus', target: badge }));
  const limit = tip ? parseFloat(tip.style.width || tip.style.maxWidth) : NaN;
  ok(limit > 0 && limit <= 300 - 150, `提示宽度不超过页面宽度减角标左边（150），实际 ${tip && (tip.style.width || tip.style.maxWidth)}`);
});

group('并排：每一格外面有 1px 虚线框', () => {
  const a = loadRaw(mkSide(SIDE3));
  const rules = rulesOf((/<style>([\s\S]*?)<\/style>/.exec(HTML) || ['', ''])[1]);
  const framed = (e) => {
    const own = ['border', 'outline'].some((k) => /1px\s+dashed/.test(String(e.style[k] || '')));
    const tokens = String(e.className || '').split(/\s+/).filter(Boolean).map((t) => '.' + t);
    const byCss = rules.some((r) => r.parts.some((x) => tokens.includes(x) || (e.id && x === '#' + e.id))
      && ['border', 'outline'].some((k) => /1px\s+dashed/.test(declOf(r.body, k) || '')));
    return own || byCss;
  };
  const cells = a.frames();
  eq(cells.length, 3, '3 格');
  cells.forEach((f, i) => {
    const chain = [];
    for (let n = f.parent; n; n = n.parent) chain.push(n);
    ok(chain.some(framed), `第 ${i + 1} 格有不被缩小的外层容器带 1px 虚线框`);
  });
});
group('改动标记：提示盒子含内边距、占位条与原型一致', () => {
  const css = styleOf(load(chgData()).srcdoc());
  const tipRules = rulesOf(css).filter((r) => r.parts.includes('.mk-tip'));
  ok(tipRules.some((r) => declOf(r.body, 'box-sizing') === 'border-box'), '.mk-tip 自带 box-sizing: border-box');
  ['[data-chg="del"]'].forEach((sel) => {
    const rs = rulesOf(css).filter((r) => r.parts.includes(sel));
    const last = (prop) => { const v = rs.map((r) => declOf(r.body, prop)).filter(Boolean); return v.length ? v[v.length - 1] : null; };
    eq(last('vertical-align'), 'middle', `${sel} 的 vertical-align`);
    eq(last('white-space'), 'nowrap', `${sel} 的 white-space`);
    const zero = (v) => v === undefined || /^0(px)?$/.test(v);
    const margin = (last('margin') || '0').split(/\s+/);
    ok(zero(margin[0]) && zero(margin[2] ?? margin[0]) && zero(last('margin-top') || '0') && zero(last('margin-bottom') || '0'), `${sel} 没有上下外边距`);
  });
});

group('并排：缩放比例不为 1 时提示折到下面的宽度', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('statePick', 2);
  const srcdoc = a.frames()[0].srcdoc;
  const k = 1 / Number((/"scale":([\d.]+)/.exec(srcdoc) || [])[1]);
  ok(k > 1.5, `并排的格子里角标按放大倍数反向放大，k=${k}`);
  const rectOf = (e) => {
    const text = String(e.textContent);
    if (/^原来：/.test(text)) return { top: 0, left: 0, right: 220, bottom: 18, width: 220, height: 18 };
    if (text === '修改') return { top: 100, left: 150, right: 250, bottom: 118, width: 100, height: 18 };
    return null;
  };
  const fr = richFrame(srcdoc, { innerWidth: 300, rectOf });
  const badge = fr.created.find((e) => String(e.textContent) === '修改');
  const tip = fr.created.find((e) => /^原来：/.test(String(e.textContent)));
  if (badge) (badge.listeners.focus || []).forEach((f) => f({ type: 'focus', target: badge }));
  const width = tip ? parseFloat(tip.style.width || tip.style.maxWidth) : NaN;
  ok(width > 0 && width * k <= 300 - 150 + 0.5, `提示宽度 × k 不超过页面宽度减角标左边，实际 ${width} × ${k}`);
});

group('并排：缩小后的页面不被格子边框裁掉', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.frames().forEach((f, i) => {
    const iw = parseFloat(f.style.width);
    const scale = Number((/scale\(([\d.]+)\)/.exec(String(f.style.transform)) || [])[1]);
    let cell = f.parent;
    while (cell && !cell.style.width) cell = cell.parent;
    const cw = cell ? parseFloat(cell.style.width) : NaN;
    ok(iw * scale <= cw - 2 + 0.01, `第 ${i + 1} 格：缩小后宽度 ${iw * scale} 不超过格子内容宽度 ${cw - 2}`);
  });
});
group('并排：各方案相同的状态下窗口变宽不重载框', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('statePick', 1);
  const stage = a.$('stage');
  let writes = 0;
  let held = stage.srcdoc;
  Object.defineProperty(stage, 'srcdoc', { get: () => held, set: (v) => { writes++; held = v; } });
  a.resize(1500);
  eq(writes, 0, '只显示一份时窗口宽度变化，#stage 的 srcdoc 不被重新赋值');
});

group('改动标记：框根元素原有的 class 保留', () => {
  const a = load(chgData());
  const fr = richFrame(a.srcdoc(), { rootClass: 'page-own' });
  const has = (c) => String(fr.root.className).split(/\s+/).includes(c);
  ok(has('page-own'), '页面打开后原有 class 还在');
  fr.receive({ marks: false });
  ok(has('page-own') && has('marks-off'), '关标记后原有 class 保留，并带 marks-off');
  fr.receive({ marks: true });
  ok(has('page-own') && !has('marks-off'), '再开标记后原有 class 保留，marks-off 去掉');
});

group('改动标记：标记关着时保留页面自己的描边', () => {
  const a = load(chgData());
  const rules = rulesOf(styleOf(a.srcdoc()));
  const markedOutline = rules.filter((r) => r.parts.some((x) => /\[data-chg/.test(x)));
  ok(!markedOutline.some((r) => declOf(r.body, 'outline') === 'none'), '没有对 [data-chg] 设 outline: none 的规则');
  const colored = rules.filter((r) => /#6366F1/i.test(declOf(r.body, 'outline') || ''));
  ok(colored.length >= 1 && colored.every((r) => r.parts.every((x) => x.includes(':not(.marks-off)'))), '标记描边规则只在标记开着时生效');
  const side = loadRaw(mkSide(SIDE3));
  side.pick('statePick', 2);
  const zoom = rulesOf(styleOf(side.frames()[0].srcdoc)).filter((r) => declOf(r.body, 'outline-width'));
  ok(zoom.length >= 1 && zoom.every((r) => r.parts.every((x) => x.includes(':not(.marks-off)'))), '并排缩放时的描边粗细覆盖同样只在标记开着时生效');
});

group('键盘焦点：重画后留在对应的按钮上', () => {
  const a = loadRaw(mkSide(SIDE3));
  const t = sideToggleEl(a);
  t.focus();
  t.click();
  ok(sideToggleEl(a) && a.activeElement() === sideToggleEl(a), '按「并排」开关后焦点在新的开关按钮上');
  sideToggleEl(a).focus();
  sideToggleEl(a).click();
  ok(a.activeElement() === sideToggleEl(a), '再按一次回到并排，焦点仍在开关上');
  [['schemePick', 1], ['pagePick', 1], ['statePick', 1], ['schemePick', 2]].forEach(([g, i]) => {
    const b = loadRaw(mkSide(SIDE3));
    b.buttons(g)[i].focus();
    b.pick(g, i);
    ok(b.activeElement() === b.buttons(g)[i], `${g}：按下第 ${i + 1} 个按钮后焦点在重画后对应的同一位置按钮上`);
  });
});

group('并排：各方案内容逐字相同按「各方案相同」处理', () => {
  const d = mkSide(SIDE3);
  d.pages[0].states.push(
    { id: 'dupe', name: '相同内容', html: { a: '<p>DUP</p>', b: '<p>DUP</p>', c: '<p>DUP</p>' } },
    { id: 'near', name: '差一字', html: { a: '<p>DUP</p>', b: '<p>DUP</p>', c: '<p>DUQ</p>' } },
  );
  const a = loadRaw(d);
  a.pick('statePick', 3);
  eq(a.frames().length, 1, '内容相同时并排开着也只有一份');
  eq(a.txt('frameTitle'), '页一 · 相同内容 · 各方案相同，只显示一份', '标题后加说明');
  eq(sideToggleEl(a) && norm(sideToggleEl(a)), '■ 并排：开', '并排开关仍是开');
  a.pick('statePick', 4);
  eq(a.frames().length, 3, '内容有一处不同时照常并排');
  eq(a.txt('frameTitle'), '页一 · 差一字', '没有相同说明');
});
group('并排：html 对象缺某个方案时不当成各方案相同', () => {
  const d = mkSide(SIDE3);
  d.pages[0].states.push({ id: 'gap', name: '缺一个', html: { a: '<p>DUP</p>', b: '<p>DUP</p>' } });
  const a = loadRaw(d);
  a.pick('statePick', 3);
  eq(a.txt('frameTitle'), '原型填写有误', '框标题是「原型填写有误」');
  ok(a.broken(), '走统一的出错画面');
  const shown = a.frames();
  ok(shown.length === 1 && shown[0].srcdoc.includes('原型填写有误'), '只显示出错画面，不是只显示一份页面');
  ok(shown.length === 1 && shown[0].srcdoc.includes('缺少方案 C 的内容'), '提示里点名缺的方案 C');
});
group('单个视图：放大后不滚直接切方案，新方案停在放大后的实际位置', () => {
  const a = loadRaw(mkSide(SIDE3));
  const cells = cellsOf(a);
  C(cells, 0).fr.scrollAt(1500);
  pump(a, cells);
  zoomButtons(a)[1]?.click();
  const zoomed = cellsOf(a);
  ok(near(C(zoomed, 0).fr.lastScroll(), 1000), `放大 B 后按比例停在 1000，实际 ${C(zoomed, 0).fr.lastScroll()}`);
  a.pick('schemePick', 2);
  const next = cellsOf(a);
  ok(next.length === 1 && next[0].f.srcdoc.includes('SIDE_C'), '切到方案 C');
  ok(near(C(next, 0).fr.lastScroll(), 1000), `C 停在放大后实际的 1000 像素，不是并排时 A 格的 1500，实际 ${C(next, 0).fr.lastScroll()}`);
  sideToggleEl(a)?.click();
  const back = cellsOf(a);
  eq(back.map((c) => c.fr.lastScroll()).map((y, i) => near(y, [750, 500, 1000][i])), [true, true, true], '回到并排各格按同一百分比（C 的 1000/4000）');
  C(back, 0).fr.scrollAt(1200);
  pump(a, back);
  ok(near(C(back, 1).fr.lastScroll(), 800) && near(C(back, 2).fr.lastScroll(), 1600), '并排时滚任一格，其他格仍按百分比同步');
});

group('填写有误之后旧格子晚到的消息不被接受', () => {
  const snapshot = (a, cells) => ({ list: listText(a), title: a.txt('frameTitle'), sent: cells.map((c) => c.win.sent.length) });
  const bad = mkSide(SIDE3);
  bad.pages[0].states[2].html.b = '<p data-chg="foo" data-note="n">x</p>';
  const a = loadRaw(bad);
  a.pick('statePick', 2);
  const cells = a.frames().map((f) => startCell(f));
  const post = (c, i) => c.fr.posts[i];
  const changesOf = (c) => c.fr.posts.find((m) => Array.isArray(m.changes));
  a.sendFrom(C(cells, 0).win, changesOf(C(cells, 0)));
  const bErr = C(cells, 1).fr.posts.find((m) => typeof m.markError === 'string');
  a.sendFrom(C(cells, 1).win, bErr);
  ok(a.broken(), '某一格声明写错后显示出错画面');
  const snap = snapshot(a, cells);
  const aMark = C(cells, 0).fr.posts.length;
  C(cells, 0).fr.scrollAt(900);
  C(cells, 0).fr.posts.slice(aMark).forEach((m) => a.sendFrom(C(cells, 0).win, m));
  a.sendFrom(C(cells, 0).win, { ...changesOf(C(cells, 0)), changes: [] });
  const cMsgs = C(cells, 2).fr.posts.filter((m) => m !== undefined);
  cMsgs.forEach((m) => a.sendFrom(C(cells, 2).win, m));
  eq(snapshot(a, cells), snap, '晚到的改动回报、滚动回报都不改变左栏、不再给旧格子发消息');
  eq(a.txt('frameTitle'), '原型填写有误', '仍显示原型填写有误');

  const b = loadRaw(mkSide(SIDE3));
  b.pick('statePick', 2);
  const cb = cellsOf(b);
  ok(has(b, '本次改动 2 处'), '出错前有改动列表');
  b.fireError('boom');
  const snap2 = snapshot(b, cb);
  const mark = C(cb, 0).fr.posts.length;
  C(cb, 0).fr.scrollAt(900);
  C(cb, 0).fr.posts.slice(mark).forEach((m) => b.sendFrom(C(cb, 0).win, m));
  b.sendFrom(C(cb, 0).win, { ...changesOf(C(cb, 0)), changes: [] });
  eq(snapshot(b, cb), snap2, '出错后晚到的改动回报、滚动回报不改变左栏、不再给旧格子发消息');
  b.pick('statePick', 0);
  eq(b.frames().length, 3, '出错后点正常的状态，重新出现 3 格');
  eq(b.txt('frameTitle'), '页一 · 差异', '框标题不再是「原型填写有误」');
  b.pick('statePick', 2);
  const again = cellsOf(b);
  eq(again.length, 3, '再点有改动的状态，仍是 3 格');
  ok(has(b, '本次改动 2 处') && has(b, '本次改动 1 处'), '新格子的改动回报正常进列表');
});

group('改动标记：角标带无障碍标签', () => {
  const a = load(chgData());
  const fr = richFrame(a.srcdoc());
  const badge = (t) => fr.created.find((e) => String(e.textContent) === t);
  eq(badge('新增') && badge('新增').getAttribute('aria-label'), '新增：导出按钮', '新增角标的 aria-label');
  eq(badge('修改') && badge('修改').getAttribute('aria-label'), '修改：保存按钮改色', '修改角标的 aria-label');
});
const layerRect = (e) => (/^mk-(mask-)?layer$/.test(String(e.className)) ? { top: 0, left: 0, right: 0, bottom: 0, width: 0, height: 0 } : null);
const boxAt = (note, r) => (e) => (e.attributes && e.attributes['data-note'] === note
  ? { top: r.top, left: r.left, right: r.right, bottom: r.bottom, width: r.right - r.left, height: r.bottom - r.top } : null);
const placeBadge = (box, extra) => {
  const a = load(oneState('<p data-chg="add" data-note="NA">x</p>'));
  const rectOf = (e) => layerRect(e) || boxAt('NA', box)(e) || (String(e.textContent) === '新增' ? { top: 0, left: 0, right: 40, bottom: 18, width: 40, height: 18 } : null);
  const fr = richFrame(a.srcdoc(), Object.assign({ innerWidth: 1000, rectOf }, extra));
  const badge = fr.created.find((e) => String(e.textContent) === '新增');
  return { left: parseFloat(badge.style.left), top: parseFloat(badge.style.top), w: 40, h: 18 };
};

group('改动标记：角标位置', () => {
  const normal = placeBadge({ top: 200, left: 100, right: 300, bottom: 240 });
  ok(near(normal.left, 98), `默认和标记框左边对齐（含 2px 描边偏移），实际 ${normal.left}`);
  ok(normal.top + normal.h <= 200, `默认在标记框上方外面，实际底边 ${normal.top + normal.h}`);
  const nearTop = placeBadge({ top: 10, left: 100, right: 300, bottom: 50 });
  ok(nearTop.top >= 50, `元素顶离页面顶不足 24px 时放到左下角外面，实际顶边 ${nearTop.top}`);
  ok(near(nearTop.left, 98), '放在下方时左边仍对齐');
  const edge = placeBadge({ top: 200, left: 980, right: 1000, bottom: 240 });
  ok(near(edge.left + edge.w, 1002), `会伸出页面右边时角标右边和标记框右边对齐（含 2px），实际右边 ${edge.left + edge.w}`);
});

const near2 = (got, want, label) => Object.keys(want).forEach((k) => ok(Math.abs(got[k] - want[k]) <= 2, `${label}：${k} 预期约 ${want[k]}，实际 ${got[k]}`));

const scrollPage = (cfg) => {
  const S = Object.assign({ top: 60, right: 800, h: 600, scrollTop: 0, off: 300, nodeLeft: 300, nodeW: 200, nodeH: 40, shift: 0, sh: 2000, ov: 'auto', kind: 'add', tipW: 60, count: 1, measureCollapsed: false, marksOff: false, outer: false, oh: 300, outerScroll: 0 }, cfg);
  S.outerRight = S.outerRight ?? S.right;
  const badgeText = S.kind === 'mod' ? '修改' : '新增';
  const noteOf = (i) => (i ? 'NA' + i : 'NA');
  const html = Array.from({ length: S.count }, (_, i) => (S.kind === 'mod' ? `<p data-chg="mod" data-was="旧" data-note="${noteOf(i)}">x</p>` : `<p data-chg="add" data-note="${noteOf(i)}">x</p>`)).join('');
  const a = load(oneState(html));
  if (S.marksOff) { flip(a); a.pick('statePick', 0); }
  let scroller;
  let outer;
  let rootEl;
  const rectOf = (e) => {
    if (layerRect(e)) return layerRect(e);
    if (e.attributes && /^NA\d*$/.test(e.attributes['data-note'] || '')) {
      const idx = Number(e.attributes['data-note'].slice(2) || 0);
      const top = S.top + S.off + idx * 60 - S.scrollTop - S.outerScroll;
      const left = S.nodeLeft + S.shift;
      return { top, left, right: left + S.nodeW, bottom: top + S.nodeH, width: S.nodeW, height: S.nodeH, x: left, y: top };
    }
    if (/^原来：/.test(String(e.textContent))) return { top: 0, left: 0, right: S.tipW, bottom: 18, width: S.tipW, height: 18 };
    if (String(e.textContent) !== badgeText) return null;
    if (S.measureCollapsed && (() => {
      const off = rootEl && String(rootEl.className).split(/\s+/).includes('marks-off');
      for (let n = e; n; n = n.parent) {
        if (n.style.display === 'none' || n.hidden === true || n.getAttribute('hidden') !== null) return true;
        if (off && String(n.className).split(/\s+/).includes('mk-layer')) return true;
      }
      return false;
    })()) {
      return { top: 0, left: 0, right: 0, bottom: 0, width: 0, height: 0 };
    }
    const l = parseFloat(e.style.left) || 0;
    const t = parseFloat(e.style.top) || 0;
    return { top: t, left: l, right: l + 40, bottom: t + 18, width: 40, height: 18 };
  };
  const computedOf = (el) => (el === outer
    ? { overflow: 'auto', overflowX: 'auto', overflowY: 'auto', position: 'static', display: 'block' }
    : el === scroller
    ? { overflow: S.ox || S.oy ? `${S.ox || 'hidden'} ${S.oy || S.ov}` : S.ov, overflowX: S.ox || 'hidden', overflowY: S.oy || S.ov, position: 'static', display: 'block' }
    : { overflow: 'visible', overflowX: 'visible', overflowY: 'visible', position: 'static', display: 'block' });
  const setup = ({ doc, els, stubEl }) => {
    rootEl = doc.documentElement;
    scroller = stubEl('div');
    Object.assign(scroller, { scrollTop: S.scrollTop, scrollLeft: 0, scrollHeight: S.sh, clientHeight: S.h, scrollWidth: S.right - 200, clientWidth: S.right - 200, clientTop: 0, clientLeft: 0 });
    if (S.ox || S.oy) Object.assign(scroller.style, { overflowX: S.ox || 'hidden', overflowY: S.oy || S.ov });
    else Object.assign(scroller.style, { overflow: S.ov, overflowY: S.ov });
    scroller.getBoundingClientRect = () => {
      const top = S.top - S.outerScroll;
      return { top, left: 200, right: S.right, bottom: top + S.h, width: S.right - 200, height: S.h, x: 200, y: top };
    };
    let up = doc.body;
    if (S.outer) {
      outer = stubEl('div');
      Object.assign(outer, { scrollTop: S.outerScroll, scrollLeft: 0, scrollHeight: S.h + 400, clientHeight: S.oh, scrollWidth: S.outerRight - 200, clientWidth: S.outerRight - 200, clientTop: 0, clientLeft: 0 });
      Object.assign(outer.style, { overflow: 'auto', overflowY: 'auto' });
      outer.getBoundingClientRect = () => ({ top: S.top, left: 200, right: S.outerRight, bottom: S.top + S.oh, width: S.outerRight - 200, height: S.oh, x: 200, y: S.top });
      outer.parent = doc.body;
      outer.parentElement = doc.body;
      outer.parentNode = doc.body;
      outer.contains = (n) => { for (let x = n; x; x = x.parent) if (x === outer) return true; return false; };
      up = outer;
    }
    scroller.parent = up;
    scroller.parentElement = up;
    scroller.parentNode = up;
    scroller.contains = (n) => { for (let x = n; x; x = x.parent) if (x === scroller) return true; return false; };
    els.forEach((n) => { n.parent = scroller; n.parentElement = scroller; n.parentNode = scroller; });
    doc.body.parentElement = doc.documentElement;
  };
  const fr = richFrame(a.srcdoc(), { innerWidth: 1000, rectOf, computedOf, setup, raf: true, rootClass: S.marksOff ? 'marks-off' : '' });
  fr.flushFrames();
  const badge = fr.created.find((e) => String(e.textContent) === badgeText);
  const tip = fr.created.find((e) => /^原来：/.test(String(e.textContent)));
  const at = () => ({ left: parseFloat(badge.style.left), top: parseFloat(badge.style.top) });
  const scrollTo = (y) => { S.scrollTop = y; fr.scrollInside(scroller, y); fr.flushFrames(); };
  const outerScrollTo = (y) => { S.outerScroll = y; fr.scrollInside(outer, y); fr.flushFrames(); };
  const chain = () => { const out = []; for (let n = badge; n; n = n.parent) out.push(n); return out; };
  const shownNone = (n) => n.style.display === 'none' || n.hidden === true || n.getAttribute('hidden') !== null;
  const collapsed = () => chain().some(shownNone);
  const invisible = () => collapsed() || chain().some((n) => n.style.visibility === 'hidden' || n.style.opacity === '0' || n.style.opacity === 0);
  const clipsOverflow = () => chain().some((n) => n.style.clipPath || n.style.clip || n.style.overflow === 'hidden' || n.style.overflow === 'clip');
  return { S, fr, badge, tip, scroller, at, scrollTo, outerScrollTo, a, badges: () => fr.created.filter((e) => String(e.textContent) === badgeText), collapsed, invisible, clipped: () => invisible() || clipsOverflow(), contained: () => collapsed() || clipsOverflow() };
};

group('角标跟着页面内部滚动区：滚动后位置跟着元素走', () => {
  const p = scrollPage({});
  near2(p.at(), { left: 298, top: 340 }, '滚动前在元素左上角外面');
  p.scrollTo(100);
  near2(p.at(), { left: 298, top: 240 }, '内容区滚动 100 后，仍在元素左上角外面');
  p.scrollTo(150);
  near2(p.at(), { left: 298, top: 190 }, '再滚动到 150，仍跟着元素');
});

group('角标跟着页面内部滚动区：页面尺寸变化后位置跟着元素走', () => {
  const p = scrollPage({ off: 10 });
  ok(p.at().top >= 110, `滚动区内容最上沿 10px 处的元素：角标放到左下角外面，实际顶边 ${p.at().top}`);
  p.S.shift = 50;
  p.fr.resize();
  p.fr.flushFrames();
  near2({ left: p.at().left }, { left: 348 }, '尺寸变化后左边跟着元素');
  ok(p.at().top >= 110, `尺寸变化后仍在元素下方，实际顶边 ${p.at().top}`);
  const q = scrollPage({});
  q.S.scrollTop = 100;
  q.fr.resize();
  q.fr.flushFrames();
  near2(q.at(), { left: 298, top: 240 }, '滚动区已滚动 100 时尺寸变化，角标仍贴着元素');
});

group('角标跟着页面内部滚动区：「顶」按滚动区内容顶算', () => {
  const near = scrollPage({ off: 10 });
  ok(near.at().top >= 110, `距滚动区内容顶 10px（页面坐标已超过 24）：放左下角外面，实际顶边 ${near.at().top}`);
  near2({ left: near.at().left }, { left: 298 }, '放下方时左边对齐');
  const far = scrollPage({ top: 0, off: 100, scrollTop: 80 });
  near2(far.at(), { left: 298, top: 0 }, '距滚动区内容顶 100px、屏幕上离顶只有 20px：仍放左上角外面');
  const scrolled = scrollPage({ off: 10 });
  scrolled.scrollTo(0);
  ok(scrolled.at().top >= 110, '滚动事件之后判定不变');
});

group('角标跟着页面内部滚动区：「右边」按滚动区右边算', () => {
  const p = scrollPage({ nodeLeft: 770, nodeW: 20 });
  near2({ left: p.at().left + 40 }, { left: 792 }, '会伸出滚动区右边（800）时角标右边和标记框右边对齐');
});

group('角标跟着页面内部滚动区：被滚动区可见范围裁掉', () => {
  const part = scrollPage({ off: 300, scrollTop: 290 });
  ok(part.clipped(), '角标上半截（50 到 68）超出滚动区顶（60）：被裁或收起');
  const gone = scrollPage({});
  gone.scrollTo(1000);
  ok(gone.invisible(), '元素整个滚出内容区上方：角标收起');
  gone.scrollTo(0);
  ok(!gone.invisible(), '滚回来后角标重新显示');
  near2(gone.at(), { left: 298, top: 340 }, '滚回来后位置对');
  const below = scrollPage({ off: 1500 });
  ok(below.contained(), '元素在内容区可见范围下方：角标收起或被裁剪容器包住，不让整页多出滚动高度');
  below.scrollTo(1200);
  ok(!below.collapsed(), '滚到可见范围里后显示');
  near2(below.at(), { left: 298, top: 360 - 20 }, '滚进来后位置对');
});

group('角标跟着页面内部滚动区：内容没超出滚动区时同样按这个区域算', () => {
  [['auto', 'overflow:auto'], ['hidden', 'overflow:hidden']].forEach(([ov, name]) => {
    const top = scrollPage({ sh: 600, ov, off: 10 });
    ok(top.at().top >= 110, `${name} 且内容没超出：距内容顶 10px，角标放左下角外面，实际顶边 ${top.at().top}`);
  });
  const right = scrollPage({ sh: 600, nodeLeft: 770, nodeW: 20 });
  near2({ left: right.at().left + 40 }, { left: 792 }, '内容没超出：按区域右边（800）右对齐');
  const part = scrollPage({ sh: 600, off: 300, scrollTop: 290 });
  ok(part.clipped(), '内容没超出：超出区域可见范围的部分被裁或收起');
});

group('「修改」角标被内容区边缘裁掉时，悬停提示不被角标方框裁掉', () => {
  const insetOf = (p) => {
    const raw = p.badge.style.clipPath || p.badge.style['clip-path'] || '';
    const m = /inset\(\s*(-?[\d.]+)(?:px)?\s+(-?[\d.]+)(?:px)?\s+(-?[\d.]+)(?:px)?\s+(-?[\d.]+)(?:px)?\s*\)/.exec(raw);
    return m ? m.slice(1).map(Number) : null;
  };
  const p = scrollPage({ kind: 'mod', off: 300, scrollTop: 290 });
  const inset = insetOf(p);
  ok(inset !== null, `角标顶部超出内容区时设了 inset 形式的裁剪区域，实际 ${JSON.stringify(p.badge.style.clipPath)}`);
  if (inset) {
    ok(Math.abs(inset[0] - 10) <= 2, `上边按内容区顶（60）换算为约 10，实际 ${inset[0]}`);
    ok(inset[1] < 0 && inset[2] < 0 && inset[3] < 0, `右、下、左边为负数（方框外的提示可见），实际 ${inset.slice(1)}`);
  }
  const side = scrollPage({ kind: 'mod', nodeLeft: 760 });
  (side.badge.listeners.mouseenter || []).forEach((f) => f({ type: 'mouseenter', target: side.badge }));
  ok(String(side.tip.className).split(/\s+/).includes('mk-left'), `角标右边到内容区右边（800）放不下提示时放左边（窗口宽 1000 放得下也一样），实际 ${side.tip.className}`);
});

group('「修改」角标提示按所在区域的左右边摆放', () => {
  const p = scrollPage({ kind: 'mod', nodeLeft: 760, tipW: 600 });
  (p.badge.listeners.mouseenter || []).forEach((f) => f({ type: 'mouseenter', target: p.badge }));
  const cls = String(p.tip.className).split(/\s+/);
  ok(cls.includes('mk-below') && !cls.includes('mk-left'), `右边放不下，窗口左边放得下但区域左边（200）放不下：放到下面，实际 ${p.tip.className}`);
  const w = parseFloat(p.tip.style.width);
  ok(w > 0 && w <= 800 - p.at().left - 4 + 2, `放下面时宽度不超出区域右边（800），实际宽 ${p.tip.style.width}，角标左边 ${p.at().left}`);
});

group('改动标记：修改角标提示放在右边或左边', () => {
  const css = styleOf(load(chgData()).srcdoc());
  ok(rulesOf(css).some((r) => r.parts.includes('.mk-right') && /left:\s*100%/.test(r.body)), '.mk-right 在角标右边');
  ok(rulesOf(css).some((r) => r.parts.includes('.mk-left') && /right:\s*100%/.test(r.body)), '.mk-left 在角标左边');
  const run = (badgeRect, event) => {
    const a = load(chgData());
    const rectOf = (e) => {
      const text = String(e.textContent);
      if (/^原来：/.test(text)) return { top: 0, left: 0, right: 60, bottom: 18, width: 60, height: 18 };
      if (text === '修改') return badgeRect;
      return null;
    };
    const fr = richFrame(a.srcdoc(), { innerWidth: 800, rectOf });
    const badge = fr.created.find((e) => String(e.textContent) === '修改');
    const tip = fr.created.find((e) => /^原来：/.test(String(e.textContent)));
    (badge.listeners[event] || []).forEach((f) => f({ type: event, target: badge }));
    return String(tip.className).split(/\s+/);
  };
  ['focus', 'mouseenter'].forEach((ev) => {
    ok(run({ top: 100, left: 100, right: 140, bottom: 118, width: 40, height: 18 }, ev).includes('mk-right'), `${ev}：右边放得下时提示在角标右边`);
    const left = run({ top: 100, left: 700, right: 740, bottom: 118, width: 40, height: 18 }, ev);
    ok(left.includes('mk-left') && !left.includes('mk-right'), `${ev}：右边放不下、左边放得下时提示在角标左边`);
  });
});

group('改动标记：新增角标没有提示', () => {
  const a = load(chgData());
  const fr = richFrame(a.srcdoc());
  const add = fr.created.find((e) => String(e.textContent) === '新增');
  ['focus', 'mouseenter'].forEach((ev) => (add.listeners[ev] || []).forEach((f) => f({ type: ev, target: add })));
  eq(fr.created.filter((e) => /^原来：/.test(String(e.textContent))).map((e) => e.textContent).length, 1, '只有「修改」角标有提示元素');
  eq(add.children.length, 0, '新增角标里没有提示元素');
  ok(!add.listeners.focus && !add.listeners.mouseenter, '新增角标不监听悬停和聚焦');
});

group('改动标记：点条目后框里平滑滚到元素并居中', () => {
  const run = (reducedMotion) => {
    const a = load(chgData());
    settle(a);
    const rectOf = (e) => layerRect(e) || boxAt('保存按钮改色', { top: 300, left: 50, right: 250, bottom: 340 })(e);
    const fr = richFrame(a.srcdoc(), { rectOf, reducedMotion });
    const target = fr.els.find((e) => e.attributes['data-note'] === '保存按钮改色');
    const calls = [];
    target.scrollIntoView = (o) => calls.push(o);
    const n = a.sent().length;
    entryEl(a, '保存按钮改色').click();
    a.sent().slice(n).forEach((m) => fr.receive(m));
    return { fr, calls, a };
  };
  eq(run(false).calls.map((c) => [c.behavior, c.block]), [['smooth', 'center']], '平滑滚动并居中');
  eq(run(true).calls.map((c) => c.behavior), ['instant'], '开了减少动态效果时直接跳，用 instant（auto 会沿用页面 CSS 的 smooth）');
});

group('并排：角标按缩小比例反向放大', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('statePick', 2);
  const srcdoc = a.frames()[0].srcdoc;
  const k = 1 / Number((/"scale":([\d.]+)/.exec(srcdoc) || [])[1]);
  ok(k > 1.5, `k=${k}`);
  const fr = richFrame(srcdoc);
  const badges = fr.created.filter((e) => ['新增', '修改'].includes(String(e.textContent)));
  ok(badges.length === 2 && badges.every((b) => Math.abs(parseFloat((/scale\(([\d.]+)\)/.exec(b.style.transform) || [])[1]) - k) < 0.01), '角标带 scale(k)');
  ok(badges.every((b) => b.style.transformOrigin === '0 0'), '角标 transform-origin 为 0 0');
  const single = richFrame(load(chgData()).srcdoc());
  ok(single.created.filter((e) => String(e.textContent) === '新增').every((b) => !b.style.transform), '单个视图的角标不缩放');
});
const SHELL_CSS = (/<style>([\s\S]*?)<\/style>/.exec(HTML) || ['', ''])[1];
const WSCHEMES = [{ id: 'a', label: '方案 A', desc: '表格' }, { id: 'b', label: '方案 B', desc: '卡片' }];
const wPage = (id, name, extra) => Object.assign({
  id, name,
  states: [
    { id: 'diff', name: '有差异', html: { a: `<p>${id}_A</p>`, b: `<p>${id}_B</p>` } },
    { id: 'same', name: '相同', html: `<p>${id}_SAME</p>` },
  ],
}, extra || {});
const wData = (pages) => ({
  title: '设计宽度', version: 1, schemes: WSCHEMES.map((s) => ({ ...s })),
  pages: pages || [wPage('m', '手机页', { width: 390 }), wPage('d', '电脑页', { width: 1280 }), wPage('n', '无宽页'), wPage('t', '终端页', { terminal: true, width: 600 })],
});
const PG = { m: 0, d: 1, n: 2, t: 3 };
const boxOf = (w) => Math.max(w, 960) - 252;
const openSingle = (w, page, data) => {
  const a = enterSingleA(loadHtml(withData(data || wData()), null, w));
  if (page) a.pick('pagePick', PG[page]);
  return a;
};
const openSide = (w, page, data) => {
  const a = loadHtml(withData(data || wData()), null, w);
  if (page) a.pick('pagePick', PG[page]);
  return a;
};
const pxOf = (v) => (v === undefined || v === null || v === '' ? NaN : parseFloat(v));
const scaleOf = (e) => { const m = /scale\(([\d.]+)\)/.exec(String(e.style.transform || '')); return m ? Number(m[1]) : 1; };
const isFill = (e) => [undefined, '', '100%'].includes(e.style.width) && scaleOf(e) === 1;
const chainOf = (e) => { const out = []; for (let n = e; n; n = n.parent) out.push(n); return out; };
const styleText = (e) => Object.entries(e.style).map(([k, v]) => k.replace(/[A-Z]/g, (c) => '-' + c.toLowerCase()) + ':' + v).join(';');
const declsOf = (e) => {
  const tokens = String(e.className || '').split(/\s+/).filter(Boolean).map((t) => '.' + t).concat(e.id ? ['#' + e.id] : []);
  return rulesOf(SHELL_CSS).filter((r) => r.parts.some((p) => tokens.includes(p))).map((r) => r.body).concat([styleText(e)]).join(';');
};
const isCentered = (e, boxW, visW) => {
  const want = (boxW - visW) / 2;
  const chain = chainOf(e);
  const auto = chain.some((n) => /auto/.test(declsOf(n).match(/margin(-left)?:[^;]*/g)?.join(';') || ''));
  const flex = chain.some((n) => /(justify-content|text-align|place-items)\s*:\s*center/.test(declsOf(n)));
  const tx = /translate(?:X)?\((-?[\d.]+)px/.exec(String(e.style.transform || ''));
  const offs = [pxOf(e.style.left), pxOf(e.style.marginLeft), tx ? Number(tx[1]) : NaN];
  return auto || flex || offs.some((v) => Math.abs(v - want) <= 1);
};
const dashedBoxes = (a) => walkAll(a).filter((e) => !hiddenUpEl(e)).filter((e) => {
  const d = declsOf(e);
  return /(border|outline)\s*:[^;]*1px\s+dashed\s+var\(--accent\)/.test(d) && /(outline-offset|padding|margin)\s*:\s*2px/.test(d);
});
const scaleMsgs = (win, from = 0) => win.sent.slice(from).filter((m) => m && typeof m.scale === 'number');
const cellOf = (f) => chainOf(f.parent).find((n) => /放大/.test(norm(n)));
const approx = (got, want, tol, label) => ok(Math.abs(got - want) <= tol, `${label}：预期约 ${want}，实际 ${got}`);

group('填写区说明：width 一行', () => {
  const fill = HTML.slice(HTML.indexOf(START), HTML.indexOf(END));
  const pagesAt = fill.indexOf('pages：');
  ok(pagesAt >= 0 && /width/.test(fill.slice(pagesAt)), 'pages 说明里有 width');
  ['width：', '设计宽度', '正整数', '布局与断点', 'DESIGN.md', '手机 390、内容最多 1080 宽居中的页面 1080', '会随窗口变宽而铺满的页面', '后台', '管理台', '终端页面不写', '缩放由外壳负责'].forEach((p) => ok(fill.includes(p), `填写区说明含「${p}」`));
  ['手机页 390、电脑页 1280', '电脑页 1280'].forEach((p) => ok(!fill.includes(p), `填写区说明不含旧例子「${p}」`));
});

group('设计宽度：单个视图，宽度不超过框宽原尺寸居中', () => {
  const a = openSingle(1440, 'm');
  const s = a.$('stage');
  eq(s.style.width, '390px', '#stage 宽 390px');
  eq(scaleOf(s), 1, '缩放 1');
  ok(isCentered(s, boxOf(1440), 390), '水平居中');
  eq(a.txt('frameTitle'), '手机页 · 有差异', '标题只写页面名和状态名');
  ok(s.srcdoc.includes('m_A'), '框里是方案 A 的内容');
  ok(dashedBoxes(a).length >= 1, '页面四周有 1px 虚线框（var(--accent)），离页面 2px');
  ok([undefined, '', '100%'].includes(s.style.height), `不缩小时高度占满区域，实际 ${s.style.height}`);
});

group('设计宽度：单个视图，宽度超过框宽等比缩小', () => {
  const a = openSingle(1440, 'd');
  const s = a.$('stage');
  const box = boxOf(1440);
  eq(s.style.width, '1280px', '#stage 按设计宽度排版');
  approx(scaleOf(s), box / 1280, 0.001, '缩放比例');
  approx(1280 * scaleOf(s), box, 0.5, '缩小后宽度正好等于框宽');
  eq(a.txt('frameTitle'), '电脑页 · 有差异 · 缩到 93%', '标题带缩到 93%');
  ok(dashedBoxes(a).length >= 1, '虚线框存在');
  const h = String(s.style.height || '');
  ok(h.endsWith('%') ? Math.abs(parseFloat(h) - 100 / scaleOf(s)) < 0.5 : false, `排版高度 = 区域高度 ÷ 缩放比例（百分比写法），实际 ${h}`);
});

group('设计宽度：单个视图的取整与边界', () => {
  const at = (width, w) => { const d = wData([wPage('m', '页', { width })]); return openSingle(w, null, d); };
  const eqBox = at(1188, 1440);
  eq(scaleOf(eqBox.$('stage')), 1, '设计宽度等于框宽按原尺寸');
  eq(eqBox.txt('frameTitle'), '页 · 有差异', '等于框宽标题不带缩到');
  eq(at(1300, 1440).txt('frameTitle'), '页 · 有差异 · 缩到 91%', '1300 放进 1188 取整 91%');
  eq(at(1189, 1440).txt('frameTitle'), '页 · 有差异 · 缩到 100%', '1189 放进 1188 四舍五入 100%');
  eq(at(2400, 2560).txt('frameTitle'), '页 · 有差异 · 缩到 96%', '2400 放进 2308 取整 96%');
});

group('设计宽度：没写宽度和终端页面按没写处理', () => {
  ['n', 't'].forEach((k) => {
    const a = openSingle(1440, k);
    const s = a.$('stage');
    ok(isFill(s), `${k} 页面铺满整个框，实际 width=${s.style.width} transform=${s.style.transform}`);
    ok(!/缩到/.test(a.txt('frameTitle')), `${k} 标题无缩放文字`);
    eq(dashedBoxes(a).length, 0, `${k} 没有居中虚线框`);
  });
  eq(openSingle(1440, 'n').txt('frameTitle'), '无宽页 · 有差异', '没写宽度标题');
  eq(openSingle(1440, 't').txt('frameTitle'), '终端页 · 有差异', '终端页标题（width 被忽略）');
});

group('设计宽度：并排，宽度不超过格宽原尺寸居中', () => {
  const a = openSide(2560, 'm');
  const frames = a.frames();
  eq(frames.length, 2, '2 格');
  frames.forEach((f, i) => {
    const cell = cellOf(f);
    eq(f.style.width, '390px', `第 ${i + 1} 格 iframe 宽 390px`);
    eq(scaleOf(f), 1, `第 ${i + 1} 格缩放 1`);
    ok(isCentered(f, 1145, 390), `第 ${i + 1} 格页面水平居中`);
    ok(cell && /100%/.test(norm(cell)) && !/缩到/.test(norm(cell)), `第 ${i + 1} 格格子头写「100%」`);
    ok(cell && norm(cell).includes(WSCHEMES[i].label + '：' + WSCHEMES[i].desc), `第 ${i + 1} 格格子头左边是「${WSCHEMES[i].label}：${WSCHEMES[i].desc}」`);
  });
  eq(a.txt('frameTitle'), '手机页 · 有差异', '并排标题');
});

group('设计宽度：并排，宽度超过格宽等比缩小', () => {
  const a = openSide(2560, 'd');
  const want = 1145 / 1280;
  a.frames().forEach((f, i) => {
    const cell = cellOf(f);
    eq(f.style.width, '1280px', `第 ${i + 1} 格按设计宽度排版`);
    approx(scaleOf(f), want, 0.001, `第 ${i + 1} 格缩放`);
    approx(1280 * scaleOf(f), 1145, 0.5, `第 ${i + 1} 格缩小后正好放下`);
    ok(cell && /缩到 89%/.test(norm(cell)) && !/100%/.test(norm(cell)), `第 ${i + 1} 格格子头写「缩到 89%」`);
  });
});

group('设计宽度：并排，没写宽度和终端页面按格宽排版', () => {
  ['n', 't'].forEach((k) => {
    const a = openSide(2560, k);
    const scale = (2308 - 4 - 14) / (2 * 2308);
    a.frames().forEach((f, i) => {
      eq(f.style.width, '2308px', `${k} 第 ${i + 1} 格按整个框的宽度排版`);
      approx(scaleOf(f), scale, 0.001, `${k} 第 ${i + 1} 格缩放`);
      const cell = cellOf(f);
      ok(cell && /缩到 50%/.test(norm(cell)), `${k} 第 ${i + 1} 格格子头写「缩到 50%」`);
    });
  });
});

group('设计宽度：并排放大和选顶栏方案进入单个视图排版一致', () => {
  const direct = openSingle(1440, 'd');
  const viaZoom = openSide(1440, 'd');
  zoomButtons(viaZoom)[1]?.click();
  const viaPick = openSide(1440, 'd');
  viaPick.pick('schemePick', 1);
  [['放大', viaZoom], ['顶栏方案', viaPick]].forEach(([name, a]) => {
    const s = a.$('stage');
    eq(s.style.width, direct.$('stage').style.width, `${name}：设计宽度不变`);
    approx(scaleOf(s), scaleOf(direct.$('stage')), 0.001, `${name}：缩放一致`);
    eq(a.txt('frameTitle'), '电脑页 · 有差异 · 缩到 93%', `${name}：标题一致`);
    ok(s.srcdoc.includes('d_B'), `${name}：是方案 B 的内容`);
  });
});

group('设计宽度：各方案相同的状态按单个视图规则显示', () => {
  const m = openSide(1440, 'm');
  m.pick('statePick', 1);
  eq(m.frames().length, 1, '只显示一份');
  eq(m.$('stage').style.width, '390px', '手机页宽 390px');
  eq(scaleOf(m.$('stage')), 1, '缩放 1');
  ok(isCentered(m.$('stage'), boxOf(1440), 390), '居中');
  const d = openSide(1440, 'd');
  d.pick('statePick', 1);
  eq(d.$('stage').style.width, '1280px', '电脑页宽 1280px');
  approx(scaleOf(d.$('stage')), boxOf(1440) / 1280, 0.001, '缩放按框宽');
  ok(/缩到 93%/.test(d.txt('frameTitle')), `标题含缩到 93%，实际 ${d.txt('frameTitle')}`);
});

group('设计宽度：拉伸窗口，单个视图只重算缩放和位置', () => {
  const a = openSingle(1440, 'd');
  const s = a.$('stage');
  let writes = 0;
  let held = s.srcdoc;
  Object.defineProperty(s, 'srcdoc', { get: () => held, set: (v) => { writes++; held = v; } });
  const mark = a.sent().length;
  a.resize(2560);
  eq(writes, 0, '拉宽后 srcdoc 不被重新赋值');
  ok(a.$('stage') === s, '#stage 未被替换');
  eq(s.style.width, '1280px', '设计宽度不变');
  eq(scaleOf(s), 1, '拉到放得下后缩放 1');
  ok(isCentered(s, boxOf(2560), 1280), '重新居中');
  eq(a.txt('frameTitle'), '电脑页 · 有差异', '标题缩放文字去掉');
  const up = scaleMsgs(a.$('stage').contentWindow, mark);
  eq(up.length, 1, '缩放变了给 iframe 发一条 { scale }');
  eq(up[0] && up[0].scale, 1, '消息里是新缩放 1');
  const mark2 = a.sent().length;
  a.resize(1440);
  eq(writes, 0, '缩窄后 srcdoc 仍未被重新赋值');
  const down = scaleMsgs(s.contentWindow, mark2);
  eq(down.length, 1, '缩窄后再发一条 { scale }');
  ok(down[0] && down[0].scale > 0 && down[0].scale <= 1, '0 < scale ≤ 1');
  approx(down[0] ? down[0].scale : NaN, boxOf(1440) / 1280, 0.001, '消息里是新缩放');
  approx(scaleOf(s), boxOf(1440) / 1280, 0.001, '#stage 缩放同步');
  eq(a.txt('frameTitle'), '电脑页 · 有差异 · 缩到 93%', '标题缩放文字回来');
});

group('设计宽度：拉伸窗口，缩放没变的框不收消息，没写宽度的框铺满', () => {
  const m = openSingle(1440, 'm');
  const mm = m.sent().length;
  m.resize(2560);
  eq(scaleMsgs(m.$('stage').contentWindow, mm).length, 0, '手机页缩放仍是 1，不发 { scale }');
  ok(isCentered(m.$('stage'), boxOf(2560), 390), '手机页重新居中');
  const n = openSingle(1440, 'n');
  const s = n.$('stage');
  let writes = 0;
  let held = s.srcdoc;
  Object.defineProperty(s, 'srcdoc', { get: () => held, set: (v) => { writes++; held = v; } });
  n.resize(2560);
  eq(writes, 0, '没写宽度的页面拉伸后 srcdoc 不被重新赋值');
  ok(isFill(s), '仍铺满');
});

group('设计宽度：拉伸窗口，并排不重建格子', () => {
  const a = openSide(2560, 'd');
  const framesBefore = a.frames();
  const cellsBefore = framesBefore.map(cellOf);
  const gridBefore = a.$('sideGrid').children.slice();
  const counters = framesBefore.map((f) => {
    const c = { writes: 0, held: f.srcdoc };
    Object.defineProperty(f, 'srcdoc', { get: () => c.held, set: (v) => { c.writes++; c.held = v; } });
    return c;
  });
  const marks = framesBefore.map((f) => f.contentWindow.sent.length);
  a.resize(1800);
  const framesAfter = a.frames();
  ok(framesAfter.length === 2 && framesAfter.every((f, i) => f === framesBefore[i]), 'iframe 还是原来那两个');
  ok(framesAfter.every((f, i) => cellOf(f) === cellsBefore[i]), '格子元素没被替换');
  ok(a.$('sideGrid').children.length === gridBefore.length && a.$('sideGrid').children.every((c, i) => c === gridBefore[i]), '#sideGrid 的子元素没被替换');
  eq(counters.map((c) => c.writes), [0, 0], 'srcdoc 没被重新赋值');
  const want = (1548 - 4 - 14) / 2 / 1280;
  framesAfter.forEach((f, i) => {
    approx(scaleOf(f), want, 0.001, `第 ${i + 1} 格新缩放`);
    const msgs = scaleMsgs(f.contentWindow, marks[i]);
    eq(msgs.length, 1, `第 ${i + 1} 格收到一条 { scale }`);
    approx(msgs[0] ? msgs[0].scale : NaN, want, 0.001, `第 ${i + 1} 格消息里的缩放`);
    ok(/缩到 60%/.test(norm(cellOf(f))), `第 ${i + 1} 格格子头写「缩到 60%」`);
  });
});

group('设计宽度：拉伸窗口，并排里放得下的格和没写宽度的格', () => {
  const m = openSide(2560, 'm');
  const fm = m.frames();
  const marks = fm.map((f) => f.contentWindow.sent.length);
  m.resize(1800);
  fm.forEach((f, i) => {
    eq(scaleMsgs(f.contentWindow, marks[i]).length, 0, `手机页第 ${i + 1} 格缩放仍是 1，不发 { scale }`);
    ok(isCentered(f, 765, 390), `手机页第 ${i + 1} 格在新格宽里居中`);
    ok(/100%/.test(norm(cellOf(f))), `手机页第 ${i + 1} 格格子头仍写「100%」`);
  });
  const n = openSide(2560, 'n');
  const fn = n.frames();
  const marksN = fn.map((f) => f.contentWindow.sent.length);
  n.resize(1800);
  fn.forEach((f, i) => {
    eq(f.style.width, '1548px', `无宽页第 ${i + 1} 格按新框宽排版`);
    eq(scaleMsgs(f.contentWindow, marksN[i]).length, 1, `无宽页第 ${i + 1} 格收到 { scale }`);
    ok(/缩到 49%/.test(norm(cellOf(f))), `无宽页第 ${i + 1} 格格子头写「缩到 49%」`);
  });
});

group('设计宽度：框内脚本收到 { scale } 调整角标和标记框线宽', () => {
  const html = '<p data-chg="add" data-note="NA">甲</p><p data-chg="mod" data-was="旧" data-note="NB">乙</p>';
  const data = wData([wPage('d', '电脑页', { width: 1280, states: [{ id: 'x', name: '态', html }] })]);
  const a = openSingle(1440, null, data);
  const fr = richFrame(a.srcdoc());
  const badges = () => fr.created.filter((e) => ['新增', '修改'].includes(String(e.textContent)));
  ok(badges().length === 2, '框里有两个角标');
  fr.receive({ scale: 0.5 });
  ok(badges().every((b) => scaleOf(b) === 2 && b.style.transformOrigin === '0 0'), '收到 scale 0.5 后角标缩放为 2');
  const dump = JSON.stringify([fr.root.style, ...fr.created.map((e) => [e.style, e.textContent]), ...fr.els.map((e) => e.style)]);
  ok(/(^|[^\d.])4(\.0+)?px/.test(dump), '标记框线宽调成 4px（2px ÷ 0.5）');
  eq(fr.errors.length, 0, '框内脚本不报错');
  fr.receive({ scale: 1 });
  ok(badges().every((b) => scaleOf(b) === 1), '收到 scale 1 后角标回到原尺寸');
  fr.receive({ scale: 0.25 });
  ok(badges().every((b) => scaleOf(b) === 4), '收到 scale 0.25 后角标缩放为 4');
});
const errData = () => wData([
  wPage('b', '坏页', { width: 1280, states: [{ id: 'x', name: '态', html: '<p data-chg="change" data-note="n">x</p>' }] }),
  wPage('d', '电脑页', { width: 1280 }),
]);
const isErrPage = (a, label) => {
  const s = a.$('stage');
  eq(a.txt('frameTitle'), '原型填写有误', `${label}：标题`);
  ok(s.srcdoc.includes('原型填写有误，这不是正式页面'), `${label}：#stage 显示红字报错页`);
  ok(isFill(s), `${label}：报错页铺满框，实际 width=${s.style.width} transform=${s.style.transform}`);
  eq(dashedBoxes(a).length, 0, `${label}：没有居中虚线框样式`);
};

group('填写有误：写了 width 的页面报错后铺满框，拉伸不带缩放', () => {
  const a = openSingle(1440, null, errData());
  settle(a);
  isErrPage(a, '报错');
  const mark = a.sent().length;
  a.resize(1800);
  isErrPage(a, '拉伸后');
  eq(scaleMsgs(a.$('stage').contentWindow, mark).length, 0, '不给 #stage 发 { scale }');
});

group('填写有误：从写了 width 的单个视图切到并排渲染出错的状态', () => {
  const d = wData([wPage('d', '电脑页', { width: 1280, states: [
    { id: 'ok', name: '正常', html: { a: '<p>OK_A</p>', b: '<p>OK_B</p>' } },
    { id: 'bad', name: '缺方案', html: { a: '<p>only a</p>' } },
  ] })]);
  const a = openSingle(1440, null, d);
  approx(scaleOf(a.$('stage')), boxOf(1440) / 1280, 0.001, '出错前按设计宽度缩小');
  a.pick('statePick', 1);
  eq(a.errors.length, 0, '单个视图只看当前方案，不报错');
  sideToggleEl(a)?.click();
  isErrPage(a, '并排渲染出错');
  const mark = a.sent().length;
  a.resize(1800);
  isErrPage(a, '并排出错后拉伸');
  eq(scaleMsgs(a.$('stage').contentWindow, mark).length, 0, '拉伸时不给 #stage 发 { scale }');
});

group('填写有误：报错后切到正常的页面恢复，拉伸照常重算', () => {
  const a = openSingle(1440, null, errData());
  settle(a);
  a.resize(1500);
  a.pick('pagePick', 1);
  const s = a.$('stage');
  eq(s.style.width, '1280px', '恢复后按设计宽度排版');
  approx(scaleOf(s), boxOf(1500) / 1280, 0.001, '恢复后缩放');
  eq(a.txt('frameTitle'), '电脑页 · 有差异 · 缩到 98%', '恢复后标题');
  const mark = a.sent().length;
  a.resize(2560);
  eq(scaleOf(s), 1, '拉伸后缩放重算为 1');
  ok(isCentered(s, boxOf(2560), 1280), '拉伸后重新居中');
  eq(a.txt('frameTitle'), '电脑页 · 有差异', '拉伸后标题更新');
  eq(scaleMsgs(s.contentWindow, mark).length, 1, '拉伸后给 #stage 发 { scale }');

  const d = wData([wPage('d', '电脑页', { width: 1280, states: [
    { id: 'bad', name: '缺方案', html: { a: '<p>only a</p>' } },
    { id: 'ok', name: '正常', html: { a: '<p>OK_A</p>', b: '<p>OK_B</p>' } },
  ] })]);
  const b = openSide(2560, null, d);
  isErrPage(b, '并排缺方案');
  b.pick('statePick', 1);
  const frames = b.frames();
  eq(frames.length, 2, '切到正常状态后恢复 2 格');
  const marks = frames.map((f) => f.contentWindow.sent.length);
  b.resize(1800);
  ok(b.frames().length === 2 && b.frames().every((f, i) => f === frames[i]), '恢复后拉伸不重建格子');
  frames.forEach((f, i) => eq(scaleMsgs(f.contentWindow, marks[i]).length, 1, `恢复后拉伸第 ${i + 1} 格收到 { scale }`));
});

group('设计宽度：拉伸窗口，滚动位置不变', () => {
  [['单个视图', (w) => openSingle(w, 'd')], ['并排', (w) => openSide(w, 'd')]].forEach(([name, open]) => {
    const a = open(2560);
    const cells = cellsOf(a);
    C(cells, 0).fr.scrollAt(1500);
    pump(a, cells);
    const before = cells.map((c) => [c.fr.lastScroll(), c.fr.scrolls.length]);
    const marks = cells.map((c) => c.win.sent.length);
    a.resize(1800);
    pump(a, cells);
    ok(a.frames().length === cells.length && a.frames().every((f, i) => f === cells[i].f), `${name}：拉伸后还是原来的 iframe`);
    cells.forEach((c, i) => {
      const extra = c.win.sent.slice(marks[i]);
      ok(extra.every((m) => typeof m.scale === 'number' && !('scrollRatio' in m)), `${name}：第 ${i + 1} 框拉伸时只收到 { scale }，没有 scrollRatio`);
      eq([c.fr.lastScroll(), c.fr.scrolls.length], before[i], `${name}：第 ${i + 1} 框滚动位置和滚动次数不变`);
    });
  });
});
const inAside = (e) => chainOf(e).some((n) => ['sideTitle', 'schemeCurrent', 'pagePick', 'statePick', 'stateLabel'].includes(n.id));
const titlesOf = (a, text) => walkAll(a).filter((e) => norm(e) === text && !e.children.some((c) => norm(c) === text));
const listBoxOf = (a, title, notes) => {
  const t = titlesOf(a, title)[0];
  return t && chainOf(t).find((n) => notes.every((s) => norm(n).includes(s)));
};
const heightOfList = (box, other) => {
  const stop = chainOf(box).find((n) => n !== box && other && norm(n).includes(norm(other)));
  const chain = chainOf(box).slice(0, stop ? chainOf(box).indexOf(stop) : undefined);
  const h = chain.map((n) => n.style.height || n.style.minHeight).find((v) => pxOf(v) > 0);
  return h;
};
const bulk = (n, tag) => Array.from({ length: n }, (_, i) => `<p data-chg="add" data-note="${tag}块${i + 1}">x</p>`).join('');
const mk2Chg = (extra) => {
  const d = mkSide(SIDE3.slice(0, 2));
  d.pages[0].states[2].html = { a: '<p>SIDE_A</p>' + bulk(2, 'A'), b: '<p>SIDE_B</p>' + bulk(5, 'B') };
  if (extra) d.pages[0].states.push(extra);
  return d;
};

group('改动列表在框下面：左栏没有改动列表', () => {
  const aside = (/<aside[\s\S]*?<\/aside>/.exec(HTML) || [''])[0];
  ok(!aside.includes('id="changeList"'), '<aside> 里没有 id="changeList"');
  ok(!aside.includes('本次改动'), '<aside> 里没有「本次改动」');
  const at = (s) => HTML.indexOf(s);
  ok(at('id="changeList"') > at('id="stage"') && at('id="changeList"') < at('</main>'), '#changeList 在 #stage 后面、<main> 里面');
  const a = load(chgData());
  settle(a);
  eq(walkAll(a).filter((e) => inAside(e) && /本次改动|chg-/.test(norm(e) + String(e.className || ''))).length, 0, '运行时左栏里没有改动标题和条目');
  ok(titlesOf(a, '本次改动 3 处').length === 1 && !inAside(titlesOf(a, '本次改动 3 处')[0]), '标题「本次改动 3 处」只有一个，不在左栏');
  ok(chainOf(titlesOf(a, '本次改动 3 处')[0] || a.$('stage')).includes(a.$('changeList')), '标题在 #changeList 里');
});

group('改动列表在框下面：填写区说明', () => {
  const fill = HTML.slice(HTML.indexOf(START), HTML.indexOf(END));
  ['在框下面列出改动', '框下面的改动列表显示这句话'].forEach((p) => ok(fill.includes(p), `含「${p}」`));
  ['在左栏列出改动', '左栏改动列表'].forEach((p) => ok(!fill.includes(p), `不含「${p}」`));
});

group('改动列表在框下面：单个视图无改动只占一行、整页新增', () => {
  const a = load(chgData());
  a.pick('statePick', 1);
  settle(a);
  eq(norm(a.$('changeList')), '这个状态没有改动', '列表只有一行「这个状态没有改动」');
  eq(titlesOf(a, '本次改动 0 处').length, 0, '没有标题');
  a.pick('pagePick', 1);
  settle(a);
  eq(norm(a.$('changeList')).replace(/\s+/g, ''), '本次改动1处新增整页新增', '整页新增：标题加一条「新增 整页新增」');
  ok(!canClick(entryEl(a, '整页新增')), '这一条不可点');
});


group('改动列表和页面同时出现：单个视图加载时就列出', () => {
  const a = load(chgData());
  const list = () => norm(a.$('changeList'));
  a.pick('statePick', 0);
  const early = list();
  ok(early.includes('本次改动 3 处'), `框里页面还没报告时已有标题，实际 ${early}`);
  ['导出按钮', '保存按钮改色', '打印按钮'].forEach((n) => ok(early.includes(n), `框里页面还没报告时已列出「${n}」`));
  ok(early.indexOf('导出按钮') < early.indexOf('保存按钮改色') && early.indexOf('保存按钮改色') < early.indexOf('打印按钮'), '条目顺序和页面里一致');
  const fr = settle(a);
  eq(list(), early, '框里页面报告到了且相同：列表不变');
  const rep = fr.posts.find((m) => Array.isArray(m.changes));
  a.send({ ...rep, changes: [...rep.changes, { id: 3, kind: 'add', note: '脚本另加的块' }] });
  ok(list().includes('本次改动 4 处') && list().includes('脚本另加的块'), `报告里多出条目：列表按报告更新，实际 ${list()}`);

  a.pick('statePick', 2);
  ok(list().includes('本次改动 2 处') && list().includes('筛选栏') && list().includes('标题文字'), `切状态时就列出，实际 ${list()}`);
  a.pick('pagePick', 2);
  ok(list().includes('本次改动 2 处') && list().includes('提示那句话') && list().includes('旧提示行'), `切页面时就列出（终端页），实际 ${list()}`);
  a.pick('pagePick', 0);
  a.pick('statePick', 1);
  eq(list(), '这个状态没有改动', '没有改动的状态规则不变');
  a.pick('schemePick', 1);
  a.pick('statePick', 0);
  ok(list().includes('本次改动 3 处'), `切方案时就列出，实际 ${list()}`);
});

group('改动列表和页面同时出现：并排每格加载时就列出', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('statePick', 2);
  const text = () => walkAll(a).map(norm).join('\n');
  const early = text();
  ok(early.includes('本次改动 2 处') && early.includes('A块一') && early.includes('A块二'), '方案 A 格：框里页面还没报告时已列出 2 条');
  ok(early.includes('本次改动 1 处') && early.includes('B块一'), '方案 B 格：已列出 1 条');
  const before = a.frames().map((f) => f.srcdoc.length);
  ok(before.length === 3, '仍是 3 格');
  const cells = pump(a, a.frames().map((f) => startCell(f)));
  eq(cells.length, 3, '框里页面加载并报告后仍是 3 格');
  ok(text() === early, '报告到了且相同：各格列表不变');
});

group('改动列表和页面同时出现：先列出的和浏览器解析后的结果一致', () => {
  const html = [
    '<p data-chg="add" data-note="A&mdash;B">甲</p>',
    '<p data-chg="add" data-note="C&nbsp;D">乙</p>',
    '<p data-chg="add" data-note="E&#x27;F">丙</p>',
    '<p data-chg="add" data-note="G&apos;H">丁</p>',
    '<!-- <p data-chg="add" data-note="注释里的"></p> -->',
    "<p data-chg='mod' data-was='旧' data-note='单引号写法'>戊</p>",
    '<p data-chg=del data-note=无引号写法></p>',
    '<p data-chg="add" data-note="第一个" data-note="第二个">己</p>',
  ].join('');
  const a = load(oneState(html));
  const early = norm(a.$('changeList')).replace(/\s+/g, '');
  const want = ['新增A—B', '新增C D', "新增E'F", "新增G'H", '修改单引号写法', '删除无引号写法', '新增第一个'];
  const wantText = ('本次改动 7 处' + want.join('')).replace(/\s+/g, '');
  ok(early === wantText, `框里页面还没报告时，列表和浏览器解析结果一致：预期 ${wantText}，实际 ${early}`);
});

group('改动列表在框下面：单个视图只列当前方案、页面、状态', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('statePick', 2);
  a.pick('schemePick', 0);
  pump(a, cellsOf(a));
  const list = () => norm(a.$('changeList'));
  ok(list().includes('本次改动 2 处') && list().includes('A块一') && list().includes('A块二') && !list().includes('B块一'), `方案 A：只列自己的 2 条，实际 ${list()}`);
  a.pick('schemePick', 1);
  pump(a, cellsOf(a));
  ok(list().includes('本次改动 1 处') && list().includes('B块一') && !list().includes('A块'), `切到方案 B 后跟着换，实际 ${list()}`);
  a.pick('statePick', 0);
  pump(a, cellsOf(a));
  eq(list(), '这个状态没有改动', '切到无改动的状态后跟着换');
});

const contentHeight = (root) => {
  let h = 0;
  const rec = (n) => n.children.forEach((c) => {
    if (c.tagName === 'H3' || c.tagName === 'P') h += 22;
    else if (c.tagName === 'BUTTON' || /(^|\s)chg-item(\s|$)/.test(String(c.className))) h += 28;
    if (c.tagName !== 'BUTTON') rec(c);
  });
  rec(root);
  return h;
};
const withContentHeights = (fn) => {
  Object.defineProperty(El.prototype, 'scrollHeight', {
    configurable: true,
    get() { return contentHeight(this); },
    set(v) { Object.defineProperty(this, 'scrollHeight', { value: v, writable: true, configurable: true }); },
  });
  try { fn(); } finally { delete El.prototype.scrollHeight; }
};
group('改动列表在框下面：并排每格下面各一条列表', () => {
  withContentHeights(() => {
    const a = loadRaw(mk2Chg());
    a.pick('statePick', 2);
    const cells = cellsOf(a);
    eq(cells.length, 2, '2 格');
    const A = listBoxOf(a, '本次改动 2 处', ['A块1', 'A块2']);
    const B = listBoxOf(a, '本次改动 5 处', ['B块1', 'B块5']);
    ok(!!A && !!B, '两格各有自己的标题「本次改动 2 处」「本次改动 5 处」');
    ok(A && !/B块/.test(norm(A)), 'A 格列表不含方案 B 的条目');
    ok(B && !/A块/.test(norm(B)), 'B 格列表不含方案 A 的条目');
    ok(!/·\s*\d+\s*处/.test(listText(a)), '不出现「<短名> · N 处」分段行');
    [[A, 0], [B, 1]].forEach(([box, i]) => {
      const col = chainOf(cells[i].f).find((n) => box && norm(n).includes(norm(box)));
      ok(!!col && !(i === 0 ? /B块/ : /A块/).test(norm(col)), `第 ${i + 1} 格的页面和它的列表在同一列里，不含另一格的列表`);
    });
    const hA = A && heightOfList(A, B);
    const hB = B && heightOfList(B, A);
    ok(hA !== undefined && hA === hB, `两条列表被设成同一个高度值，实际 ${hA} / ${hB}`);
    if (A) entryEl(a, 'A块2')?.click();
    ok(cells[0].win.sent.length > 0 && cells[0].win.sent.some((m) => typeof m.locate === 'number'), '点 A 格的条目：A 格收到定位消息');
  });
});

group('改动列表在框下面：并排各方案相同只显示一份时只有一条列表', () => {
  const a = loadRaw(mk2Chg({ id: 'sc', name: '共用', html: '<p data-chg="add" data-note="共用块">x</p>' }));
  a.pick('statePick', 3);
  pump(a, cellsOf(a));
  eq(a.frames().length, 1, '只显示一份页面');
  eq(titlesOf(a, '本次改动 1 处').length, 1, '只有一个标题');
  eq(entryCount(a, '共用块'), 1, '条目只出现一次');
  const b = loadRaw(mk2Chg());
  b.pick('statePick', 1);
  pump(b, cellsOf(b));
  eq(entryCount(b, '这个状态没有改动'), 1, '没有改动时也只有一行说明');
});

group('改动列表：每条改动是一个小块，一行放多个', () => {
  const long = '这是一句很长很长的改动描述，一直写到超过三百二十像素宽的小块放不下的地方为止，还要再多写几个字';
  const a = load(oneState(`<p data-chg="add" data-note="短描述">x</p><p data-chg="mod" data-was="旧" data-note="${long}">y</p><p data-chg="del" data-note="删了它"></p>`));
  settle(a);
  const first = entryEl(a, '短描述');
  const second = entryEl(a, long.slice(0, 10));
  ok(first && second && first !== second, '每条改动一个小块');
  ok(norm(first).includes('新增') && norm(first).includes('短描述'), '小块左边是类型标签、右边是描述');
  const box = first && first.parent;
  ok(box && box === second.parent && !norm(box).includes('本次改动'), '所有小块在同一个容器里，标题行不在容器里');
  const boxDecls = box ? declsOf(box) : '';
  ok(/flex-wrap\s*:\s*wrap/.test(boxDecls) || /display\s*:\s*grid/.test(boxDecls) || /display\s*:\s*inline/.test(boxDecls), `容器让小块一行放多个、放不下换行，实际 ${boxDecls}`);
  const itemDecls = first ? declsOf(first) : '';
  ok(/max-width\s*:\s*(320px|min\(\s*320px\s*,\s*100%\s*\))/.test(itemDecls), `小块最宽 320px（列表比 320 窄时占满一行），实际 ${itemDecls}`);
  ok(!/(^|[;\s])width\s*:\s*100%/.test(itemDecls), '小块不是整行宽');
  const descEl = (b, text) => chainDown(b).find((e) => norm(e) === text && !e.children.length) || null;
  const chainDown = (e) => [e, ...e.children.flatMap(chainDown)];
  const d = second ? descEl(second, long) : null;
  const dDecls = d ? declsOf(d) : '';
  ok(/text-overflow\s*:\s*ellipsis/.test(dDecls) && /white-space\s*:\s*nowrap/.test(dDecls) && /overflow\s*:\s*hidden/.test(dDecls), `描述单行、超出用省略号，实际 ${dDecls}`);
  ok(second && chainDown(second).some((e) => e.getAttribute('title') === long), '鼠标停在小块上显示完整描述（title 属性）');
  const heads = titlesOf(a, '本次改动 3 处');
  ok(heads.length === 1, '第一行单独写「本次改动 3 处」');
  flip(a);
  const del = entryEl(a, '删了它');
  ok(del && isDisabled(del), '标记关着时删除小块点了没有反应');
  ok(rulesOf(SHELL_CSS).some((r) => r.parts.some((x) => /chg-item.*:disabled|:disabled/.test(x)) && /opacity\s*:/.test(r.body)), '删除小块半透明（disabled 样式带 opacity）');
});

group('改动列表在框下面：标记关着', () => {
  const d = mk2Chg();
  d.pages[0].states[2].html = {
    a: '<p>SIDE_A</p><p data-chg="add" data-note="A新增">x</p><div data-chg="del" data-note="A删除"></div>',
    b: '<p>SIDE_B</p><p data-chg="add" data-note="B新增一">x</p><p data-chg="mod" data-was="旧" data-note="B修改">y</p>',
  };
  const a = loadRaw(d);
  a.pick('statePick', 2);
  pump(a, cellsOf(a));
  flip(a);
  ok(isDisabled(entryEl(a, 'A删除')), '删除条目 disabled');
  ok(canClick(entryEl(a, 'A新增')) && canClick(entryEl(a, 'B修改')), '新增、修改条目照常可点');
  eq(entryCount(a, '标记关着，占位条不显示'), 1, '提示只出现一次');
  const A = listBoxOf(a, '本次改动 2 处', ['A新增', 'A删除']);
  ok(A && norm(A).includes('标记关着，占位条不显示'), '提示在含删除条目的那一格列表里');
});

group('改动列表在框下面：30 处改动时限高并在列表内滚动', () => {
  const html = bulk(30, 'N');
  const a = load(oneState(html));
  settle(a);
  const first = entryEl(a, 'N块1');
  ok(!!first, '30 条都列出');
  eq(walkAll(a).filter((e) => /^新增N块\d+$/.test(norm(e)) && canClick(e)).length, 30, '30 条都可点');
  const chain = chainOf(first || a.$('stage'));
  const upto = chain.slice(0, chain.indexOf(a.$('changeList')) + 1);
  const decls = upto.map(declsOf).join(';');
  ok(upto.length > 1 && /overflow(-y)?\s*:\s*(auto|scroll)/.test(decls), '列表可在内部上下滚动（overflow-y: auto）');
  ok(/max-height\s*:[^;]*(25%|25vh|0?\.25)/.test(decls), '最高为区域高度的 25%（max-height）');
});

group('改动列表间距和空状态字号与确认的预览一致', () => {
  const body = (sel) => rulesOf(SHELL_CSS).filter((r) => r.parts.includes(sel)).map((r) => r.body).join(';');
  ok(/margin-top\s*:\s*8px/.test(body('#changeList')), '列表离框 8 像素');
  ok(/margin\s*:\s*0 0 4px/.test(body('#changeList h3')), '标题离第一行小块 4 像素');
  ok(/font-size\s*:\s*12px/.test(body('.chg-hint:only-child')), '「这个状态没有改动」字号 12 像素');
});

group('改动列表在框下面：有改动列表时设计宽度排版和缩放仍成立', () => {
  const d = wData([wPage('d', '电脑页', { width: 1280, states: [{ id: 'x', name: '态', html: bulk(3, 'W') }] })]);
  const a = openSingle(1440, null, d);
  settle(a);
  eq(a.$('stage').style.width, '1280px', '按设计宽度排版');
  approx(scaleOf(a.$('stage')), boxOf(1440) / 1280, 0.001, '缩放');
  a.resize(2560);
  eq(scaleOf(a.$('stage')), 1, '拉伸后重算缩放');
  eq(titlesOf(a, '本次改动 3 处').length, 1, '列表仍在');
});
const sideLists = (a) => {
  const hints = titlesOf(a, '这个状态没有改动').map((h) => h.parent);
  const A = listBoxOf(a, '本次改动 2 处', ['A块1']);
  const B = listBoxOf(a, '本次改动 5 处', ['B块1']);
  return { hints, A, B };
};

group('改动列表在框下面：并排同高等于条数最多那格的内容高度', () => {
  withContentHeights(() => {
    const a = loadRaw(mk2Chg(), null, 1440);
    a.$('sideGrid').clientHeight = 2000;
    a.pick('statePick', 2);
    pump(a, cellsOf(a));
    const { A, B } = sideLists(a);
    ok(!!A && !!B, '两格列表都在');
    eq([contentHeight(A), contentHeight(B)], [78, 162], '假内容高度：2 条 78、5 条 162');
    eq([A && A.style.height, B && B.style.height], ['162px', '162px'], '两格列表高度都等于内容最多那格的 162px，没超上限');

    const b = loadRaw(mk2Chg(), null, 1440);
    b.$('sideGrid').clientHeight = 2000;
    b.pick('statePick', 0);
    pump(b, cellsOf(b));
    const hints = titlesOf(b, '这个状态没有改动').map((h) => h.parent);
    eq(hints.length, 2, '两格都没有改动：各一行说明');
    eq(hints.map((l) => l.style.height), ['22px', '22px'], '两格都没有改动时高度就是内容高度 22px，不是更大的固定值');
  });
});

group('改动列表在框下面：窗口高度变小后并排列表重新对齐到上限', () => {
  withContentHeights(() => {
    const a = loadRaw(mk2Chg(), null, 1440);
    a.$('sideGrid').clientHeight = 2000;
    a.pick('statePick', 2);
    pump(a, cellsOf(a));
    const before = sideLists(a);
    eq([before.A.style.height, before.B.style.height], ['162px', '162px'], '区域高时都是 162px');
    a.$('sideGrid').clientHeight = 400;
    a.resize(1440);
    const after = sideLists(a);
    eq([after.A.style.height, after.B.style.height], ['100px', '100px'], '区域高度 400 → 上限 100px，两格都等于新的上限');
    a.$('sideGrid').clientHeight = 2000;
    a.resize(1440);
    const back = sideLists(a);
    eq([back.A.style.height, back.B.style.height], ['162px', '162px'], '区域变高后回到内容高度');
  });
});

group('改动列表在框下面：报错页下面不留旧改动列表', () => {
  const bad = { id: 'bad', name: '缺方案', html: { a: '<p>only a</p>' } };
  const a = loadRaw(mk2Chg(bad));
  a.pick('schemePick', 0);
  a.pick('statePick', 2);
  pump(a, cellsOf(a));
  ok(norm(a.$('changeList')).includes('本次改动 2 处'), '出错前单个视图列表显示「本次改动 2 处」');
  a.pick('statePick', 3);
  sideToggleEl(a)?.click();
  eq(a.txt('frameTitle'), '原型填写有误', '开并排后并排渲染出错：标题');
  eq(norm(a.$('changeList')), '', '#changeList 为空');
  ok(!has(a, '本次改动'), '没有「本次改动」');
  eq(walkAll(a).filter((e) => canClick(e) && /^(新增|修改|删除)/.test(norm(e))).length, 0, '没有可点的改动条目');

  const b = loadRaw(mk2Chg());
  b.pick('schemePick', 0);
  b.pick('statePick', 2);
  pump(b, cellsOf(b));
  ok(norm(b.$('changeList')).includes('本次改动 2 处'), '运行时报错前列表显示');
  b.fireError('boom');
  eq(b.txt('frameTitle'), '原型填写有误', '运行时报错：标题');
  eq(norm(b.$('changeList')), '', '运行时报错：#changeList 为空');
});
const MASK_RECTS = {
  导出按钮: { top: 300, left: 50, right: 250, bottom: 340 },
  保存按钮改色: { top: 600, left: 80, right: 180, bottom: 620 },
};
const maskRectOf = (e) => (/^mk-mask-layer$/.test(String(e.className)) ? { top: -500, left: 30, right: 30, bottom: -500, width: 0, height: 0 }
  : /^mk-layer$/.test(String(e.className)) ? { top: 0, left: 0, right: 0, bottom: 0, width: 0, height: 0 }
  : (e.attributes && MASK_RECTS[e.attributes['data-note']] ? boxAt(e.attributes['data-note'], MASK_RECTS[e.attributes['data-note']])(e) : null));
const masksOf = (fr) => fr.created.filter((e) => /(^|\s)mk-mask(\s|$)/.test(String(e.className)) && !e.removed);
const clockOf = (fr) => {
  let now = 0;
  const due = new Map();
  const stamp = () => fr.timers.forEach((t) => { if (!due.has(t)) due.set(t, { at: now + t.ms, ran: false }); });
  const to = (target) => {
    for (;;) {
      stamp();
      const next = [...due.entries()].filter(([t, d]) => !d.ran && !t.cleared && d.at <= target).sort((x, y) => x[1].at - y[1].at)[0];
      if (!next) break;
      now = next[1].at;
      next[1].ran = true;
      next[0].fn();
    }
    now = target;
    stamp();
  };
  const recv = (msg) => { fr.receive(msg); stamp(); };
  return { to, recv };
};
const locateRun = (reducedMotion) => {
  const a = load(chgData());
  settle(a);
  const fr = richFrame(a.srcdoc(), { rectOf: maskRectOf, reducedMotion });
  const calls = [];
  fr.els.forEach((e) => { e.scrollIntoView = (o) => calls.push({ note: e.attributes['data-note'], ...o }); });
  return { a, fr, calls, clock: clockOf(fr) };
};

group('点改动盖遮罩：固定文案与 CSS', () => {
  const css = styleOf(load(chgData()).srcdoc());
  ['rgba(0, 0, 0, .6)', '120ms', '1300ms', '200ms'].forEach((p) => ok(HTML.includes(p), `外壳文本含「${p}」`));
  ['mk-flash', 'rgba(99, 102, 241, .35)'].forEach((p) => ok(!HTML.includes(p), `外壳文本不含「${p}」`));
  const maskRules = rulesOf(css).filter((r) => r.parts.some((x) => /\.mk-mask\b/.test(x)));
  ok(maskRules.some((r) => /pointer-events:\s*none/.test(r.body)), '遮罩或遮罩层写了 pointer-events: none');
  ok(maskRules.some((r) => /position:\s*fixed/.test(r.body)), '.mk-mask 是 position: fixed');
  ok(/animation:[^;}]*120ms/.test(css), '遮罩有 120ms 淡入动画');
  ok(/animation:[^;}]*(1300ms|1\.3s)/.test(css) || /(delay|animation)[^;}]*1300ms/.test(css), '1300ms 起淡出');
  ok(/@media\s*\(prefers-reduced-motion:\s*reduce\)\s*\{[^{}]*\.mk-mask\s*\{[^}]*animation:\s*none/.test(css), '减少动态效果时遮罩 animation: none');
});

group('点改动盖遮罩：位置、不挡鼠标、没有紫色色块', () => {
  const { fr, calls } = locateRun(false);
  fr.receive({ locate: 0 });
  eq(calls.map((c) => [c.note, c.behavior, c.block]), [['导出按钮', 'smooth', 'center']], '平滑滚动并竖直居中');
  const masks = masksOf(fr);
  eq(masks.length, 1, '遮罩层里恰好一个遮罩');
  const m = masks[0];
  ok(m && m.parent && /mk-mask-layer/.test(String(m.parent.className)), '遮罩在 .mk-mask-layer 里');
  eq(m && [parseFloat(m.style.left), parseFloat(m.style.top), parseFloat(m.style.width), parseFloat(m.style.height)], [46, 296, 208, 48], '位置是目标矩形四周各外扩 4px');
  const inlineNone = m && m.style.pointerEvents === 'none';
  const layer = m && m.parent;
  const cssNone = rulesOf(styleOf(load(chgData()).srcdoc())).some((r) => r.parts.some((x) => /\.mk-mask(-layer)?$/.test(x)) && /pointer-events:\s*none/.test(r.body));
  ok(inlineNone || (layer && layer.style.pointerEvents === 'none') || cssNone, '遮罩不挡鼠标');
  eq(fr.created.filter((e) => /99,\s*102,\s*241/.test(JSON.stringify(e.style)) || /mk-flash/.test(String(e.className))).length, 0, '没有紫色半透明色块和 mk-flash');
  eq(fr.errors.length, 0, '框内脚本不报错');
});

group('点改动盖遮罩：时间（不减少动态效果）', () => {
  const { fr, clock } = locateRun(false);
  clock.recv({ locate: 0 });
  eq(masksOf(fr).length, 1, '点击后遮罩存在');
  clock.to(1499);
  eq(masksOf(fr).length, 1, '1499ms 时遮罩还在（淡出 200ms 还没结束）');
  clock.to(1500);
  eq(masksOf(fr).length, 0, '1500ms 后遮罩元素不存在');
});

group('点改动盖遮罩：时间（减少动态效果）', () => {
  const { fr, calls, clock } = locateRun(true);
  clock.recv({ locate: 0 });
  eq(calls.map((c) => c.behavior), ['instant'], '直接跳到目标位置，用 instant');
  eq(masksOf(fr).length, 1, '遮罩直接出现');
  clock.to(1299);
  eq(masksOf(fr).length, 1, '1299ms 时遮罩还在');
  clock.to(1300);
  eq(masksOf(fr).length, 0, '1300ms 遮罩直接消失');
});

group('点改动盖遮罩：遮罩还在时再点另一条', () => {
  const { fr, calls, clock } = locateRun(false);
  clock.recv({ locate: 0 });
  const first = masksOf(fr)[0];
  clock.to(1000);
  clock.recv({ locate: 1 });
  eq(calls.map((c) => c.note), ['导出按钮', '保存按钮改色'], '两次滚动对应两个目标');
  ok(first && first.removed === true, '旧遮罩立即去掉');
  const masks = masksOf(fr);
  eq(masks.length, 1, '遮罩层里仍只有一个遮罩');
  eq(masks[0] && [parseFloat(masks[0].style.left), parseFloat(masks[0].style.top), parseFloat(masks[0].style.width), parseFloat(masks[0].style.height)], [76, 596, 108, 28], '对应第二个目标');
  clock.to(1600);
  eq(masksOf(fr).length, 1, '旧遮罩的计时不会去掉新遮罩（1600ms 时新遮罩还在）');
  clock.to(2499);
  eq(masksOf(fr).length, 1, '从第二次点击起算：2499ms 还在');
  clock.to(2500);
  eq(masksOf(fr).length, 0, '从第二次点击重新计时：2500ms 消失');
});

group('点改动盖遮罩：并排只盖所属方案那一格', () => {
  const a = loadRaw(mkSide(SIDE3));
  a.pick('statePick', 2);
  const cells = cellsOf(a);
  const marks = cells.map((c) => c.win.sent.length);
  entryEl(a, 'A块二').click();
  pump(a, cells);
  const got = cells.map((c, i) => c.win.sent.slice(marks[i]).filter((m) => typeof m.locate === 'number').length);
  eq(got, [1, 0, 0], '只有方案 A 那格的框收到 locate');
  eq(cells.map((c) => masksOf(c.fr).length), [1, 0, 0], '只有方案 A 那格出现遮罩');
  eq(walkAll(a).filter((e) => /mk-mask/.test(String(e.className))).length, 0, '外壳里没有遮罩元素，两格以外和外壳深色底不变暗');
});
group('点改动盖遮罩：遮罩按视口坐标摆放，页面内部滚动或窗口变化时重摆', () => {
  const rects = { 导出按钮: { top: 300, left: 50, right: 250, bottom: 340 } };
  const a = load(chgData());
  settle(a);
  const rectOf = (e) => (e.attributes && rects[e.attributes['data-note']] ? boxAt(e.attributes['data-note'], rects[e.attributes['data-note']])(e) : null) || maskRectOf(e);
  const fr = richFrame(a.srcdoc(), { rectOf });
  fr.receive({ locate: 0 });
  const m = masksOf(fr)[0];
  const pos = () => m && [parseFloat(m.style.left), parseFloat(m.style.top), parseFloat(m.style.width), parseFloat(m.style.height)];
  eq(pos(), [46, 296, 208, 48], '遮罩层有偏移时仍按目标在视口里的位置减 4（不减遮罩层 rect）');
  rects.导出按钮 = { top: 100, left: 60, right: 260, bottom: 150 };
  fr.fire('scroll');
  eq(pos(), [56, 96, 208, 58], '页面内部容器滚动后遮罩跟到新位置');
  rects.导出按钮 = { top: 120, left: 20, right: 120, bottom: 160 };
  fr.fire('resize');
  eq(pos(), [16, 116, 108, 48], '窗口大小变化后遮罩重摆');
  eq(fr.errors.length, 0, '框内脚本不报错');
});

group('点改动盖遮罩：遮罩去掉后不再响应滚动和窗口变化', () => {
  const rects = { 导出按钮: { top: 300, left: 50, right: 250, bottom: 340 }, 保存按钮改色: { top: 600, left: 80, right: 180, bottom: 620 } };
  const rectOf = (e) => (e.attributes && rects[e.attributes['data-note']] ? boxAt(e.attributes['data-note'], rects[e.attributes['data-note']])(e) : null) || maskRectOf(e);
  const setup = () => {
    const a = load(chgData());
    settle(a);
    const fr = richFrame(a.srcdoc(), { rectOf });
    return { fr, clock: clockOf(fr) };
  };
  const total = (fr) => fr.created.filter((e) => /(^|\s)mk-mask(\s|$)/.test(String(e.className))).length;
  const A = setup();
  A.clock.recv({ locate: 0 });
  const m = masksOf(A.fr)[0];
  A.clock.to(1500);
  const n = total(A.fr);
  rects.导出按钮 = { top: 10, left: 10, right: 110, bottom: 60 };
  A.fr.fire('scroll');
  A.fr.fire('resize');
  eq(masksOf(A.fr).length, 0, '1500ms 后滚动、窗口变化不会再出现遮罩');
  eq(total(A.fr), n, '没有新建遮罩元素');
  eq(m && [m.style.left, m.style.top], ['46px', '296px'], '已去掉的遮罩位置不再被改');

  rects.导出按钮 = { top: 300, left: 50, right: 250, bottom: 340 };
  const B = setup();
  B.clock.recv({ locate: 0 });
  const first = masksOf(B.fr)[0];
  B.clock.recv({ locate: 1 });
  const second = masksOf(B.fr)[0];
  rects.导出按钮 = { top: 10, left: 10, right: 110, bottom: 60 };
  rects.保存按钮改色 = { top: 500, left: 90, right: 190, bottom: 530 };
  B.fr.fire('scroll');
  eq(first && [first.style.left, first.style.top], ['46px', '296px'], '再点另一条后旧遮罩不再被重摆');
  eq(second && [parseFloat(second.style.left), parseFloat(second.style.top)], [86, 496], '新遮罩按新目标重摆');
  eq(masksOf(B.fr).length, 1, '仍只有一个遮罩');
});

const MARK_HTML = '<p data-chg="add" data-note="NA">甲</p><p data-chg="mod" data-was="旧" data-note="NB">乙</p>';
const markWData = () => wData([wPage('d', '电脑页', { width: 1280, states: [{ id: 'x', name: '态', html: { a: MARK_HTML, b: MARK_HTML + '<p>乙方案多一段</p>' } }] })]);
const lastScaleAfter = (win, from) => { const m = scaleMsgs(win, from); return m.length ? m[m.length - 1].scale : undefined; };

group('框里页面加载途中缩放变了：单个视图就绪后按最新比例', () => {
  const data = markWData();
  const a = openSingle(1440, null, data);
  const fr = richFrame(a.srcdoc());
  const badges = () => fr.created.filter((e) => ['新增', '修改'].includes(String(e.textContent)));
  const want = scaleOf(openSingle(1000, null, data).$('stage'));
  a.resize(1000);
  const mark = a.sent().length;
  fr.posts.forEach((m) => a.send(m));
  const got = lastScaleAfter(a.$('stage').contentWindow, mark);
  approx(got === undefined ? NaN : got, want, 0.002, '页面报告就绪后外壳把最新比例发给这个框');
  a.sent().slice(mark).forEach((m) => fr.receive(m));
  ok(badges().length === 2 && badges().every((b) => Math.abs(scaleOf(b) - 1 / want) <= 0.02), `角标按最新比例放大，预期约 ${1 / want}，实际 ${badges().map(scaleOf)}`);
});

group('框里页面加载途中缩放变了：并排各格就绪后按最新比例', () => {
  const data = markWData();
  const a = openSide(1440, null, data);
  const cells = a.frames().map((f) => startCell(f));
  const want = scaleOf(openSide(2000, null, data).frames()[0]);
  a.resize(2000);
  cells.forEach((c) => {
    const mark = c.win.sent.length;
    while (c.posted < c.fr.posts.length) a.sendFrom(c.win, c.fr.posts[c.posted++]);
    const got = lastScaleAfter(c.win, mark);
    approx(got === undefined ? NaN : got, want, 0.002, `第 ${cells.indexOf(c) + 1} 格就绪后收到最新比例`);
    c.win.sent.slice(mark).forEach((m) => c.fr.receive(m));
    const bs = c.fr.created.filter((e) => ['新增', '修改'].includes(String(e.textContent)));
    ok(bs.length === 2 && bs.every((b) => Math.abs(scaleOf(b) - 1 / want) <= 0.02), `第 ${cells.indexOf(c) + 1} 格角标按最新比例放大`);
  });
});

group('报错页之后旧页面晚到的改动报告不被接收', () => {
  const lateOf = (fr) => fr.posts.find((m) => Array.isArray(m.changes));
  const clean = (a, label) => {
    eq(norm(a.$('changeList')), '', `${label}：改动列表保持为空`);
    ok(!has(a, '本次改动'), `${label}：没有「本次改动」`);
  };
  const a = load(chgData());
  const old = richFrame(a.srcdoc());
  const late = lateOf(old);
  ok(!!late, '旧框有改动报告');
  a.fireError('boom');
  eq(a.txt('frameTitle'), '原型填写有误', '运行时报错进入报错页');
  a.send(late);
  clean(a, '运行时报错后晚到的报告');
  flip(a);
  clean(a, '再点「标出改动」开关');

  const bad = chgData({ pages: [{ id: 'p1', name: '页', states: [
    { id: 'ok', name: '好', html: CHG_ALL },
    { id: 'bad', name: '坏', html: '<p data-chg="change" data-note="n">x</p>' },
  ] }] });
  const b = load(bad);
  const oldB = richFrame(b.srcdoc());
  const lateB = lateOf(oldB);
  b.pick('statePick', 1);
  const badFrame = richFrame(b.srcdoc());
  const markError = badFrame.posts.find((m) => typeof m.markError === 'string');
  ok(!!markError, '坏状态的框报告了填写有误');
  b.send(markError);
  ok(b.broken(), '进入报错页');
  b.send(lateB);
  clean(b, '框报错后晚到的旧报告');
  flip(b);
  clean(b, '框报错后点「标出改动」开关');
});

group('列表在框里页面就绪前就可点：就绪后补发定位', () => {
  const a = load(chgData());
  const calls = [];
  const fr = richFrame(a.srcdoc(), { rectOf: maskRectOf });
  fr.els.forEach((e) => { e.scrollIntoView = () => calls.push(e.attributes['data-note']); });
  ok(canClick(entryEl(a, '导出按钮')), '框里页面还没报告时小块已可点');
  entryEl(a, '导出按钮').click();
  const mark = a.sent().length;
  fr.posts.forEach((m) => a.send(m));
  const locs = a.sent().slice(mark).filter((m) => typeof m.locate === 'number');
  eq(locs.map((m) => m.locate), [0], '页面就绪后外壳把这次定位发过去');
  locs.forEach((m) => fr.receive(m));
  eq(calls, ['导出按钮'], '页面滚到那处改动');
  eq(masksOf(fr).length, 1, '出遮罩');

  const b = load(chgData());
  const frB = richFrame(b.srcdoc(), { rectOf: maskRectOf });
  const markB = b.sent().length;
  frB.posts.forEach((m) => b.send(m));
  eq(b.sent().slice(markB).filter((m) => typeof m.locate === 'number').length, 0, '没点就不发定位');

  const c = loadRaw(mkSide(SIDE3));
  c.pick('statePick', 2);
  const cells = c.frames().map((f) => startCell(f));
  entryEl(c, 'A块二').click();
  const marks = cells.map((x) => x.win.sent.length);
  cells.forEach((x) => { while (x.posted < x.fr.posts.length) c.sendFrom(x.win, x.fr.posts[x.posted++]); });
  eq(cells.map((x, i) => x.win.sent.slice(marks[i]).filter((m) => typeof m.locate === 'number').length), [1, 0, 0], '并排：只有被点的那一格就绪后收到定位');
});

const insetOfBadge = (p) => {
  const raw = p.badge.style.clipPath || p.badge.style['clip-path'] || '';
  const m = /inset\(\s*(-?[\d.]+)(?:px)?\s+(-?[\d.]+)(?:px)?\s+(-?[\d.]+)(?:px)?\s+(-?[\d.]+)(?:px)?\s*\)/.exec(raw);
  return m ? m.slice(1).map(Number) : null;
};

group('角标在内外两层滚动区里：外层可见范围也算', () => {
  const p = scrollPage({ outer: true, off: 100 });
  ok(!p.invisible(), '元素在两层可见范围里：角标显示');
  p.outerScrollTo(200);
  ok(p.clipped(), '外层滚动把元素滚出外层可见范围（内层仍看得见）：角标收起或被裁掉');
  const below = scrollPage({ outer: true, off: 330 });
  ok(below.clipped(), '元素在外层可见范围下方（内层仍看得见）：角标收起或被裁掉');
  const tip = scrollPage({ outer: true, kind: 'mod', off: 100, outerRight: 600, nodeLeft: 560 });
  (tip.badge.listeners.mouseenter || []).forEach((f) => f({ type: 'mouseenter', target: tip.badge }));
  ok(String(tip.tip.className).split(/\s+/).includes('mk-left'), `提示按内外两层可见范围的交集（右边 600）摆放，右边放不下放左边，实际 ${tip.tip.className}`);
});

group('祖先只在一个方向裁剪：另一个方向不裁', () => {
  const noVertical = (p) => { const i = insetOfBadge(p); return !i || (i[0] <= 0 && i[2] <= 0); };
  const noHorizontal = (p) => { const i = insetOfBadge(p); return !i || (i[1] <= 0 && i[3] <= 0); };
  const below = scrollPage({ ox: 'clip', oy: 'visible', sh: 600, off: 1500 });
  ok(!below.invisible() && noVertical(below), 'overflow-x: clip：元素超出底部，角标照常显示、纵向不裁');
  const right = scrollPage({ ox: 'clip', oy: 'visible', sh: 600, nodeLeft: 850 });
  ok(right.clipped(), 'overflow-x: clip：元素超出右边，角标按右边裁掉');
  const left = scrollPage({ ox: 'clip', oy: 'visible', sh: 600, nodeLeft: 190 });
  const li = insetOfBadge(left);
  ok(li && Math.abs(li[3] - 12) <= 2 && li[0] <= 0 && li[2] <= 0, `overflow-x: clip：角标左半截超出左边（200）只裁左边，实际 ${JSON.stringify(li)}`);
  const sideOut = scrollPage({ ox: 'visible', oy: 'clip', sh: 600, nodeLeft: 850 });
  ok(!sideOut.invisible() && noHorizontal(sideOut), 'overflow-y: clip：元素超出右边，角标照常显示、横向不裁');
  const downOut = scrollPage({ ox: 'visible', oy: 'clip', sh: 600, off: 1500 });
  ok(downOut.clipped(), 'overflow-y: clip：元素超出底部，角标按底边裁掉');
});

group('框里页面的 body 带偏移：遮罩和角标仍对齐元素', () => {
  const run = (shift, label) => {
    const rects = { 导出按钮: { top: 300, left: 50, right: 250, bottom: 340 } };
    const rectOf = (e) => {
      const cls = String(e.className);
      if (cls === 'mk-layer' || cls === 'mk-mask-layer') return { top: shift.y, left: shift.x, right: shift.x, bottom: shift.y, width: 0, height: 0 };
      if (/(^|\s)mk-mask(\s|$)/.test(cls)) {
        const l = (parseFloat(e.style.left) || 0) + shift.x;
        const t = (parseFloat(e.style.top) || 0) + shift.y;
        const w = parseFloat(e.style.width) || 0;
        const h = parseFloat(e.style.height) || 0;
        return { top: t, left: l, right: l + w, bottom: t + h, width: w, height: h };
      }
      if (e.attributes && rects[e.attributes['data-note']]) return boxAt(e.attributes['data-note'], rects[e.attributes['data-note']])(e);
      if (String(e.textContent) === '新增') {
        const l = (parseFloat(e.style.left) || 0) + shift.x;
        const t = (parseFloat(e.style.top) || 0) + shift.y;
        return { top: t, left: l, right: l + 40, bottom: t + 18, width: 40, height: 18 };
      }
      return null;
    };
    const computedOf = (el) => (el.tagName === 'BODY' ? Object.assign({ transform: shift.transform || 'none', willChange: shift.willChange || 'auto', position: 'static', display: 'block' }, shift.css) : {});
    const a = load(chgData());
    settle(a);
    const fr = richFrame(a.srcdoc(), { rectOf, computedOf });
    const badge = fr.created.find((e) => String(e.textContent) === '新增');
    const bl = shift.x + parseFloat(badge.style.left);
    const bt = shift.y + parseFloat(badge.style.top);
    ok(Math.abs(bl - 48) <= 2 && bt + 18 <= 300, `${label}：角标贴在元素左上角外面，实际 (${bl}, ${bt})`);
    fr.receive({ locate: 0 });
    const m = masksOf(fr)[0];
    const got = m && [shift.x + parseFloat(m.style.left), shift.y + parseFloat(m.style.top), parseFloat(m.style.width), parseFloat(m.style.height)];
    eq(got, [46, 296, 208, 48], `${label}：遮罩挖空的位置和目标元素对齐`);
  };
  run({ x: 40, y: 0, transform: 'matrix(1, 0, 0, 1, 40, 0)', willChange: 'auto' }, 'body translateX(40px)');
  run({ x: 0, y: -200, transform: 'none', willChange: 'transform' }, 'body will-change: transform 且页面已滚 200');
  run({ x: 30, y: -150, css: { filter: 'blur(0px)' } }, 'body filter: blur(0)');
  run({ x: 30, y: -150, css: { perspective: '100px' } }, 'body perspective: 100px');
  run({ x: 30, y: -150, css: { contain: 'paint' } }, 'body contain: paint');
});

group('每次滚动重摆角标：先读完再统一写，同一帧多次滚动只摆一次', () => {
  const p = scrollPage({ count: 3, off: 300 });
  const log = [];
  [...p.fr.created, ...p.fr.els, p.scroller].forEach((e) => {
    const g = e.getBoundingClientRect;
    e.getBoundingClientRect = (...args) => { log.push({ k: 'r' }); return g(...args); };
    e.style = new Proxy(e.style, { set(t, key, v) { log.push({ k: 'w', key, el: e }); t[key] = v; return true; } });
  });
  [30, 60, 90].forEach((y) => { p.S.scrollTop = y; p.fr.scrollInside(p.scroller, y); });
  p.fr.flushFrames();
  const firstWrite = log.findIndex((x) => x.k === 'w');
  ok(firstWrite >= 0, '滚动后角标被重新摆放（有样式写入）');
  ok(firstWrite >= 0 && !log.slice(firstWrite).some((x) => x.k === 'r'), '一次摆放里写了样式之后没有再读位置');
  const badges = p.badges();
  eq(badges.length, 3, '三个角标');
  eq(badges.map((b) => log.filter((x) => x.k === 'w' && x.key === 'top' && x.el === b).length), [1, 1, 1], '同一帧里三次滚动，每个角标只摆一次');
  eq(badges.map((b) => Math.round(parseFloat(b.style.top))), [250, 310, 370], '摆放结果按最后一次滚动的位置');
});

group('标记关着加载、打开开关后一次滚到底：角标贴在元素左上角外面', () => {
  const p = scrollPage({ off: 1500, marksOff: true, measureCollapsed: true });
  p.fr.receive({ marks: false });
  p.scrollTo(100);
  p.S.shift = 10;
  p.fr.resize();
  p.fr.flushFrames();
  p.S.shift = 0;
  ok(p.collapsed(), '前提：关着时元素在可见范围外，角标被写成 display:none');
  p.fr.receive({ marks: true });
  p.fr.flushFrames();
  p.scrollTo(1200);
  const nodeTop = p.S.top + p.S.off - 1200;
  const at = p.at();
  ok(at.top + 18 <= nodeTop - 2 + 1, `角标下边在元素上边往上 2px（按真实高度 18 算），元素上边 ${nodeTop}，角标顶 ${at.top}、底 ${at.top + 18}`);
  ok(!p.collapsed(), '元素滚进可见范围后角标显示');
  near2({ left: at.left }, { left: 298 }, '角标左边对齐元素');
});
console.log('RESULT ' + pass + ' ' + fail);
JSEOF

echo "[行为：假 DOM + vm]"
NODE_OUT="$(SHELL_HTML="$SHELL_HTML" node "$JS" 2>&1)" || true
if RESULT_LINE="$(printf '%s\n' "$NODE_OUT" | grep '^RESULT ')"; then
  printf '%s\n' "$NODE_OUT" | grep -v '^RESULT '
  PASS=$((PASS + $(echo "$RESULT_LINE" | awk '{print $2}')))
  FAIL=$((FAIL + $(echo "$RESULT_LINE" | awk '{print $3}')))
else
  printf '%s\n' "$NODE_OUT"
  fail "行为测试脚本异常退出，没有产出结果"
fi

echo
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
