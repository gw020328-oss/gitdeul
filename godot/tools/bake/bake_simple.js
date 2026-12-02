#!/usr/bin/env node
/* 간단한 모형 41개와 냇가 물고기 셋을 화면 없는 Chrome으로 받아 적어 JSON으로 남긴다(G5의 1, 3번).
   웹 판의 코드(game/demo_models/simple_models.js, 여기 src/stream_fish.js)를 고치지 않고 그대로 돌린다.
   glb 로 쓰는 것은 json_to_glb.py 가 한다. 둘을 한 줄로 묶은 것이 bake.sh 다.

     node godot/tools/bake/bake_simple.js [--out=작업폴더] [--only=crane,swan] [--chrome=Chrome 실행 파일]

   - three.js(r187)는 Chrome 이 CDN(cdn.jsdelivr.net)에서 불러온다. 웹 판 데모와 같은 길이라 인터넷이 있어야 한다. 새로 받아 두는 파일은 없다.
   - 같은 코드면 같은 JSON 이 나온다(난수와 시계를 쓰지 않는다). */
const fs = require('fs'), path = require('path'), os = require('os'), http = require('http'), { spawn } = require('child_process');

const HERE = __dirname, ROOT = path.resolve(HERE, '..', '..', '..');
const arg = k => { const a = process.argv.find(x => x.startsWith('--' + k + '=')); return a ? a.slice(k.length + 3) : null; };
const OUT = path.resolve(arg('out') || path.join(ROOT, 'godot', '.godot', 'bake_work'));
const ONLY = arg('only') ? arg('only').split(',') : null;
const CHROME = arg('chrome') || process.env.CHROME || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const THREE_URL = 'https://cdn.jsdelivr.net/npm/three@0.187.0/build/three.module.js';

/* 웹 판 코드(game/demo_models/simple_models.js)는 고치지 않고, 굽을 때만 아래의 글자 바꿈을 건다. 바꾼 것은 README 의 "웹 판과 달라진 것"에 적음.
   find 는 파일에 정확히 한 번 나와야 하고, 아니면 굽기가 멈춘다. */
const PATCHES = [
  // 기러기 둘: 먹을 때 목이 몸과 같은 높이로 곧게 뻗어 부리가 땅에 닿지 않고, 몸이 말려 보였다(G6). 몸을 조금 낮추고 앞을 숙이고, 목의 둘째 마디를 더 꺾어 부리가 땅의 먹이에 닿게 한다
  { find: 'feed: { a1: 1.4, a2: 0.4, hd: 1.3, pitch: 0.3 }, alert: { a1: 0.0, a2: -0.2 }', replace: 'feed: { a1: 1.5, a2: 1.1, hd: 1.3, pitch: 0.4, crouch: 0.3 }, alert: { a1: 0.0, a2: -0.2 }' },
  { find: 'feed: { a1: 1.5, a2: 0.4, hd: 1.3, pitch: 0.3 }, alert: { a1: 0.0, a2: -0.2 }', replace: 'feed: { a1: 1.5, a2: 1.1, hd: 1.3, pitch: 0.4, crouch: 0.3 }, alert: { a1: 0.0, a2: -0.2 }' },
  // 큰고니(간단한 모형): 먹을 때 목이 앞으로 곧게 뻗어 몸과 겹쳐 흰 덩어리로만 보였다. 목이 앞으로 내려가 물에 부리가 닿게
  { find: 'feed: { a1: 1.1, a2: 0.7, hd: 1.4, pitch: 0.3, crouch: 0.1 }, alert: { a1: 0.2, a2: -0.4 }', replace: 'feed: { a1: 1.3, a2: 1.9, hd: 1.4, pitch: 0.3, crouch: 0.1 }, alert: { a1: 0.2, a2: -0.4 }' }
];
function simpleModelsSource() {
  let t = fs.readFileSync(path.join(ROOT, 'game', 'demo_models', 'simple_models.js'), 'utf8');
  for (const p of PATCHES) {
    const n = t.split(p.find).length - 1;
    if (n !== 1) throw new Error('글자 바꿈이 맞지 않는다(' + n + '번 나옴): ' + p.find.slice(0, 60));
    t = t.replace(p.find, () => p.replace);
  }
  return t;
}
const FILES = {
  '/simple_models.js': null,
  '/stream_fish.js': path.join(HERE, 'src', 'stream_fish.js'),
  '/bake_page.js': path.join(HERE, 'bake_page.js')
};
const PAGE = `<!doctype html><meta charset="utf-8"><body><script type="module">
import * as THREE from '${THREE_URL}';
window.THREE = THREE; window.GD = { vis: { WL: 0 }, w3: null };
for (const f of ['simple_models.js', 'stream_fish.js', 'bake_page.js']) await new Promise((res, rej) => { const s = document.createElement('script'); s.src = f; s.onload = res; s.onerror = () => rej(new Error(f)); document.head.appendChild(s); });
window.__ready = true;
</script>`;

