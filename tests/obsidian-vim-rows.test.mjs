#!/usr/bin/env node
// Drives the real Obsidian over the DevTools Protocol and checks that Vim motions and
// selections follow wrapped rows. Launches Obsidian, tests, quits it, then does it all again
// to prove the setup survives a restart. Quit Obsidian first. Needs Node 22+, nothing else.
//
//   node obsidian-vim-rows.test.mjs
//
// Env: OBSIDIAN_ARGS  extra launch arguments (e.g. an isolated --user-data-dir)
//      PORT           debugging port (default 9222)
//      RUNS           launches (default 2)
//      YANK=1         also yank a row and read the system clipboard (overwrites it)
//      VERBOSE=1      list passing checks too
import { spawn } from 'node:child_process';

const PORT = process.env.PORT ?? 9222, NOTE = 'zz-vim-rows-test.md';
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const until = async (fn, what, ms = 30000) => {
  for (const end = Date.now() + ms; Date.now() < end; await sleep(50)) { try { const v = await fn(); if (v) return v; } catch {} }
  throw new Error(`timed out waiting for ${what}`);
};

async function connect() {
  const targets = async () => (await fetch(`http://127.0.0.1:${PORT}/json`)).json();
  const page = await until(async () => (await targets()).find((t) => t.type === 'page' && t.url.startsWith('app://obsidian.md')), 'the Obsidian window');
  const ws = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((ok, no) => { ws.onopen = ok; ws.onerror = no; });
  const pending = new Map(), logs = [];
  let id = 0;
  ws.onmessage = ({ data }) => {
    const m = JSON.parse(data);
    if (m.id) { const p = pending.get(m.id); pending.delete(m.id); m.error ? p.no(new Error(m.error.message)) : p.ok(m.result); }
    if (m.method === 'Runtime.consoleAPICalled') logs.push({ type: m.params.type, text: m.params.args.map((a) => a.value ?? a.description ?? '').join(' ') });
    if (m.method === 'Runtime.exceptionThrown') logs.push({ type: 'exception', text: m.params.exceptionDetails.exception?.description ?? m.params.exceptionDetails.text });
  };
  const send = (method, params = {}) => new Promise((ok, no) => { pending.set(++id, { ok, no }); ws.send(JSON.stringify({ id, method, params })); });
  await send('Runtime.enable'); // also replays messages logged before we attached
  await send('Emulation.setFocusEmulationEnabled', { enabled: true });
  const ev = async (fn, ...args) => {
    const r = await send('Runtime.evaluate', { expression: `(${fn})(...${JSON.stringify(args)})`, awaitPromise: true, returnByValue: true });
    if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text);
    return r.result.value;
  };
  const CODES = { Escape: 27, Enter: 13, F9: 120 }, PUNCT = { 0: ['Digit0', 48], $: ['Digit4', 52], '^': ['Digit6', 54], '/': ['Slash', 191] };
  const key = async (k) => {
    const named = k in CODES;
    const e = { key: k, code: named ? k : PUNCT[k]?.[0] ?? 'Key' + k.toUpperCase(), windowsVirtualKeyCode: CODES[k] ?? PUNCT[k]?.[1] ?? k.toUpperCase().charCodeAt(0), modifiers: !named && /[A-Z$^]/.test(k) ? 8 : 0 };
    await send('Input.dispatchKeyEvent', { type: named ? 'rawKeyDown' : 'keyDown', ...(named ? {} : { text: k }), ...e });
    await send('Input.dispatchKeyEvent', { type: 'keyUp', ...e });
  };
  return { send, ev, key, logs };
}

