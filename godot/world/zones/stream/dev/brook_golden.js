// 웹 판 world3d.js 의 brookZ, brookAt 원문을 그대로 꺼내 돌려 금본 값을 뽑음
// 다시 뽑기: node godot/world/zones/stream/dev/brook_golden.js <gitdeul_stream>/game/demo/js/world3d.js > godot/world/zones/stream/dev/brook_golden.json
const fs = require('fs');
const src = fs.readFileSync(process.argv[2], 'utf8');
const a = src.indexOf('  const BRK = W3.brook = {');
const b = src.indexOf('  W3.brookAt =');
let code = src.slice(a, b);
const U = { sstep: (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); } };
const lerp = (a, b, t) => a + (b - a) * t;
const WL = -0.05, W3 = { zoneR: Math.sqrt(3) * 0.62 * 3.5 };
const f = new Function('U', 'lerp', 'WL', 'W3', code + '; return { brookZ, brookAt, BRK };');
const { brookZ, brookAt, BRK } = f(U, lerp, WL, W3);
const pts = [];
for (let x = -14; x <= 14; x += 0.7) for (let z = -4; z <= 4; z += 0.45) pts.push([+x.toFixed(3), +z.toFixed(3)]);
const rows = pts.map(([x, z]) => { const o = brookAt(x, z, {}); return { x, z, zc: brookZ(x), d: o.d, hw: o.hw, dc: o.dc, bed: o.bed, out: o.out, rif: o.rif, pol: o.pol, fx: o.fx, fz: o.fz, sp: o.sp, curv: o.curv }; });
const r6 = (k, v) => typeof v === "number" ? +v.toFixed(6) : v;
process.stdout.write(JSON.stringify({ from: 'gitdeul feature/GD-40-stream-design 615df0a game/demo/js/world3d.js brookZ, brookAt', zoneR: W3.zoneR, WL, rows }, r6));
