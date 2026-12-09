// GD_JUDGE_URL=http://127.0.0.1:8000 node model/connect/server_check.js : 띄운 서버(로컬이나 공개 주소)를 본다 (GD-22)
//   1. /health 가 살아 있고, 떠 있는 모델의 version 과 md5 가 저장소의 model/export/student_field.json 과 같은가
//   2. 판 여섯 개의 답이 브라우저 판단(GD_FM.judge)과 같은가. 여섯을 한꺼번에 보내고, 같은 판 둘도 함께 보냄
//   3. 그동안에도 /health 가 바로 답하는가
//   4. 틀린 요청(너무 큰 칸 수, 글로 된 intruder, 빈 판 등)에 400 이 오는가
//   GD_FLOOD=1 을 붙이면 5. 판 열네 개를 한꺼번에 보내 넘치는 것에 503 이 오고 나머지는 맞는 답인지도 봄(오래 걸림)
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const FILE = path.join(__dirname, '..', 'export', 'student_field.json'), RAW = fs.readFileSync(FILE);
globalThis.GD_FIELD_MODEL = JSON.parse(RAW.toString('utf8'));
require('./field_model.js'); const FM = globalThis.GD_FM;
const URL_ = (process.env.GD_JUDGE_URL || '').replace(/\/$/, '');
if (!URL_) { console.log('GD_JUDGE_URL 에 서버 주소를 적어 주세요. 예: GD_JUDGE_URL=http://127.0.0.1:8000'); process.exit(2); }

const post = (body, raw) => fetch(URL_ + '/judge', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: raw ? body : JSON.stringify(body) });
const BOARDS = [
  { counts: { P: 14, G: 15, F: 7, V: 1 }, signs: 0 },
  { counts: { P: 14, Q: 3, S: 3, M: 1, W: 2, F: 5, G: 6, V: 3 }, signs: 2 },
  { counts: { P: 8, Q: 2, W: 8, M: 4, R: 2, F: 4, G: 6, V: 3 }, signs: 1 },
  { counts: { P: 12, H: 10, F: 4, G: 8, V: 3 }, signs: 0 },
  { counts: { W: 30, G: 6, V: 1 }, signs: 0 },
  { counts: { P: 14, G: 15, F: 7, V: 1 }, signs: 0, intruder: true }
];
const BAD = [
  ['칸 수가 너무 큼', { counts: { P: 100000 } }],
  ['칸 수를 더하면 너무 큼', { counts: { P: 150, G: 150 } }],
  ['signs 가 너무 큼', { counts: { P: 14, G: 15 }, signs: 99999 }],
  ['intruder 가 글', { counts: { P: 14, G: 15 }, intruder: 'false' }],
  ['intruder 가 숫자', { counts: { P: 14, G: 15 }, intruder: 1 }],
  ['빈 판', { counts: {} }],
  ['칸 수가 글', { counts: { P: 'many' } }],
  ['칸 수가 음수', { counts: { P: -1, G: 10 } }],
  ['모르는 칸 이름', { counts: { X: 1 } }],
  ['counts 없음', { signs: 1 }],
  ['JSON 아님', 'abc', true],
  ['본문이 너무 큼', JSON.stringify({ counts: { P: 1 }, pad: 'x'.repeat(5000) }), true]
];

(async () => {
  let bad = 0; const fail = (...a) => { bad++; console.log('틀림:', ...a); };
  // 1
  const h = await (await fetch(URL_ + '/health')).json(), md5 = crypto.createHash('md5').update(RAW).digest('hex');
  if (!h.ok) fail('/health 가 ok 가 아님');
  if (!h.model || h.model.version !== GD_FIELD_MODEL.version || h.model.md5 !== md5) fail('떠 있는 모델이 저장소의 것과 다름', JSON.stringify(h.model), GD_FIELD_MODEL.version, md5);
  console.log('살아 있음. 모델', h.model && h.model.version, h.model && h.model.md5, h.model && h.model.md5 === md5 ? '(저장소와 같음)' : '(저장소와 다름)');
  // 2, 3
  const t0 = Date.now(); let healthMs = -1;
  const jobs = BOARDS.concat([BOARDS[1], BOARDS[1]]).map(b => post(b).then(async r => ({ b, status: r.status, out: await r.json() })));
  const hp = new Promise(res => setTimeout(async () => { const t = Date.now(); await fetch(URL_ + '/health'); healthMs = Date.now() - t; res(); }, 300));
  const got = await Promise.all(jobs); await hp; let same = 0;
  for (const g of got) { if (g.status === 200 && JSON.stringify(g.out) === JSON.stringify(FM.judge(g.b))) same++; else fail('브라우저와 다른 답', g.status, JSON.stringify(g.b)); }
  console.log('한꺼번에 보낸 판', got.length, '개 가운데 브라우저와 같은 답', same, '/', got.length, '·', ((Date.now() - t0) / 1000).toFixed(1) + '초');
  console.log('그동안 /health 가 답하는 데', healthMs, 'ms'); if (healthMs > 2000) fail('/health 가 느림');
  const t1 = Date.now(); await (await post(BOARDS[0])).json(); console.log('같은 판을 다시 물으면', Date.now() - t1, 'ms');
  // 4
  let ok400 = 0;
  for (const [name, body, raw] of BAD) { const r = await post(body, raw); const j = await r.json().catch(() => ({})); if (r.status === 400 && j.error) ok400++; else fail('400 이 아님:', name, r.status); }
  console.log('틀린 요청에 400', ok400, '/', BAD.length);
  // 5
  if (process.env.GD_FLOOD) {
    const many = []; for (let i = 0; i < 14; i++) many.push({ counts: { P: 10 + i, G: 20 - i, F: 5, V: 2 }, signs: i % 2 });
    const res = await Promise.all(many.map(b => post(b).then(async r => ({ b, status: r.status, out: await r.json() }))));
    const n503 = res.filter(r => r.status === 503).length, n200 = res.filter(r => r.status === 200).length;
    for (const r of res) if (r.status === 200 && JSON.stringify(r.out) !== JSON.stringify(FM.judge(r.b))) fail('밀릴 때 다른 답', JSON.stringify(r.b));
    if (n200 + n503 !== res.length) fail('200 도 503 도 아닌 답이 있음', res.map(r => r.status).join(' '));
    console.log('열네 판을 한꺼번에: 답', n200, '· 넘쳐서 503', n503);
  }
  console.log(bad ? '틀린 곳 ' + bad + '개' : '모두 맞음'); process.exit(bad ? 1 : 0);
})();
