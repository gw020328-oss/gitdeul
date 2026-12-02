/* 금본 비교의 웹 판 쪽: 날마다의 상태를 한 줄씩 적는다 (설계 4장, 끝 기준 2).
     node godot/tools/golden/dump_web.js --out=<폴더> [--zones=field,stream] [--policies=diligent,light,idle] [--seeds=0-9] [--days=84]
     node godot/tools/golden/dump_web.js --sha=<파일> ...   줄 대신 줄마다의 sha256 만 (시험 tests/test_core_golden.gd 의 기준 값)
   고도 쪽은 tools/golden/dump.gd. 둘의 출력을 tools/golden/diff.py 로 견준다.
   모의 속 사람은 균형 모의(game/demo/tools/balance_sim.js)의 run 과 같다. 다만 84일을 다 돌고(깃들어도 멈추지 않음),
   날마다 저녁의 결산과 다음 아침의 상태를 적는다.
   한 줄: { z, p, s, d, r, st, S, sc, ex }
     r   다음 아침의 답(morning, yearEnd)
     st  그날 저녁의 결산(SIM.settlement)
     S   다음 아침의 상태 전체(GD.S, 저장되는 것과 같은 JSON)
     sc  그 구역의 종마다 [오는가 점수, 머무는가 점수](64비트 16진수), 모른다는 판단
     ex  그 구역의 종마다 AI 패널의 설명(RL.explain)
   웹 판은 읽기만 한다. */
const fs = require('fs'), path = require('path');
const { load, bits } = require('./web.js');

const args = {}; process.argv.slice(2).forEach(a => { const m = a.match(/^--([a-z]+)=(.*)$/); if (m) args[m[1]] = m[2]; });
const range = s => { const [a, b] = s.split('-').map(Number); const o = []; for (let i = a; i <= (b === undefined ? a : b); i++) o.push(i); return o; };
const ZONES = (args.zones || 'field,stream,forest,coast').split(','), POL = (args.policies || 'diligent,light,idle').split(',');
const SEEDS = args.seeds ? args.seeds.split(',').flatMap(range) : range('0-9'), DAYS = +(args.days || 84), OUT = args.out, SHA = args.sha;
if (!OUT && !SHA) { console.error('--out=<폴더> 나 --sha=<파일> 이 있어야 함'); process.exit(2); }
if (OUT) fs.mkdirSync(OUT, { recursive: true });
const shaOf = s => require('crypto').createHash('sha256').update(s).digest('hex'), shas = {};

const ctx = load(), GD = ctx.GD, CFG = GD.CFG, SIM = GD.sim, RL = GD.rules;
GD.state.save = GD.state.saveNow = () => true;

function run(zid, policy, seed, maxDays, onDay) {
  const h0 = GD.util.hashStr; GD.util.hashStr = s => h0(s + '#' + seed);
  GD.state.reset(); const S = GD.S; S.started = true; if (S.tut) S.tut.done = true;
  GD.ZONES.forEach(z => { if (S.z[z.id]) S.z[z.id].open = z.id === zid; }); S.zone = zid;
  const z = GD.zone(zid), Z = S.z[zid], hard = z.species.filter(s => s.tier === 'hard').map(s => s.id);
  SIM.startDay();
  for (let d = 1; d <= maxDays; d++) {
    if (Z.guest && Z.guest.state === 'waiting') SIM.answerGuest(zid, false);
    if (Z.intruder) SIM.fixIntruder(zid);
    Z.trash.forEach((t, i) => SIM.pickTrash(zid, i));
    Z.traces.forEach((t, i) => SIM.findTrace(zid, i));
    for (const ph of CFG.phases) {
      S.clock = SIM.phaseStart(ph.id) + 1;
      for (const id of Object.keys(Z.here)) { if (SIM.canRecord(zid, id)) SIM.record(id); else if (SIM.visible(zid, id)) SIM.watched(id); }
    }
    if (policy !== 'idle' && (policy === 'diligent' || d % 2 === 1)) {
      const cap = policy === 'diligent' ? 6 : 3;
      for (let c = 0; c < cap; c++) {
        const n0 = RL.counts(zid), tg = hard.filter(id => !RL.silent(id));
        const val = n => Math.max(...tg.map(id => RL.score(id, n) + .6 * RL.stayScore(id, n, zid)), 0);
        let best = null; const base = val(n0), seen = {};
        for (const key of Object.keys(Z.tiles)) {
          const cur = Z.tiles[key];
          for (const t of z.paintTiles) {
            if (t.id === cur || seen[cur + '>' + t.id]) continue; seen[cur + '>' + t.id] = 1;
            if (z.tile[cur].fixed || SIM.tileCost(zid, t.id) > S.money) continue;
            const n = Object.assign({}, n0); n[cur]--; n[t.id] = (n[t.id] || 0) + 1;
            const g = val(n) - base; if (g > 1e-6 && (!best || g > best.g)) best = { g, key, tool: { t: 'tile', id: t.id } };
          }
        }
        if (!best) break;
        const r = SIM.apply(zid, best.key, best.tool); if (!r || !r.ok) break;
      }
    }
    const st = SIM.settlement();
    const res = SIM.nextMorning();
    if (res === 'yearEnd') SIM.newYear();
    onDay(d, res, st);
  }
  GD.util.hashStr = h0;
}

// 그날의 한 줄. 고도 쪽 dump.gd 의 line 과 같은 꼴
function line(zid, policy, seed, d, res, st) {
  const z = GD.zone(zid), n = RL.counts(zid), sc = {}, ex = {};
  z.species.forEach(sp => {
    if (sp.stub) return;
    sc[sp.id] = [bits(RL.score(sp.id, n)), bits(RL.stayScore(sp.id, n, zid)), !!(RL.unknownSp && RL.unknownSp(sp.id, n))];
    ex[sp.id] = RL.explain(zid, sp.id, n);
  });
  return JSON.stringify({ z: zid, p: policy, s: seed, d, r: res, st, S: GD.S, sc, ex });
}

const t0 = Date.now();
for (const zid of ZONES) for (const p of POL) {
  const lines = [];
  for (const seed of SEEDS) run(zid, p, seed, DAYS, (d, res, st) => lines.push(line(zid, p, seed, d, res, st)));
  if (SHA) shas[zid + '_' + p] = lines.map(shaOf);
  else fs.writeFileSync(path.join(OUT, zid + '_' + p + '.jsonl'), lines.join('\n') + '\n');
  console.log(zid, p, lines.length, '줄');
}
if (SHA) fs.writeFileSync(SHA, JSON.stringify({ seeds: SEEDS, days: DAYS, sha: shas }) + '\n');
console.log('웹 판 금본', ((Date.now() - t0) / 1000).toFixed(1) + '초');
