/* 예산 계획기의 기준 값 (core/planner.gd 의 금본).
     node godot/tools/golden/ref_plan.js <py_plans.json>    -> godot/tests/fixtures/core/plans.json
   <py_plans.json> 은 model/experiments/plan_budget/out/py_plans.json(파이썬 기준 구현 plan.py 가 판 100곳에서 낸 1,264건).
   여기의 계획기는 그 폴더의 JS 시제품 05_plan.js 와 같은 셈(model/connect/field_model.js 를 읽기만 함)에
   못 찾은 이유와 후보 상한(max_try)을 더한 것. 먼저 1,264건 모두가 파이썬과 같은 상태인지 보고, 고루 뽑은 일부를 시험 자료로 적는다.
   판은 model/results/site_boards.json. */
const fs = require('fs'), path = require('path');
const REPO = path.join(__dirname, '..', '..', '..'), MODEL = path.join(REPO, 'model');
globalThis.GD_FIELD_MODEL = JSON.parse(fs.readFileSync(path.join(MODEL, 'export', 'student_field.json'), 'utf8'));
require(path.join(MODEL, 'connect', 'field_model.js')); const FM = globalThis.GD_FM, M = globalThis.GD_FIELD_MODEL;
const B = JSON.parse(fs.readFileSync(path.join(MODEL, 'results', 'site_boards.json'), 'utf8'));
const py = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const ids = Object.keys(M.species), lv = s => s >= 0.7 ? 2 : s >= 0.4 ? 1 : 0;
const W = [1, 64, 4096, 262144, 16777216, 1073741824];
const key = s => s[0] * W[0] + s[1] * W[1] + s[2] * W[2] + s[3] * W[3] + s[4] * W[4] + s[5] * W[5];
const MOVES = []; for (let s = 0; s < 6; s++) for (let t = 0; t < 5; t++) if (s !== t) MOVES.push([s, t]);
function reach(s0, kmax) {
  const S = [s0], d = [0], seen = new Set([key(s0)]); let fr = [s0];
  for (let j = 1; j <= kmax; j++) {
    const nw = new Map();
    for (const s of fr) for (const [a, t] of MOVES) if (s[a] > 0) { const x = s.slice(); x[a]--; x[t]++; const k = key(x); if (!seen.has(k) && !nw.has(k)) nw.set(k, x); }
    const ks = [...nw.keys()].sort((p, q) => p - q); fr = ks.map(k => nw.get(k)); for (const k of ks) seen.add(k);
    for (const x of fr) { S.push(x); d.push(j); }
  }
  return { S, d };
}
const toN = (s, b) => ({ paddy: s[0], grass: s[1], wood: s[2], water: s[3], marsh: s[4], greenhouse: s[5], house: b.house, reedbed: 0, '@watergate': 0 });
// 05_plan.js 의 plan 에 못 찾은 이유(already_high, out_of_range, no_gain, no_valid)와 후보 상한을 더함
function plan(b, id, k, maxTry) {
  const s0 = [b.paddy, b.grass, b.wood, b.water, b.marsh, b.greenhouse];
  const n0 = toN(s0, b), sc0 = {}, r0 = {}; for (const o of ids) { sc0[o] = FM.score(o, n0); r0[o] = FM.ratio(o, n0); }
  if (lv(sc0[id]) === 2) return { reason: 'already_high' };
  if (r0[id] > 3) return { reason: 'out_of_range' };
  const { S, d } = reach(s0, k); const N = S.length;
  const sc = new Float64Array(N), ns = S.map(s => toN(s, b)); for (let j = 0; j < N; j++) sc[j] = FM.score(id, ns[j]);
  const order = Array.from({ length: N }, (_, j) => j).sort((p, q) => (sc[q] - sc[p]) || (d[p] - d[q]) || (p - q));
  let tries = 0;
  for (const j of order) {
    if (sc[j] <= sc0[id] + 1e-9) return { reason: tries ? 'no_valid' : 'no_gain', tries };
    tries++; if (maxTry && tries > maxTry) return { reason: 'no_valid', tries, capped: true };
    if (FM.ratio(id, ns[j]) > 1) continue;
    let bad = false;
    for (const o of ids) {
      if (o === id || r0[o] > 3) continue;
      const so = FM.score(o, ns[j]); if (lv(so) < lv(sc0[o]) && so < sc0[o] + 1e-9) { if (FM.ratio(o, ns[j]) <= 3) { bad = true; break; } }
    }
    if (!bad) return { s: S[j], obj: sc[j], d: d[j], tries, up: lv(sc[j]) > lv(sc0[id]) };
  }
  return { reason: tries ? 'no_valid' : 'no_gain', tries };
}
// 1. 1,264건 모두 파이썬과 같은가
let same = 0; const all = [];
for (const p of py) {
  const q = plan(B[p.b], p.id, p.k, 0); const qs = q.s ? q.s.join() : null, ps = p.s ? p.s.join() : null;
  if (qs === ps) same++; all.push({ p, q });
}
console.log('파이썬 기준과 같은 상태:', same, '/', py.length);
if (same !== py.length) process.exit(1);
// 2. 고루 뽑기: 예산(3, 5) x 찾음/못 찾음 x 이유 마다, 판 번호와 종의 차례로 늘어놓고 같은 간격으로
const groups = {};
for (const a of all) { const g = a.p.k + '|' + (a.q.s ? 'found' : a.q.reason); (groups[g] = groups[g] || []).push(a); }
const PER = 24, cases = [];
for (const g of Object.keys(groups).sort()) {
  const arr = groups[g], step = Math.max(1, Math.floor(arr.length / PER));
  for (let i = 0; i < arr.length && cases.filter(c => c.group === g).length < PER; i += step) cases.push({ group: g, ...arr[i] });
}
// 3. 시작이 범위 밖이거나 이미 높음인 것: 파이썬 자료에 없는 판(4곳마다 하나의 사이)에서 몇 건
const extra = []; const seenR = {};
for (let b = 1; b < B.length && extra.length < 12; b += 4) for (const id of ids) {
  const q = plan(B[b], id, 3, 0); if (!q.reason || (q.reason !== 'out_of_range' && q.reason !== 'already_high')) continue;
  if ((seenR[q.reason] = (seenR[q.reason] || 0) + 1) > 6) continue; extra.push({ group: 'start|' + q.reason, p: { b, id, k: 3, s: null }, q });
}
const out = [...cases, ...extra].map(c => {
  const cap = plan(B[c.p.b], c.p.id, c.p.k, 100);
  return { group: c.group, b: c.p.b, board: B[c.p.b], id: c.p.id, k: c.p.k, py_s: c.p.s,
    s: c.q.s || null, d: c.q.s ? c.q.d : null, up: c.q.s ? c.q.up : null, reason: c.q.reason || '', tries: c.q.tries || 0,
    cap100: { s: cap.s || null, reason: cap.reason || '', capped: !!cap.capped } };
});
const cnt = {}; out.forEach(o => { cnt[o.group] = (cnt[o.group] || 0) + 1; });
fs.writeFileSync(path.join(REPO, 'godot', 'tests', 'fixtures', 'core', 'plans.json'), JSON.stringify({ from: 'model/experiments/plan_budget/out/py_plans.json', groups: cnt, cases: out }) + '\n');
console.log('썼음 plans.json:', out.length, '건', JSON.stringify(cnt));
console.log('상한 100에서 답이 바뀐 건(뽑은 것 가운데):', out.filter(o => JSON.stringify(o.cap100.s) !== JSON.stringify(o.s)).length);
