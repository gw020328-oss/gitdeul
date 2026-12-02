/* 숫자 버릇의 기준 값 (끝 기준 1: 난수 첫 만 개가 웹 판과 같음).
     node godot/tools/golden/ref_numbers.js     -> godot/tests/fixtures/core/numbers.json
   담는 것
     rng      씨앗마다 첫 만 개의 64비트 16진수를 이은 글의 sha256과 앞의 다섯 개
     hash     U.hashStr
     round    Math.round
     str      String(x) (가장 짧은 자릿수, 지수 꼴)
     json     JSON.stringify (따옴표, 제어 문자, 한글)
     trig     Math.sin, Math.cos (흔적과 폐비닐의 자리)
     data     godot/data 의 JSON 파일마다 모든 숫자(열쇠를 정렬해 깊이 우선)의 64비트를 이은 글의 sha256. 고도가 JSON 을 비트까지 같게 읽는지
   웹 판 util.js 를 그대로 읽어 쓴다. */
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const { load, bits, REPO } = require('./web.js');
const GD = load().GD, U = GD.util;
const sha = s => crypto.createHash('sha256').update(s).digest('hex');

const out = { rng: {}, hash: [], round: [], str: [], json: [], trig: [], data: {} };
const seeds = [0, 1, -5, 7, 123456789, 2147483647, -2147483648, U.hashStr('abc#3'), U.hashStr('ppggwwmh|1-3|field#0')];
for (const s of seeds) {
  const r = U.rng(s), a = [];
  for (let i = 0; i < 10000; i++) a.push(bits(r()));
  out.rng[s] = { sha: sha(a.join('')), head: a.slice(0, 5) };
}
for (const s of ['', 'a', 'abc', 'field', 'ppggwwmh|1-3|field', '두루미', '#7', '0,0|1-1|stream#119', 'pppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppp'])
  out.hash.push([s, U.hashStr(s)]);
for (const x of [-2.5, -1.5, -0.5, 0.5, 1.5, 2.5, 0.49999999999999994, -3.7, 4.4, 1e15 + 0.5, -0])
  out.round.push([bits(x), bits(Math.round(x))]);
// 글로 쓰기: 고른 값과 여러 크기의 난수
const xs = [0, -0, 1, -1, 3, 2.5, 0.1 + 0.2, 1e21, 1e20, 123456.789, 1 / 3, 2 / 3 * 100, 5e-7, 1e-7, 1e-6, 0.000001234, 1e-300, 1.7976931348623157e308,
  5e-324, 100, 0.5, 66.6, 12.300000000000001, 0.7, 0.4, 0.6 * 3, 1.15, 43758.5453, 6.283, 0.62 * 1.7320508075688772];
let seed = 12345; const r = () => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; };
for (let i = 0; i < 3000; i++) { const e = Math.floor(r() * 40) - 20; xs.push((r() - 0.3) * Math.pow(10, e)); }
for (let i = 0; i < 500; i++) xs.push(Math.round(r() * 2000) / 10);
for (const x of xs) out.str.push([bits(x), String(x)]);
// 사인과 코사인: 흔적 자리(0~6.283)와 넓은 범위
for (let i = 0; i < 2500; i++) { const x = i < 2000 ? r() * 6.283 : (r() - 0.5) * 100; out.trig.push([bits(x), bits(Math.sin(x)), bits(Math.cos(x))]); }
// JSON 글
for (const v of ['따옴표 " 와 \\ 빗금', '줄\n바꿈\t탭\r\b\f', '\u0001\u001f', '한글과 English 0,0', '']) out.json.push([v, JSON.stringify(v)]);
// 자료 파일의 숫자
function nums(v, acc) {
  if (typeof v === 'number') acc.push(bits(v));
  else if (Array.isArray(v)) v.forEach(x => nums(x, acc));
  else if (v && typeof v === 'object') Object.keys(v).sort().forEach(k => nums(v[k], acc));
  return acc;
}
for (const f of ['config.json', 'words.json', 'base.json', 'student_field.json', 'content/zones.json', 'content/species.json', 'content/news.json']) {
  const a = nums(JSON.parse(fs.readFileSync(path.join(REPO, 'godot', 'data', f), 'utf8')), []);
  out.data[f] = { n: a.length, sha: sha(a.join('')) };
}
fs.writeFileSync(path.join(REPO, 'godot', 'tests', 'fixtures', 'core', 'numbers.json'), JSON.stringify(out) + '\n');
console.log('썼음 numbers.json: 씨앗', seeds.length, '글', xs.length);
