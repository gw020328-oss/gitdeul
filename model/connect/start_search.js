// node model/connect/start_search.js : landscape 방식에서 들녘 처음 땅 안을 찾는다
// 조건: 기록 범위 안, 두루미 황새 큰고니 모두 낮음(0.4 아래), 집 1칸, 비닐하우스 0칸, 논과 풀밭이 판의 절반 넘음
// 고르는 법: 지금 데모 처음 땅(풀밭 29, 논 4, 숲 2, 습지 1, 집 1)과 가장 적게 다른 판
const fs = require('fs'), path = require('path');
globalThis.GD_FIELD_MODEL = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'export', 'student_field.json'), 'utf8'));
require('./field_model.js'); const FM = globalThis.GD_FM, M = globalThis.GD_FIELD_MODEL; FM.mode = 'landscape';
const START = { paddy: 4, water: 0, marsh: 0, reedbed: 0, wood: 2, grass: 29, house: 1, greenhouse: 0 }; START.marsh = 1;
const HARD = ['crane', 'stork', 'swan'], ALL = Object.keys(M.species);
const rows = []; let inRange = 0, fieldLike = 0;
for (let p = 0; p <= 36; p++) for (let w = 0; p + w <= 36; w++) for (let m = 0; p + w + m <= 36; m++) for (let f = 0; p + w + m + f <= 36; f++) {
  const n = { paddy: p, water: w, marsh: m, reedbed: 0, wood: f, grass: 36 - p - w - m - f, house: 1, greenhouse: 0, cells: 37 };
  if (n.paddy + n.grass < 19) continue; fieldLike++;
  if (FM.unknown(n)) continue; inRange++;
  const sc = {}; ALL.forEach(id => sc[id] = FM.score(id, n));
  const diff = ['paddy', 'water', 'marsh', 'wood', 'grass'].reduce((a, t) => a + Math.abs(n[t] - START[t]), 0) / 2;
  rows.push({ n, sc, diff, low: HARD.every(id => sc[id] < 0.4) });
}
const ok = rows.filter(r => r.low).sort((a, b) => a.diff - b.diff);
const fmt = r => '논 ' + r.n.paddy + ', 풀밭 ' + r.n.grass + ', 숲 ' + r.n.wood + ', 물 ' + r.n.water + ', 습지 ' + r.n.marsh + ', 집 1 | 바꾼 칸 ' + r.diff + ' | 거리 ' + FM.dissimilarity(r.n).toFixed(2) + ' | ' + ALL.map(id => M.species[id].name + ' ' + r.sc[id].toFixed(2)).join(', ');
console.log('들녘다운 판(논+풀밭 19칸 이상)', fieldLike, '범위 안', inRange, '어려운 발길 셋 모두 낮음', ok.length);
ok.slice(0, 8).forEach(r => console.log(fmt(r)));
// 어려운 발길마다 낮음이 되는 판의 수 (무엇이 막는지 보려고)
HARD.forEach(id => console.log(M.species[id].name, '낮음인 범위 안 판', rows.filter(r => r.sc[id] < 0.4).length));
const near = rows.sort((a, b) => Math.max(...HARD.map(id => a.sc[id])) - Math.max(...HARD.map(id => b.sc[id])) || a.diff - b.diff).slice(0, 3);
console.log('셋 가운데 가장 높은 값이 가장 낮은 판'); near.forEach(r => console.log(' ', fmt(r)));
fs.writeFileSync(path.join(__dirname, '..', 'results', 'start_search.json'), JSON.stringify({ fieldLike, inRange, ok: ok.slice(0, 20).map(r => ({ board: r.n, diff: r.diff, score: r.sc })) }, null, 1));
// 두루미 문헌 규칙을 넣은 점수로: 범위 안, 셋 모두 낮음, 논 8칸 이상
const lit = rows.filter(r => r.n.paddy >= 8 && HARD.every(id => FM.score(id, r.n) < 0.4)).sort((a, b) => a.diff - b.diff);
console.log('\n두루미 문헌 규칙(잠잘 물)을 넣었을 때 셋 모두 낮음, 논 8칸 이상', lit.length);
lit.slice(0, 5).forEach(r => console.log(' ', fmt(r), '| 두루미(문헌 포함)', FM.score('crane', r.n).toFixed(2)));
fs.writeFileSync(path.join(__dirname, '..', 'results', 'start_search_lit.json'), JSON.stringify(lit.slice(0, 20).map(r => ({ board: r.n, diff: r.diff, model: r.sc, craneWithLiterature: FM.score('crane', r.n) })), null, 1));
// 두루미를 뺀 둘이 낮음이고 두루미가 바닥(0.45 아래)인 판. 논이 있는 것을 먼저
const two = rows.filter(r => r.sc.stork < 0.4 && r.sc.swan < 0.4 && r.sc.crane < 0.45);
console.log('\n황새 큰고니 낮음, 두루미 0.45 아래', two.length);
[0, 4, 8].forEach(pmin => { const c = two.filter(r => r.n.paddy >= pmin).sort((a, b) => a.diff - b.diff)[0]; if (c) console.log(' 논 ' + pmin + '칸 이상 가운데 가장 가까운 판:', fmt(c)); });
