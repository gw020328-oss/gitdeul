// node model/connect/request_check.js : 게임의 들녘 상태를 GD_FM.toRequest 로 요청으로 바꾸고,
// 그 요청을 브라우저(GD_FM.judge)와 서버 쪽(serve/judge.py)에 넣어 같은 답인지 본다 (GD-22)
//   파이썬 자리가 다르면:  PYTHON=python node model/connect/request_check.js
//   띄운 서버에도 넣어 보려면:  GD_JUDGE_URL=http://127.0.0.1:8000 node model/connect/request_check.js
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
globalThis.GD_FIELD_MODEL = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'export', 'student_field.json'), 'utf8'));
require('./field_model.js'); const FM = globalThis.GD_FM;
const PY = process.env.PYTHON || (process.platform === 'win32' ? 'python' : 'python3');
const URL_ = (process.env.GD_JUDGE_URL || '').replace(/\/$/, '');

// 가짜 들녘 상태를 만든다. spec 은 [칸 종류, 칸 수, 그 가운데 처음 몇 칸에 놓을 것] 의 줄
//   놓을 것: { watergate: 물꼬 칸 수, sold: 볏짚 판 칸 수, both: 물꼬와 볏짚 팔기가 함께인 칸 수, sign: 푯말 칸 수 }
function field(spec) {
  const Z = { tiles: {}, items: {}, sold: {} }; let i = 0;
  for (const [tile, count, put = {}] of spec) {
    const cells = []; for (let j = 0; j < count; j++) { const k = (i % 7) + ',' + Math.floor(i / 7); i++; Z.tiles[k] = tile; cells.push(k); }
    let at = 0; const take = n => cells.slice(at, at += (n || 0));
    for (const k of take(put.both)) { Z.items[k] = { watergate: 1 }; Z.sold[k] = 1; }
    for (const k of take(put.watergate)) Z.items[k] = { watergate: 1 };
    for (const k of take(put.sold)) Z.sold[k] = 1;
    for (const k of cells.slice(0, put.sign || 0)) Z.items[k] = Object.assign(Z.items[k] || {}, { sign: 1 });
  }
  return Z;
}
const CASES = [
  { name: '처음 받는 들녘', Z: field([['paddy', 14], ['grass', 15], ['wood', 7], ['house', 1]]),
    want: { counts: { P: 14, G: 15, F: 7, V: 1 }, signs: 0 } },
  { name: '물꼬와 볏짚 팔기가 한 논에 함께(Q로 셈), 푯말 둘', Z: field([['paddy', 20, { both: 1, watergate: 2, sold: 3, sign: 1 }], ['marsh', 1], ['water', 2], ['wood', 5], ['grass', 6, { sign: 1 }], ['house', 3]]),
    want: { counts: { Q: 3, S: 3, P: 14, M: 1, W: 2, F: 5, G: 6, V: 3 }, signs: 2 } },
  { name: '집, 길, 정자는 모두 V. 갈대밭과 습지', Z: field([['paddy', 10, { watergate: 2 }], ['water', 8], ['marsh', 4], ['reedbed', 2], ['wood', 4], ['grass', 6, { sign: 1 }], ['house', 1], ['path', 1], ['pavilion', 1]]),
    want: { counts: { Q: 2, P: 8, W: 8, M: 4, R: 2, F: 4, G: 6, V: 3 }, signs: 1 } },
  { name: '비닐하우스가 많은 들녘, 볏짚을 거의 다 팖', Z: field([['paddy', 12, { sold: 10 }], ['greenhouse', 10], ['wood', 4], ['grass', 8], ['house', 3]]),
    want: { counts: { S: 10, P: 2, H: 10, F: 4, G: 8, V: 3 }, signs: 0 } }
];
const norm = r => JSON.stringify({ counts: Object.keys(r.counts).sort().reduce((o, k) => (o[k] = r.counts[k], o), {}), signs: r.signs });

(async () => {
  let shape = 0, same = 0, srv = 0, bad = 0;
  for (const c of CASES) {
    const req = FM.toRequest(c.Z);
    if (norm(req) === norm(c.want)) shape++; else { bad++; console.log('요청이 다름:', c.name, '\n 나온 것', norm(req), '\n 바란 것', norm(c.want)); }
    const js = JSON.stringify(FM.judge(req));
    const py = JSON.stringify(JSON.parse(execFileSync(PY, [path.join(__dirname, '..', 'serve', 'judge.py'), JSON.stringify(req)], { env: Object.assign({}, process.env, { PYTHONUTF8: '1' }) }).toString()));
    if (js === py) same++; else { bad++; console.log('브라우저와 judge.py 가 다름:', c.name); }
    if (URL_) {
      const res = await fetch(URL_ + '/judge', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(req) });
      const sv = JSON.stringify(await res.json());
      if (res.ok && sv === js) srv++; else { bad++; console.log('브라우저와 서버가 다름:', c.name, res.status); }
    }
  }
  console.log('요청 모양', shape, '/', CASES.length);
  console.log('브라우저와 judge.py 같은 답', same, '/', CASES.length);
  console.log(URL_ ? '브라우저와 서버(' + URL_ + ') 같은 답 ' + srv + ' / ' + CASES.length : '서버는 보지 않음(GD_JUDGE_URL 이 없음)');
  process.exit(bad ? 1 : 0);
})();
