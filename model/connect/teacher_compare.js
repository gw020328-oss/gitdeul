// GD_JUDGE_URL=https://gitdeul-judge.onrender.com node model/connect/teacher_compare.js : 선생과 학생(서버)의 견줌 표 (GD-22)
//   model/results/teacher_values_field.json 의 판마다 request 를 서버 POST /judge 에 보내고,
//   종마다 응답의 comeLevel 을 teacher.<종>.level, teacher_site.<종>.level 과 견줌.
//   끝나면 표를 찍고 model/results/teacher_compare_server.json 에 적음.
//   GD_JUDGE_URL 은 쉼표로 여러 개를 적을 수 있음(같은 모델을 띄운 서버들에 나눠 보냄).
//   GD_PAR=2 는 한꺼번에 보내는 수(기본은 서버 하나에 2). GD_KEEP=파일 을 적으면 받은 답을 거기 모아 두고, 끊겨도 이어서 함.
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const T = JSON.parse(fs.readFileSync(path.join(ROOT, 'results', 'teacher_values_field.json'), 'utf8'));
const OUT = path.join(ROOT, 'results', 'teacher_compare_server.json');
const URLS = (process.env.GD_JUDGE_URL || '').split(',').map(s => s.trim().replace(/\/$/, '')).filter(Boolean);
if (!URLS.length) { console.log('GD_JUDGE_URL 에 서버 주소를 적어 주세요. 예: GD_JUDGE_URL=http://127.0.0.1:8000'); process.exit(2); }
const PAR = Math.max(1, +process.env.GD_PAR || 2 * URLS.length), KEEP = process.env.GD_KEEP || '';
const RANK = { '낮음': 0, '보통': 1, '높음': 2 }, SP = Object.keys(T['종']), BOARDS = T['판'];
const sleep = ms => new Promise(r => setTimeout(r, ms));

async function ask(url, body) {
  for (let i = 0; i < 40; i++) {
    try {
      const r = await fetch(url + '/judge', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
      if (r.status === 200) return await r.json();
      if (r.status !== 503 && r.status < 500) throw Object.assign(new Error('서버가 ' + r.status + ' 을 줌: ' + (await r.text()).slice(0, 200)), { stop: true });
      await sleep(1000 * (+r.headers.get('retry-after') || 5));
    } catch (e) { if (e.stop) throw e; await sleep(5000); }   // 서버가 자다 깨는 중이거나 다시 뜨는 중이면 기다림
  }
  throw new Error('서버가 답하지 않음');
}

(async () => {
  // 떠 있는 모델이 선생 값 파일을 만들 때 견준 학생과 같은가
  const want = T['견준_학생'], models = [];
  for (const u of URLS) {
    const h = await (await fetch(u + '/health')).json();
    models.push(h.model);
    if (h.model.md5 !== want.md5 || h.model.version !== want.version) { console.log('틀림: ' + u + ' 의 모델이 선생 값 파일의 견준_학생과 다름', h.model, want); process.exit(1); }
  }
  const got = KEEP && fs.existsSync(KEEP) ? JSON.parse(fs.readFileSync(KEEP, 'utf8')) : {};
  const todo = BOARDS.filter(b => !got[b.id]); let n = BOARDS.length - todo.length, turn = 0; const t0 = Date.now();
  await Promise.all(Array.from({ length: PAR }, async () => {
    for (let b; (b = todo.shift());) {
      const res = await ask(URLS[turn++ % URLS.length], b.request), row = {};
      for (const id of SP) { const s = res.species[id]; row[id] = [s.comeLevel, s.unknown ? 1 : 0, s.uncertain ? 1 : 0]; }
      got[b.id] = row; n++;
      if (KEEP && n % 10 === 0) fs.writeFileSync(KEEP, JSON.stringify(got));
      if (n % 50 === 0) console.log('판 ' + n + ' / ' + BOARDS.length + ' (' + Math.round((Date.now() - t0) / 1000) + '초)');
    }
  }));
  if (KEEP) fs.writeFileSync(KEEP, JSON.stringify(got));

  const pct = (a, b) => b ? Math.round(1000 * a / b) / 10 : null, rows = {};
  for (const id of SP) {
    const r = { same: 0, high: 0, low: 0, site_same: 0, site_high: 0, site_low: 0, in_n: 0, in_same: 0 };
    for (const b of BOARDS) {
      const [lv, unk, unc] = got[b.id][id], d = RANK[lv] - RANK[b.teacher[id].level], ds = RANK[lv] - RANK[b.teacher_site[id].level];
      if (!(lv in RANK)) throw new Error('모르는 단계: ' + lv);
      r[d === 0 ? 'same' : d > 0 ? 'high' : 'low']++;
      r[ds === 0 ? 'site_same' : ds > 0 ? 'site_high' : 'site_low']++;
      if (!unk && !unc) { r.in_n++; if (d === 0) r.in_same++; }
    }
    rows[id] = Object.assign({ name: T['종'][id], same_pct: pct(r.same, BOARDS.length), site_same_pct: pct(r.site_same, BOARDS.length), in_same_pct: pct(r.in_same, r.in_n) }, r);
  }
  const tot = k => SP.reduce((a, id) => a + rows[id][k], 0), all = SP.length * BOARDS.length;
  const sum = { same_pct: pct(tot('same'), all), high: tot('high'), low: tot('low'), site_same_pct: pct(tot('site_same'), all), in_n: tot('in_n'), in_same_pct: pct(tot('in_same'), tot('in_n')) };

  console.log('\n| 종 | teacher와 같음 | 학생이 높게 / 낮게 | teacher_site와 같음 | 학생이 범위 안인 판에서 teacher와 같음 |');
  console.log('|---|---|---|---|---|');
  for (const id of SP) { const r = rows[id]; console.log('| ' + r.name + ' | ' + r.same_pct.toFixed(1) + '% | ' + r.high + ' / ' + r.low + ' | ' + r.site_same_pct.toFixed(1) + '% | ' + r.in_same_pct.toFixed(1) + '% (' + r.in_n + '판) |'); }
  console.log('| 일곱 종 모두 | ' + sum.same_pct.toFixed(1) + '% | ' + sum.high + ' / ' + sum.low + ' | ' + sum.site_same_pct.toFixed(1) + '% | ' + sum.in_same_pct.toFixed(1) + '% (판과 종의 짝 ' + sum.in_n + '개) |');

  fs.writeFileSync(OUT, JSON.stringify({
    '설명': 'GD-22 선생과 학생(서버)의 견줌 표. 판마다 teacher_values_field.json 의 request 를 서버 POST /judge 에 보내 comeLevel 을 선생의 level 과 견줌. 자세한 것은 docs/주고받는_값.md 의 "서버로 견준 표"',
    '만든_날': new Date().toISOString().slice(0, 10), '서버': URLS, '서버의_모델': models[0], '판_수': BOARDS.length,
    '열쇠': { same: 'teacher 와 단계가 같은 판', high: '학생이 teacher 보다 높게 말한 판', low: '낮게 말한 판', site_same: 'teacher_site 와 같은 판', in_n: '학생이 범위 안(unknown 도 uncertain 도 아님)인 판', in_same: '그 가운데 teacher 와 같은 판' },
    '종': rows, '모두': sum, '다시_만드는_명령': 'GD_JUDGE_URL=<서버 주소> node model/connect/teacher_compare.js'
  }, null, 1) + '\n');
  console.log('\n적은 곳: model/results/teacher_compare_server.json');
})().catch(e => { console.log('멈춤:', e.message); process.exit(1); });
