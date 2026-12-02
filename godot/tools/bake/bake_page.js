/* 모형 받아 적기: 화면 없는 Chrome 안에서 도는 쪽. bake_simple.js 가 이 파일을 읽어 페이지에 넣는다.
   웹 판의 모형 코드(simple_models.js, stream_fish.js)를 그대로 돌려, 마디의 자리와 돌림을 몸짓마다 받아 적는다.
   바깥(Node)에는 JSON만 돌려준다. glb 는 json_to_glb.py 가 쓴다.

   window.__bake.simple(id, stage)  -> 모형 한 개의 마디, 그물, 몸짓 토막
   window.__bake.fish(id, opts)     -> 냇가 물고기 한 종(몸이 물결치는 것을 모양 키 둘로 옮김)

   몸짓 토막을 고르는 법
   - 모든 몸짓을 처음부터 오래 돌려 자취(trace)를 남기고, 처음과 끝의 모습이 가장 닮은 창(시작 t0, 길이 T)을 찾는다.
     걷기는 가장 짧은 걸음 한 바퀴, 나머지는 4~8초, 날기는 날갯짓 한 바퀴를 고른다.
   - 고른 창을 그 길이에 맞는 간격으로 다시 돌려 받아 적고, 남는 어긋남은 램프로 지워 처음과 끝을 잇는다.
   - 꼭 필요한 열쇠(keyframe)만 남긴다. */