// Runs inside Obsidian. Rows come from the on-screen position of every character.
const installHelpers = () => {
  const editor = app.workspace.activeEditor.editor, view = editor.cm, vim = () => view.cm.state.vim;
  window.rowTest = {
    rows() {
      const rows = [];
      for (let n = 1; n <= view.state.doc.lines; n++) {
        const line = view.state.doc.line(n);
        let row = null;
        for (let p = line.from; p < line.to; p++) {
          const c = view.coordsAtPos(p, 1);
          if (!c) throw new Error(`offset ${p} is not on screen`);
          if (!row || c.top > row.bottom - 2) rows.push(row = { line: n, lineFrom: line.from, lineTo: line.to, from: p, bottom: c.bottom });
          row.to = p + 1;
        }
        if (!row) rows.push({ line: n, lineFrom: line.from, lineTo: line.to, from: line.from, to: line.from });
      }
      return rows.map((r) => ({ ...r, indent: Math.max(0, view.state.sliceDoc(r.from, r.to).search(/\S/)) }));
    },
    put(pos, keepMotion) { view.focus(); editor.setCursor(editor.offsetToPos(pos)); if (!keepMotion) vim().lastMotion = null; },
    state() {
      const s = view.state.selection.main, v = vim();
      return { head: s.head, sel: [editor.posToOffset(editor.getCursor('from')), editor.posToOffset(editor.getCursor('to'))], x: view.coordsAtPos(s.head, 1)?.left,
        mode: v.insertMode ? 'insert' : !v.visualMode ? 'normal' : v.visualLine ? 'linewise' : v.visualBlock ? 'block' : 'charwise' };
    },
    highlighting: () => view.dom.querySelectorAll('.obsidian-search-match-highlight').length > 0,
  };
};

const lorem = 'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. ' +
  'Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat. Duis aute irure dolor in ' +
  'reprehenderit in voluptate velit esse cillum dolore eu fugiat nulla pariatur. Excepteur sint occaecat cupidatat non proident.';
// Long first line, blank line, wrapped nested list item, long last line with no trailing newline.
const TEXT = `${lorem}\n\n- item\n\t- ${lorem}\n\n${lorem}`;

