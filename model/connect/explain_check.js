// 설명 점검: node model/connect/explain_check.js
// 실제 내륙 지점 400곳을 37칸 판으로 옮겨, 종마다 귀띔을 찾는다.
// 센 것: 귀띔이 나오는 판, 지역 뺀 학생 다섯 가운데 넷 이상이 동의하는 판, 귀띔대로 바꾸면 다른 들녘 이웃의 단계가 내려가는 판
const fs = require('fs'), path = require('path');
globalThis.GD_FIELD_MODEL = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'export', 'student_field.json'), 'utf8'));
require('./field_model.js'); const FM = globalThis.GD_FM, M = globalThis.GD_FIELD_MODEL;
const B = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'results', 'site_boards.json'), 'utf8'));
const lv = s => s >= 0.7 ? 2 : s >= 0.4 ? 1 : 0, ids = Object.keys(M.species), res = {};
let inRange = 0; B.forEach(b => { b.cells = 37; if (!FM.unknown(b)) inRange++; });
for (const id of ids) {
  const r = { 판: 0, 높음이_아님: 0, 귀띔_있음: 0, 넷_이상_동의: 0, 다른_이웃이_내려감: 0, 다른_이웃도_오름: 0, 칸수: [] };
  for (const b of B) {
    if (FM.unknown(b)) continue; r.판++;
    const L = lv(FM.score(id, b)); if (L === 2) continue; r.높음이_아님++;
    const h = FM.hint(id, b); if (!h) continue; r.귀띔_있음++; r.칸수.push(h.k); if (h.stable) r.넷_이상_동의++;
    let down = false, up = false;
    for (const o of ids) { if (o === id) continue; const a = lv(FM.score(o, b)), c = lv(FM.score(o, h.m)); if (c < a) down = true; if (c > a) up = true; }
    if (down) r.다른_이웃이_내려감++; if (up) r.다른_이웃도_오름++;
  }
  const ks = r.칸수.sort((a, b) => a - b); r.칸수_가운데 = ks.length ? ks[Math.floor(ks.length / 2)] : null; delete r.칸수;
  res[M.species[id].name] = r; console.log(M.species[id].name, JSON.stringify(r));
}
res._범위_안의_판 = inRange + ' / ' + B.length; console.log('기록 범위 안의 판', inRange, '/', B.length);
fs.writeFileSync(path.join(__dirname, '..', 'results', 'explain.json'), JSON.stringify(res, null, 1));