(function () {
"use strict";
const T = window.THREE;
const PI = Math.PI;

/* ---------- 마디 거두기 ---------- */
function collect(root) {
  const nodes = [], meshes = [], objs = [];
  (function visit(o, parent) {
    const idx = nodes.length;
    const nd = { name: "n" + idx, parent, t: [0, 0, 0], r: [0, 0, 0, 1], s: [1, 1, 1], mesh: -1 };
    nodes.push(nd); objs.push(o);
    if (o.isMesh) {
      const g = o.geometry, P = g.attributes.position, C = g.attributes.color, N = g.attributes.normal;
      nd.mesh = meshes.length;
      meshes.push({ pos: round(P.array, 6), col: round(C.array, 5), nrm: round(N.array, 4) });
    }
    o.children.forEach(c => visit(c, idx));
  })(root, -1);
  return { nodes, meshes, objs };
}
function round(a, d) { const k = Math.pow(10, d), out = new Array(a.length); for (let i = 0; i < a.length; i++) out[i] = Math.round(a[i] * k) / k; return out; }

/* 한 장면: 마디마다 [자리3, 돌림4, 크기3] */
function capture(objs, out, prev) {
  for (let i = 0; i < objs.length; i++) {
    const o = objs[i], b = i * 10;
    out[b] = o.position.x; out[b + 1] = o.position.y; out[b + 2] = o.position.z;
    let qx = o.quaternion.x, qy = o.quaternion.y, qz = o.quaternion.z, qw = o.quaternion.w;
    if (prev && (qx * prev[b + 3] + qy * prev[b + 4] + qz * prev[b + 5] + qw * prev[b + 6]) < 0) { qx = -qx; qy = -qy; qz = -qz; qw = -qw; }
    out[b + 3] = qx; out[b + 4] = qy; out[b + 5] = qz; out[b + 6] = qw;
    out[b + 7] = o.scale.x; out[b + 8] = o.scale.y; out[b + 9] = o.scale.z;
  }
  return out;
}

/* 한 몸짓을 tStart 부터 dt 간격으로 n 장 받아 적는다(앞서 warm 초 동안 같은 몸짓을 돌려 몸짓이 자리 잡게 함) */
function listObjs(root) { const a = []; (function v(o) { a.push(o); o.children.forEach(v); })(root); return a; }
function run(make, mode, tStart, dt, n, warm) {
  const m = make(), col = { objs: listObjs(m.group) }, D = col.objs.length * 10;
  const nw = Math.ceil(warm / dt); let t = tStart - nw * dt;
  for (let i = 0; i < nw; i++) { m.update(dt, t, mode); t += dt; }
  const F = new Float64Array(n * D); let prev = null;
  for (let i = 0; i < n; i++) {
    m.update(dt, t, mode); t += dt;
    const row = F.subarray(i * D, (i + 1) * D); capture(col.objs, row, prev); prev = row;
  }
  return { F, D, n, m, col };
}

/* ---------- 닮은 창 찾기 ---------- */
function weights(col, size) {
  const w = new Float64Array(col.objs.length * 10);
  for (let i = 0; i < col.objs.length; i++) {
    for (let k = 0; k < 3; k++) w[i * 10 + k] = 1 / Math.max(size, 0.05);
    for (let k = 3; k < 7; k++) w[i * 10 + k] = 1;
    for (let k = 7; k < 10; k++) w[i * 10 + k] = 1;
  }
  return w;
}
function dist2(F, D, w, a, b) { let s = 0; for (let d = 0; d < D; d++) { const x = F[a * D + d] - F[b * D + d]; s += w[d] * x * x; } return s; }

/* 자취에서 처음과 끝이 가장 닮은 (t0, T). prefer 짧은 T 쪽 */
function findWindow(F, D, n, dtTrace, w, t0Frames, Tmin, Tmax, tol, jStride, aStride) {
  const jmin = Math.max(2, Math.round(Tmin / dtTrace)), jmax = Math.min(n - 1 - t0Frames, Math.round(Tmax / dtTrace));
  const best = []; let all = Infinity;
  for (let j = jmin; j <= jmax; j += jStride || 1) {
    let b = Infinity, bt = 0;
    for (let a = 0; a < t0Frames; a += aStride || 1) { const e = dist2(F, D, w, a, a + j); if (e < b) { b = e; bt = a; } }
    best.push([j, b, bt]); if (b < all) all = b;
  }
  const lim = all * tol + 1e-9;
  for (const [j, b, bt] of best) if (b <= lim) return { j, t0f: bt, err: b };
  return null;
}

/* ---------- 쿼터니언 셈 ---------- */
function qmul(a, b) { return [a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1], a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0], a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3], a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]]; }
function qconj(a) { return [-a[0], -a[1], -a[2], a[3]]; }
function qnorm(a) { const l = Math.hypot(a[0], a[1], a[2], a[3]) || 1; return [a[0] / l, a[1] / l, a[2] / l, a[3] / l]; }
function qslerp(a, b, u) {
  let d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3]; let bb = b;
  if (d < 0) { d = -d; bb = [-b[0], -b[1], -b[2], -b[3]]; }
  if (d > 0.9995) return qnorm([a[0] + (bb[0] - a[0]) * u, a[1] + (bb[1] - a[1]) * u, a[2] + (bb[2] - a[2]) * u, a[3] + (bb[3] - a[3]) * u]);
  const th = Math.acos(d), s = Math.sin(th), k1 = Math.sin((1 - u) * th) / s, k2 = Math.sin(u * th) / s;
  return [a[0] * k1 + bb[0] * k2, a[1] * k1 + bb[1] * k2, a[2] * k1 + bb[2] * k2, a[3] * k1 + bb[3] * k2];
}
function qangle(a, b) { const d = Math.min(1, Math.abs(a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3])); return 2 * Math.acos(d); }

/* 고리로 잇기: n+1 장(마지막은 한 바퀴 뒤)을 받아 n 장으로. 끝과 처음의 어긋남을 램프로 지운다 */
function closeLoop(F, D, n) {
  const out = new Float64Array(n * D);
  for (let i = 0; i < n; i++) {
    const u = i / n;
    for (let o = 0; o < D; o += 10) {
      for (const k of [0, 1, 2, 7, 8, 9]) out[i * D + o + k] = F[i * D + o + k] - u * (F[n * D + o + k] - F[o + k]);
      const q0 = [F[o + 3], F[o + 4], F[o + 5], F[o + 6]], qN = [F[n * D + o + 3], F[n * D + o + 4], F[n * D + o + 5], F[n * D + o + 6]];
      const qi = [F[i * D + o + 3], F[i * D + o + 4], F[i * D + o + 5], F[i * D + o + 6]];
      const d = qmul(qN, qconj(q0)), r = qconj(qslerp([0, 0, 0, 1], d, u)), q = qnorm(qmul(r, qi));
      out[i * D + o + 3] = q[0]; out[i * D + o + 4] = q[1]; out[i * D + o + 5] = q[2]; out[i * D + o + 6] = q[3];
    }
  }
  return out;
}