async function suite(c, check) {
  const rows = await c.ev(() => rowTest.rows());
  const press = async (...keys) => { for (const k of keys) await c.key(k); return c.ev(() => rowTest.state()); };
  const at = async (pos, ...keys) => { await press('Escape', 'Escape'); await c.ev((p) => rowTest.put(p), pos); return press(...keys); };
  const rowOf = (pos) => rows.findIndex((r) => pos >= r.from && (pos < r.to || r.from === r.to && pos === r.from));
  const eq = (name, got, want) => check(name, JSON.stringify(got) === JSON.stringify(want), `got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`);

  check('the note has paragraphs of 3 or more rows', rows.some((r, i) => rows[i + 2]?.line === r.line));
  for (const line of new Set(rows.map((r) => r.line))) {
    const mine = rows.flatMap((r, i) => r.line === line && r.to > r.from ? [i] : []);
    if (mine.length < 3) continue;
    for (const i of [mine[0], mine[1], mine.at(-2), mine.at(-1)].filter((v, k, a) => a.indexOf(v) === k)) {
      const r = rows[i], next = rows[i + 1], full = [r.from, r.to];
      for (const [where, pos] of [['first', r.from + r.indent], ['middle', (r.from + r.to) >> 1], ['last', r.to - 1]]) {
        const t = `line ${line} row ${i - mine[0] + 1}/${mine.length} from ${where} char: `;
        const start = await at(pos);
        if (i > 0) eq(`1 ${t}k moves up one row`, rowOf((await at(pos, 'k')).head), i - 1);
        const down = await at(pos, 'j');
        eq(`1 ${t}j moves down one row`, rowOf(down.head), next ? i + 1 : i);
        if (next?.line === line) check(`1 ${t}j keeps the column`, Math.abs(down.x - start.x) < 15 || down.head === next.to - 1 || down.head <= next.from + next.indent, `x ${start.x} became ${down.x}`);
        eq(`2 ${t}0`, (await at(pos, '0')).head, r.from);
        eq(`2 ${t}0 0`, (await at(pos, '0', '0')).head, r.from);
        eq(`2 ${t}^`, (await at(pos, '^')).head, r.from + r.indent);
        eq(`2 ${t}$`, (await at(pos, '$')).head, r.to - 1);
        eq(`2 ${t}$ $`, (await at(pos, '$', '$')).head, r.to - 1);
        const V = await at(pos, 'V');
        eq(`3 ${t}V selects the row`, [V.sel, V.mode], [full, 'charwise']);
        eq(`3 ${t}$ V selects the row`, (await at(pos, '$', 'V')).sel, full);
        eq(`3 ${t}0 V selects the row`, (await at(pos, '0', 'V')).sel, full);
        eq(`3 ${t}V $ stays on the row`, (await at(pos, 'V', '$')).sel, full);
        if (next?.line === line) {
          eq(`4 ${t}V j adds one row`, (await at(pos, 'V', 'j')).sel, [r.from, next.to]);
          eq(`4 ${t}V j k shrinks back`, (await press('k')).sel, full);
          eq(`1 ${t}$ j goes to the next row's end`, (await at(pos, '$', 'j')).head, next.to - 1);
        }
        if (rows[i + 2]?.line === line) {
          eq(`4 ${t}V j j adds two rows`, (await at(pos, 'V', 'j', 'j')).sel, [r.from, rows[i + 2].to]);
          eq(`4 ${t}V j j k shrinks by one`, (await press('k')).sel, [r.from, next.to]);
        }
        const gV = await at(pos, 'g', 'V');
        eq(`5 ${t}gV selects the logical line`, [gV.sel, gV.mode], [[r.lineFrom, r.lineTo], 'linewise']);
        const v = await at(pos, 'v');
        eq(`6 ${t}v selects one character`, [v.sel, v.mode], [[pos, pos + 1], 'charwise']);
        if (pos + 2 < r.to) eq(`6 ${t}v l l adds two characters`, (await at(pos, 'v', 'l', 'l')).sel, [pos, pos + 3]);
        if (next?.line === line) {
          eq(`6 ${t}v j extends to where j lands`, (await at(pos, 'v', 'j')).sel, [pos, down.head + 1]);
          if (down.head < next.to - 1 && pos < r.to - 1 && pos > r.from + r.indent) eq(`6 ${t}v j k returns`, (await press('k')).sel, [pos, pos + 1]);
        }
      }
    }
  }

  // In gV, j and k move by whole logical lines, also when those lines wrap.
  const lines = [...new Map(rows.map((r) => [r.line, [r.lineFrom, r.lineTo]])).values()], n = lines.length - 1;
  const span = (a, b) => [lines[a][0], lines[b][1]];
  for (const [from, keys, want] of [[0, 'Vj', span(0, 1)], [0, 'Vjjj', span(0, 3)], [0, 'Vjjjk', span(0, 2)], [0, 'Vjjjkkk', span(0, 0)],
    [n, 'Vk', span(n - 1, n)], [n, 'Vkk', span(n - 2, n)], [n, 'Vkkj', span(n - 1, n)], [n, 'Vkkjj', span(n, n)]]) {
    for (const pos of [lines[from][0], (lines[from][0] + lines[from][1]) >> 1]) eq(`5 g${keys} from line ${from + 1} offset ${pos}`, (await at(pos, 'g', ...keys)).sel, want);
  }

  // Clicking elsewhere after $ must not leave j stuck to row ends.
  const mid = (rows[1].from + rows[1].to) >> 1;
  await at(rows[0].from, '$');
  await c.ev((p) => rowTest.put(p, true), mid);
  const before = await press(), after = await press('j');
  check('1 $ then a click then j keeps the clicked column', rowOf(after.head) === 2 && Math.abs(after.x - before.x) < 15, JSON.stringify({ before, after }));

  // Existing settings.
  await at(rows[0].from, '/', ...'dolor', 'Enter');
  check('F9: search highlights first', await until(() => c.ev(() => rowTest.highlighting()), 'highlights', 2000).catch(() => false));
  await press('F9');
  check('F9: clears the highlight', await until(async () => !await c.ev(() => rowTest.highlighting()), 'no highlights', 2000).catch(() => false));
  check('clipboard=unnamed is active', await c.ev(() => app.plugins.plugins['obsidian-vimrc-support'].yankToSystemClipboard));
  if (process.env.YANK) {
    await at(mid, 'V', 'y');
    await sleep(200);
    eq('clipboard: V y copies the row', await c.ev(() => require('electron').clipboard.readText()), TEXT.slice(rows[1].from, rows[1].to));
  }
  await press('Escape', 'Escape');
  eq('note text is untouched', await c.ev(() => app.workspace.activeEditor.editor.getValue()), TEXT);
}

