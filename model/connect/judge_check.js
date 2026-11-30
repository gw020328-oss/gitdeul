// node model/connect/judge_check.js : 브라우저(GD_FM.judge)와 서버(serve/judge.py)가 같은 답을 내는지 본다
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
globalThis.GD_FIELD_MODEL = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'export', 'student_field.json'), 'utf8'));
require('./field_model.js'); const FM = globalThis.GD_FM;
const PY = process.env.PYTHON || '/opt/anaconda3/bin/python';
const CASES = [
  { counts: { P: 4, M: 1, F: 2, G: 29, V: 1 }, signs: 0 },
  { counts: { P: 14, Q: 3, S: 3, M: 1, W: 2, F: 5, G: 6, V: 3 }, signs: 2 },
  { counts: { P: 8, Q: 2, W: 8, M: 4, R: 2, F: 4, G: 6, V: 3 }, signs: 1 },
  { counts: { P: 12, H: 10, F: 4, G: 8, V: 3 }, signs: 0 },
  { counts: { W: 30, G: 6, V: 1 }, signs: 0 }
];
let same = 0, total = 0;
for (const c of CASES) {
  const js = FM.judge(c), py = JSON.parse(execFileSync(PY, [path.join(__dirname, '..', 'serve', 'judge.py'), JSON.stringify(c)]).toString());
  total++; const a = JSON.stringify(js), b = JSON.stringify(py);
  if (a === b) same++; else { console.log('다름', JSON.stringify(c)); for (const id in js.species) if (JSON.stringify(js.species[id]) !== JSON.stringify(py.species[id])) console.log(' JS', JSON.stringify(js.species[id]), '\n PY', JSON.stringify(py.species[id])); if (js.distance !== py.distance) console.log(' 거리', js.distance, py.distance); }
}
console.log('같은 답', same, '/', total); console.log(JSON.stringify(FM.judge(CASES[1]), null, 1));