/* ---------- 열쇠 줄이기 (Ramer-Douglas-Peucker) ---------- */
function reduce(times, vals, comp, err) {
  // vals: 장면마다 comp 개(돌림이면 4). err(i, j, k): k 번째 장면을 i, j 의 이음으로 그렸을 때의 어긋남
  const n = times.length, keep = new Uint8Array(n); keep[0] = keep[n - 1] = 1;
  (function rec(i, j) {
    if (j - i < 2) return; let b = -1, bm = 0;
    for (let k = i + 1; k < j; k++) { const e = err(i, j, k); if (e > bm) { bm = e; b = k; } }
    if (b >= 0 && bm > 1) { keep[b] = 1; rec(i, b); rec(b, j); }
  })(0, n - 1);
  return keep;
}

/* 한 마디의 한 갈래(자리, 돌림, 크기)의 열쇠 만들기. 닫힌 고리라 끝에 처음을 한 번 더 둔다 */
function track(F, D, n, node, path, dur, tol) {
  const comp = path === "rotation" ? 4 : 3, o = node * 10 + (path === "rotation" ? 3 : path === "scale" ? 7 : 0);
  const times = [], vals = [];
  for (let i = 0; i <= n; i++) { const r = i === n ? 0 : i; times.push(i === n ? dur : dur * i / n); for (let k = 0; k < comp; k++) vals.push(F[r * D + o + k]); }
  const v = i => vals.slice(i * comp, i * comp + comp);
  const err = (i, j, k) => {
    const u = (times[k] - times[i]) / (times[j] - times[i]), a = v(i), b = v(j), c = v(k);
    if (path === "rotation") return qangle(c, qslerp(a, b, u)) / tol;
    let s = 0; for (let m = 0; m < 3; m++) { const x = a[m] + (b[m] - a[m]) * u - c[m]; s += x * x; } return Math.sqrt(s) / tol;
  };
  const keep = reduce(times, vals, comp, err), tt = [], vv = [];
  for (let i = 0; i <= n; i++) if (keep[i]) { tt.push(Math.round(times[i] * 1e5) / 1e5); for (let k = 0; k < comp; k++) vv.push(Math.round(vals[i * comp + k] * 1e6) / 1e6); }
  return { times: tt, values: vv };
}

/* ---------- 모형 한 개 ---------- */
const MODES = ["idle", "feed", "alert", "move", "rest", "fly"];
const FPS = { idle: 12, feed: 12, alert: 12, rest: 12, move: 24, fly: 0 };       // fly 는 한 바퀴를 24장으로