async function run(n) {
  const app_ = spawn('obsidian', [`--remote-debugging-port=${PORT}`, ...(process.env.OBSIDIAN_ARGS ?? '').split(' ').filter(Boolean)], { stdio: 'ignore' });
  const exited = new Promise((r) => app_.on('exit', r));
  const c = await Promise.race([connect(), exited.then(() => { throw new Error('Obsidian exited at once. Is it already running? Quit it first.'); })]);
  const results = [];
  const check = (name, ok, detail = '') => { results.push(ok); if (!ok || process.env.VERBOSE) console.log(`  ${ok ? 'ok  ' : 'FAIL'} ${name}${ok ? '' : `: ${detail}`}`); };
  try {
    await until(() => c.ev(() => !!window.app?.workspace?.layoutReady), 'the workspace');
    if (await c.ev(() => !!app.workspace.activeEditor?.editor)) { // a note was restored: a plain restart must be enough
      check('loads at startup without opening anything', await until(() => c.logs.some((l) => l.text === 'vim-rows loaded'), 'vim-rows', 5000).catch(() => false));
    }
    await c.ev(async (path, text) => {
      const old = app.vault.getAbstractFileByPath(path);
      if (old) await app.vault.delete(old); // left over from an interrupted run
      const leaf = app.workspace.getLeaf('tab');
      await leaf.openFile(await app.vault.create(path, text), { state: { mode: 'source', source: false } });
      window.rowTestLeaf = leaf;
    }, NOTE, TEXT);
    await until(() => c.ev(() => window.CodeMirrorAdapter.Vim.loadedVimrc === true), 'the vimrc to load', 5000).then(() => check('vimrc is loaded', true), (e) => check('vimrc is loaded', false, e.message));
    await until(() => c.logs.some((l) => l.text === 'vim-rows loaded'), 'vim-rows', 3000).then(() => check('.obsidian.vim-rows.js is loaded', true), (e) => check('.obsidian.vim-rows.js is loaded', false, e.message));
    await c.ev(installHelpers);
    await sleep(500); // let the new tab finish laying out
    await suite(c, check);
    const bad = c.logs.filter((l) => l.type === 'exception' || /error loading vimrc|JS commands are turned off|cannot read file|invalid mapping|not an editor command/i.test(l.text));
    check('dev console has no vimrc errors or exceptions', !bad.length, JSON.stringify(bad));
  } finally {
    await c.ev(async (path) => {
      window.rowTestLeaf?.detach();
      const f = app.vault.getAbstractFileByPath(path);
      if (f) await app.vault.delete(f);
    }, NOTE).catch((e) => console.log(`  could not remove ${NOTE}: ${e.message}`));
    await sleep(2500); // Obsidian saves its workspace layout on a delay
    c.send('Browser.close').catch(() => {});
    await Promise.race([exited, sleep(10000).then(() => { throw new Error('Obsidian did not quit'); })]);
  }
  const failed = results.filter((ok) => !ok).length;
  console.log(`launch ${n}: ${results.length - failed} passed, ${failed} failed`);
  return failed;
}

let failed = 0;
for (let n = 1; n <= (process.env.RUNS ?? 2); n++) failed += await run(n);
process.exit(failed ? 1 : 0);
