// 냇가 학생 모델 점검 (들녘 model/connect/check.js 를 본뜸, GD-45)
// 내보낸 student_stream.json 의 나무를 JS로 따라가 파이썬 값(export/student_stream_check.json 의 pred)과 같은지 본다
// 저장소 맨 위에서: node model/connect/check_stream.js
const fs = require('fs'), path = require('path');
const EXP = path.join(__dirname, '..', 'export');
const M = JSON.parse(fs.readFileSync(path.join(EXP, 'student_stream.json'), 'utf8'));
const C = JSON.parse(fs.readFileSync(path.join(EXP, 'student_stream_check.json'), 'utf8'));
function runTrees(mod, x) {   // game/demo/js/field_model.js 와 같은 걸음
  let s = mod.base;
  for (const tr of mod.trees) { let i = 0, d = tr[0]; while (d.length > 1) { i = x[d[0]] <= d[1] ? d[2] : d[3]; d = tr[i]; } s += d[0]; }
  return s;
}
let worst = 0;
for (const id in M.species) {
  const d = Math.max(...C.X.map((x, i) => Math.abs(runTrees(M.species[id].model, x) - C.pred[id][i])));
  worst = Math.max(worst, d); console.log(M.species[id].name, '가장 큰 차이', d.toExponential(2), '| 지역 뺀 모델', M.species[id].folds.length);
}
// 칸 개수 -> 입력 (landscape: 두 창 모두 판의 비율). 데모 처음 땅
const n = { riffle: 2, pool: 1, bankwood: 2, farm: 2, village: 3, bank: 27 };
const s = new Array(M.land.length).fill(0); let tot = 0;
for (const t in M.tile2land) { const c = n[t] || 0; s[M.land.indexOf(M.tile2land[t])] += c; tot += c; }
const sh = s.map(v => v / tot), x = [...sh, ...sh, ...M.stdEffort];
const rank = (c, z) => { const a = [0, .4, .7, 1]; if (z <= c[0]) return 0; for (let k = 0; k < 3; k++) if (z <= c[k + 1]) return a[k] + (a[k + 1] - a[k]) * (z - c[k]) / (c[k + 1] - c[k]); return 1; };
console.log('데모 처음 땅:', Object.values(M.species).map(sp => `${sp.name} ${rank(sp.cuts, runTrees(sp.model, x)).toFixed(3)}`).join(', '));
console.log(worst < 1e-4 ? 'OK' : 'NG', '(가장 큰 차이', worst.toExponential(2) + ')');