function bakeSimple(id, stage) {
  const make = () => GD_SIMPLE.make(id, { stage: stage || 3 });
  const base = collect(make().group), objs0 = base.objs, size = (() => { const m = make(); return Math.max(m.height || 0, m.length || 0, m.width || 0, 0.05); })();
  const w = weights(base, size), D = base.objs.length * 10;
  const info = make();
  const tolRot = 0.0045, tolPos = Math.max(size * 0.002, 0.00005), tolScl = 0.004;
  const clips = {}, raw = {};

  for (const mode of MODES) {
    if (mode === "fly" && info.kind !== "bird") continue;      // 날기는 새만
    // 자취: 보통은 60장, 날기는 480장. 처음부터 오래 돌린다
    const fly = mode === "fly", dtT = fly ? 1 / 480 : 1 / 60, nT = fly ? 480 * 8 : 60 * 48, warm = 5;
    const tr = run(make, mode, 0, dtT, nT, warm);
    let win;
    if (fly) win = findWindow(tr.F, D, nT, dtT, w, 480, 0.04, 1.6, 1.15, 1, 2);
    else if (mode === "move" && info.kind !== "plant") win = findWindow(tr.F, D, nT, dtT, w, 60 * 12, 0.3, 3.6, 1.25, 1, 3);    // 걸음 한 바퀴. 풀은 걷지 않으니 아래의 느린 몸짓과 같게
    else win = findWindow(tr.F, D, nT, dtT, w, 60 * 12, 3.0, 9.0, 1.0, 3, 6);
    if (!win) throw new Error(id + " " + mode + ": 닮은 창을 못 찾음");
    const Tw = win.j * dtT, t0 = win.t0f * dtT;
    const N = fly ? 24 : Math.max(4, Math.round(Tw * FPS[mode])), dtc = Tw / N;
    const fr = run(make, mode, t0, dtc, N + 1, warm);
    raw[mode] = { F: closeLoop(fr.F, D, N), N, dur: Tw, t0, err: win.err };
  }

  // 쉬는 모습(기본 자세)은 idle 의 첫 장면
  const rest = raw.idle.F.subarray(0, D);
  const nodes = base.nodes;
  for (let i = 0; i < nodes.length; i++) {
    const b = i * 10; nodes[i].t = Array.from(rest.subarray(b, b + 3)); nodes[i].r = Array.from(rest.subarray(b + 3, b + 7)); nodes[i].s = Array.from(rest.subarray(b + 7, b + 10));
  }

  // 어떤 몸짓에서든 쉬는 모습과 다른 마디의 갈래만 열쇠를 둔다(모든 몸짓에 같은 갈래를 넣어, 섞을 때 어긋나지 않게)
  const used = new Set();
  for (const mode in raw) {
    const { F, N } = raw[mode];
    for (let i = 0; i < nodes.length; i++) for (const [path, o, tol, cnt] of [["translation", 0, tolPos, 3], ["rotation", 3, tolRot, 4], ["scale", 7, tolScl, 3]]) {
      let dev = 0;
      for (let f = 0; f < N; f++) {
        if (path === "rotation") dev = Math.max(dev, qangle([F[f * D + i * 10 + 3], F[f * D + i * 10 + 4], F[f * D + i * 10 + 5], F[f * D + i * 10 + 6]], nodes[i].r));
        else { let s = 0; for (let k = 0; k < 3; k++) { const x = F[f * D + i * 10 + o + k] - rest[i * 10 + o + k]; s += x * x; } dev = Math.max(dev, Math.sqrt(s)); }
      }
      if (dev > tol) used.add(i + ":" + path);
    }
  }
  const tracks = {};
  for (const mode in raw) {
    const { F, N, dur } = raw[mode], list = [];
    for (const key of used) {
      const [i, path] = key.split(":"), node = +i, tol = path === "rotation" ? tolRot : path === "translation" ? tolPos : tolScl;
      const tk = track(F, D, N, node, path, dur, tol);
      list.push({ node, path, times: tk.times, values: tk.values });
    }
    clips[mode] = { duration: Math.round(dur * 1e5) / 1e5, tracks: list };
  }
  return { id, stage: stage || 0, kind: info.kind, height: info.height, length: info.length, width: info.width, tris: info.tris, nodes, meshes: base.meshes, clips };
}

/* ---------- 냇가 물고기 ----------
   stream_fish.js 는 매 장면 몸의 점을 옮긴다: x += A * e(s) * sin(5.2 s - ph) - A * .08 * sin(-ph)
   sin(5.2 s - ph) = sin(5.2 s) cos(ph) - cos(5.2 s) sin(ph) 이므로, 두 모양 키(몸 따라 흔들림 둘)의 무게를 cos, sin 으로 돌리면 같은 움직임이 된다.
   몸짓마다 진동수 fq 와 크기 amp 는 stream_fish.js 의 update 에 있는 값이다. 한 바퀴 2π/fq 가 한 토막. */
