// GD_JUDGE_URL=http://127.0.0.1:8000 node model/connect/server_check.js : 띄운 서버(로컬이나 공개 주소)를 본다 (GD-22)
//   1. /health 가 살아 있고, 떠 있는 모델의 version 과 md5 가 저장소의 model/export/student_field.json 과 같은가
//   2. 판 여섯 개의 답이 브라우저 판단(GD_FM.judge)과 같은가. 여섯을 한꺼번에 보내고, 같은 판 둘도 함께 보냄
//   3. 그동안에도 /health 가 바로 답하는가
//   4. 틀린 요청(너무 큰 칸 수, 글로 된 intruder, 빈 판 등)에 400 이 오는가
//   5. 길이를 알리지 않은 큰 본문을 끝까지 받지 않고 400 을 주거나 끊는가
//   GD_FLOOD=1 을 붙이면 6. 판 열네 개를 한꺼번에 보내 넘치는 것에 503 이 오고 나머지는 맞는 답인지,
//   7. 묻자마자 끊은 요청 열두 개가 줄을 막지 않는지(뒤이어 물은 여덟 개에 503 이 없는지)도 봄(오래 걸림)
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const FILE = path.join(__dirname, '..', 'export', 'student_field.json'), RAW = fs.readFileSync(FILE);
globalThis.GD_FIELD_MODEL = JSON.parse(RAW.toString('utf8'));
require('./field_model.js'); const FM = globalThis.GD_FM;
const URL_ = (process.env.GD_JUDGE_URL || '').replace(/\/$/, '');
if (!URL_) { console.log('GD_JUDGE_URL 에 서버 주소를 적어 주세요. 예: GD_JUDGE_URL=http://127.0.0.1:8000'); process.exit(2); }

const post = (body, raw) => fetch(URL_ + '/judge', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: raw ? body : JSON.stringify(body) });
// 길이를 알리지 않고(Transfer-Encoding: chunked) 본문을 CAP 까지 흘려보낸다. 서버가 답하거나 끊으면 거기서 멈추고 그때까지 보낸 양을 돌려준다
const CAP = 8 * 1024 * 1024;
const pour = () => new Promise(res => {
  const u = new URL(URL_ + "/judge"), lib = require(u.protocol === "https:" ? "https" : "http"), blk = Buffer.alloc(65536, 120);
  let sent = 0, over = false;
  const end = (how, status) => { if (over) return; over = true; req.destroy(); res({ how, status, sent }); };
  const req = lib.request(u, { method: "POST", headers: { "Content-Type": "application/json", "Transfer-Encoding": "chunked" } }, r => { r.resume(); end("답", r.statusCode); });
  req.on("error", () => end("끊음"));
  const pump = () => { while (!over && sent < CAP) { sent += blk.length; if (!req.write(blk)) { req.once("drain", pump); return; } } if (!over) req.end(); };
  pump(); setTimeout(() => end("답 없음"), 30000);
});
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
  const big = await pour(), local = /\/\/(127\.0\.0\.1|localhost)[:/]/.test(URL_ + "/");
  if (big.how === "답 없음" || (big.how === "답" && big.status !== 400)) fail("큰 본문에 400 도 끊음도 아님:", big.how, big.status);
  if (local && big.sent >= CAP) fail("큰 본문을 끝까지 받음", (big.sent / 1048576).toFixed(1) + "MB");   // 공개 주소는 앞의 대리 서버가 본문을 모아 줄 수 있어 양은 적기만 함
  if (!(await (await fetch(URL_ + "/health")).json()).ok) fail("큰 본문 뒤에 /health 가 ok 가 아님");
  console.log("길이를 알리지 않은 큰 본문:", big.how, big.status || "", "·", (big.sent / 1048576).toFixed(1) + "MB 를 보냈을 때");
  // 6, 7
  if (process.env.GD_FLOOD) {
    const many = []; for (let i = 0; i < 14; i++) many.push({ counts: { P: 10 + i, G: 20 - i, F: 5, V: 2 }, signs: i % 2 });
    const res = await Promise.all(many.map(b => post(b).then(async r => ({ b, status: r.status, out: await r.json() }))));
    const n503 = res.filter(r => r.status === 503).length, n200 = res.filter(r => r.status === 200).length;
    for (const r of res) if (r.status === 200 && JSON.stringify(r.out) !== JSON.stringify(FM.judge(r.b))) fail('밀릴 때 다른 답', JSON.stringify(r.b));
    if (n200 + n503 !== res.length) fail('200 도 503 도 아닌 답이 있음', res.map(r => r.status).join(' '));
    console.log('열네 판을 한꺼번에: 답', n200, '· 넘쳐서 503', n503);
    // 7. 묻자마자 끊은 요청 열두 개로 줄을 채운 뒤, 처음 보는 판 여덟 개(기다리는 자리의 수)를 한꺼번에 물어 503 이 오는지 본다.
    //    끊은 요청이 줄에 남아 있으면 자리가 없어 503 이 온다. 503 은 바로 오므로 1.5초만 보고 끊는다.
    //    답을 적어 둔 판이면 줄을 서지 않으므로 signs 를 그때그때 바꿔 처음 보는 판으로 만든다
    const sg = 100 + Math.floor(Math.random() * 100), sleep = ms => new Promise(r => setTimeout(r, ms));
    const drop = (body, ms) => { const ac = new AbortController(); setTimeout(() => ac.abort(), ms); return fetch(URL_ + '/judge', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body), signal: ac.signal }).then(r => { const st = r.status; return r.text().then(() => st, () => st); }, () => 0); };   // 답의 머리만 받고 끊겨도 상태는 셈
    const ghosts = []; for (let i = 0; i < 12; i++) ghosts.push(drop({ counts: { P: 3 + i, G: 30, W: 2 }, signs: sg }, 300));
    await Promise.all(ghosts); await sleep(1000);   // 서버는 끊긴 요청을 0.25초마다 살펴 줄에서 뺌
    const after = []; for (let i = 0; i < 8; i++) after.push(drop({ counts: { M: 3 + i, G: 30 }, signs: sg }, 1500));
    const n7 = (await Promise.all(after)).filter(x => x === 503).length; await sleep(1000);
    if (n7) fail('끊은 요청이 줄을 막음: 뒤이어 물은 여덟 개 가운데 503 이', n7, '개');
    console.log('끊은 요청 열두 개 뒤에 물은 여덟 개 가운데 503:', n7, '개');
  }
  console.log(bad ? '틀린 곳 ' + bad + '개' : '모두 맞음'); process.exit(bad ? 1 : 0);
})();