function serve() {
  return new Promise(res => {
    const s = http.createServer((q, r) => {
      if (q.url === '/' || q.url.startsWith('/?')) { r.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }); return r.end(PAGE); }
      const f = FILES[q.url.split('?')[0]];
      if (q.url.split('?')[0] === '/simple_models.js') { r.writeHead(200, { 'content-type': 'text/javascript; charset=utf-8' }); return r.end(simpleModelsSource()); }
      if (f) { r.writeHead(200, { 'content-type': 'text/javascript; charset=utf-8' }); return r.end(fs.readFileSync(f)); }
      r.writeHead(404); r.end();
    });
    s.listen(0, '127.0.0.1', () => res(s));
  });
}
function launch() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'gd-bake-'));
  const proc = spawn(CHROME, ['--headless=new', '--remote-debugging-port=0', '--user-data-dir=' + dir, '--no-first-run', '--no-default-browser-check', '--mute-audio', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
  return new Promise((res, rej) => {
    let buf = ''; const to = setTimeout(() => rej(new Error('Chrome 이 뜨지 않는다')), 20000);
    proc.stderr.on('data', d => { buf += d; const m = buf.match(/DevTools listening on (ws:\/\/\S+)/); if (m) { clearTimeout(to); res({ proc, ws: m[1], dir }); } });
    proc.on('exit', c => rej(new Error('Chrome 이 끝났다 ' + c)));
  });
}
function cdp(wsUrl) {
  return new Promise((res, rej) => {
    const ws = new WebSocket(wsUrl), wait = {}; let id = 0;
    ws.onerror = () => rej(new Error('CDP 연결 실패'));
    ws.onmessage = ev => { const m = JSON.parse(ev.data); if (m.id && wait[m.id]) { const w = wait[m.id]; delete wait[m.id]; m.error ? w.rej(new Error(m.error.message)) : w.res(m.result); } };
    ws.onopen = () => res({ send: (method, params, sessionId) => new Promise((r, j) => { const i = ++id; wait[i] = { res: r, rej: j }; ws.send(JSON.stringify({ id: i, method, params: params || {}, sessionId })); }), close: () => ws.close() });
  });
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const srv = await serve(), port = srv.address().port, ch = await launch(), c = await cdp(ch.ws);
  try {
    const { targetId } = await c.send('Target.createTarget', { url: 'about:blank' });
    const { sessionId: S } = await c.send('Target.attachToTarget', { targetId, flatten: true });
    const logs = [];
    await c.send('Page.enable', {}, S); await c.send('Runtime.enable', {}, S);
    const ev = async (expr, aw) => { const r = await c.send('Runtime.evaluate', { expression: expr, awaitPromise: !!aw, returnByValue: true }, S); if (r.exceptionDetails) throw new Error(((r.exceptionDetails.exception || {}).description || r.exceptionDetails.text) + '\n  ' + expr.slice(0, 160)); return r.result.value; };
    await c.send('Page.navigate', { url: 'http://127.0.0.1:' + port + '/' }, S);
    let ok = false;
    for (let i = 0; i < 150 && !ok; i++) { await new Promise(r => setTimeout(r, 200)); ok = await ev('window.__ready === true').catch(() => false); }
    if (!ok) throw new Error('페이지가 준비되지 않았다. 인터넷(three.js CDN)을 확인한다');

    if (arg('debug')) {      // 점검용: --debug=crane:move  닮은 창을 고른 까닭(T 마다의 가장 작은 어긋남)
      const [did, dmode] = arg('debug').split(':'); const r = await ev(`__bake.debugWindow(${JSON.stringify(did)}, ${JSON.stringify(dmode)})`);
      console.log(r.map(x => x[0] + 's ' + x[1]).join('\n')); return;
    }
    const ids = await ev('__bake.ids()'), fishIds = await ev('__bake.fishIds()');
    const want = id => !ONLY || ONLY.includes(id);
    const FISH_NEW = new Set(fishIds);            // 새 물고기 모형이 있는 종은 간단한 모형을 굽지 않는다(stream_fish.js 가 대신함)
    const jobs = [];
    for (const id of ids) {
      if (FISH_NEW.has(id) || !want(id)) continue;
      const plant = await ev(`__bake.isPlant(${JSON.stringify(id)})`);
      for (const st of plant ? [1, 2, 3] : [0]) jobs.push({ kind: 'simple', id, st });
    }
    for (const id of fishIds) if (want(id)) { jobs.push({ kind: 'fish', id, opts: {} }); if (id === 'pirami') jobs.push({ kind: 'fish', id, opts: { nuptial: true }, suffix: '_nuptial' }); }

    const t0 = Date.now();
    for (const j of jobs) {
      const name = j.kind === 'fish' ? 'fish_' + j.id + (j.suffix || '') : 'simple_' + j.id + (j.st ? '_s' + j.st : '');
      const expr = j.kind === 'fish' ? `__bake.fish(${JSON.stringify(j.id)}, ${JSON.stringify(j.opts)})` : `__bake.simple(${JSON.stringify(j.id)}, ${j.st})`;
      const t = Date.now();
      const data = await ev(expr);
      data.name = name;
      fs.writeFileSync(path.join(OUT, name + '.json'), JSON.stringify(data));
      process.stdout.write(`${name} ${((Date.now() - t) / 1000).toFixed(1)}s\n`);
    }
    console.log(`받아 적음: ${jobs.length}개, ${((Date.now() - t0) / 1000).toFixed(0)}초 -> ${OUT}`);
  } finally {
    c.close(); ch.proc.kill(); srv.close();
    try { fs.rmSync(ch.dir, { recursive: true, force: true }); } catch (e) { }
  }
})().catch(e => { console.error('실패:', e.message); process.exit(1); });