const FISH_MODES = {   // [fq, amp, pitch]
  idle: [4.5, 0.45, 0], alert: [2.5, 0.15, 0], feed: [6, 0.45, -0.35], rest: [2, 0.2, 0], move: [11, 1, 0]
};
function bakeFish(id, opts) {
  const F = GD_FISH, S = F.species[id];
  // make() 는 처음 모양을 만든 직후 update(0,0,'idle')로 몸을 한 번 흔들고, 그 처음 위상 ph 를 Math.random() 으로 잡는다(웹 판은 물고기마다 달라 보이게).
  // 구울 때는 random 을 0으로 눌러 위상을 0으로 고정하고, 그 한 번의 흔들림(x += A e(s) sin(5.2 s), A = .06 * .5)을 되돌려 안 흔들린 모양을 얻는다
  const rnd = Math.random; Math.random = () => 0;
  let m; try { m = F.make(id, opts || {}); } finally { Math.random = rnd; }
  const geo = m.mesh.geometry, P = geo.attributes.position, n = P.count;
  const rest = Float32Array.from(P.array);
  for (let i = 0; i < n; i++) { const s0 = 0.5 - rest[i * 3 + 2], e0 = 0.08 + 0.92 * s0 * s0; rest[i * 3] -= 0.03 * e0 * Math.sin(s0 * 5.2); }
  // 위치별 몸 따라의 자리 s (머리 끝 0, 꼬리자루 1)
  const s = new Float32Array(n); for (let i = 0; i < n; i++) s[i] = 0.5 - rest[i * 3 + 2];
  const k1 = new Array(n * 3).fill(0), k2 = new Array(n * 3).fill(0);
  for (let i = 0; i < n; i++) {
    const e = 0.08 + 0.92 * s[i] * s[i];
    // x 의 어긋남 = .06 * amp * (cos(ph) * e sin(5.2 s) + sin(ph) * (-e cos(5.2 s) + .08))
    k1[i * 3] = 0.06 * e * Math.sin(s[i] * 5.2);
    k2[i * 3] = 0.06 * (-e * Math.cos(s[i] * 5.2) + 0.08);
  }
  const ps = Array.from(rest), cs = Array.from(geo.attributes.color.array), ns = Array.from(geo.attributes.normal.array), ix = Array.from(geo.index.array);
  const mat = m.mesh.material;
  const clips = {};
  for (const mode in FISH_MODES) {
    const [fq, amp, pit] = FISH_MODES[mode], dur = 2 * PI / fq, N = 24, times = [], w = [], rot = [];
    for (let f = 0; f <= N; f++) {
      const ph = 2 * PI * f / N;
      times.push(dur * f / N); w.push(amp * Math.cos(ph), amp * Math.sin(ph));
      // 먹을 때 코를 숙인다: 메시의 x 돌림(-pit). 위의 pit 은 한 몸짓의 목표값이라 가만히 둔다
      const q = new T.Quaternion().setFromAxisAngle(new T.Vector3(1, 0, 0), -pit); rot.push(q.x, q.y, q.z, q.w);
    }
    clips[mode] = { duration: Math.round(dur * 1e5) / 1e5, times: times.map(x => Math.round(x * 1e5) / 1e5), weights: w.map(x => Math.round(x * 1e6) / 1e6), rotation: rot.map(x => Math.round(x * 1e6) / 1e6) };
  }
  const ys = [], zs = []; for (let i = 0; i < n; i++) { ys.push(rest[i * 3 + 1]); zs.push(rest[i * 3 + 2]); }
  return {
    id, kind: "fish", real: m.real, height: m.height, length: m.length, width: m.width, tris: ix.length / 3,
    rough: S.rough, metal: S.metal, scale: m.real,
    pos: round(ps, 6), col: round(cs, 5), nrm: round(ns, 4), idx: ix, k1: round(k1, 6), k2: round(k2, 6), clips
  };
}

/* 닮은 창을 고른 까닭을 보려는 점검용: T 마다의 가장 작은 어긋남 */
function debugWindow(id, mode, stage) {
  const make = () => GD_SIMPLE.make(id, { stage: stage || 3 }), m0 = make(), base = { objs: listObjs(m0.group) }, D = base.objs.length * 10;
  const size = Math.max(m0.height || 0, m0.length || 0, m0.width || 0, 0.05), w = weights(base, size), dtT = 1 / 60, nT = 60 * 48;
  const tr = run(make, mode, 0, dtT, nT, 5), out = [];
  for (let j = 6; j <= 240; j += 2) { let b = Infinity; for (let a = 0; a < 720; a += 3) b = Math.min(b, dist2(tr.F, D, w, a, a + j)); out.push([+(j * dtT).toFixed(3), +b.toFixed(6)]); }
  return out;
}

window.__bake = {
  debugWindow,
  ids: () => GD_SIMPLE.ids.slice(),
  fishIds: () => GD_FISH.ids.slice(),
  isPlant: id => ["rugosa", "reed", "suaeda", "spartina"].includes(id),
  simple: bakeSimple,
  fish: bakeFish
};
})();
