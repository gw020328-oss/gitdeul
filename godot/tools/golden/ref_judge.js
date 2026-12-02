/* 판단 창구의 기준 값 (끝 기준 4). model/connect/judge_check.js 의 판 다섯 개를 웹 판 FM.judge 로 셈해 글 그대로 적는다.
     node godot/tools/golden/ref_judge.js     -> godot/tests/fixtures/core/judge.json
   서버(model/serve/judge.py)와 웹 판이 같은 답인지는 node model/connect/judge_check.js 가 본다. */
const fs = require('fs'), path = require('path');
const REPO = path.join(__dirname, '..', '..', '..');
globalThis.GD_FIELD_MODEL = JSON.parse(fs.readFileSync(path.join(REPO, 'model', 'export', 'student_field.json'), 'utf8'));
require(path.join(REPO, 'model', 'connect', 'field_model.js'));
const FM = globalThis.GD_FM;
// judge_check.js 의 CASES 를 그대로 읽는다
const src = fs.readFileSync(path.join(REPO, 'model', 'connect', 'judge_check.js'), 'utf8');
const CASES = eval(src.match(/const CASES = (\[[\s\S]*?\n\]);/)[1]);
const out = CASES.map(c => ({ input: c, answer: JSON.stringify(FM.judge(c)) }));
fs.writeFileSync(path.join(REPO, 'godot', 'tests', 'fixtures', 'core', 'judge.json'), JSON.stringify(out, null, 1) + '\n');
console.log('썼음 judge.json:', out.length, '판');
