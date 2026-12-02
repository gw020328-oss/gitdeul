/* 깃들 데모: 그림 방향 시험 찍기 (GD-40 그림 방향, 첫 토막)
   블렌더로 만든 새 물건(models/props_field.js)이 게임의 빛 안에서 어떻게 보이는지, 지금 물건과 같은 자리에서 견준다.
   함께 쓰는 파일(world3d.js 등)은 고치지 않는다. 게임을 띄운 뒤 쪽 안에서만 바꾼다.
   - 지금 물건(둘레의 곤포 사일리지, 전봇대, 잎 진 나무, 탐조대, 소나무)을 잠시 숨기고(인스턴스의 크기를 0 으로),
     같은 자리에 새 물건을 놓는다. 크기는 지금 물건의 키에 맞춘다.
   - '흩뿌림'은 그 위에 작은 것(마른 풀 포기, 작은 돌, 덤불, 갈대 포기)을 땅에 흩뿌린 모습이다. 둘째 토막에서 넣을 것의 맛보기다.
   - 스스로 작은 파일 서버를 띄운다(따로 서버가 없어도 된다). three.js 는 index.html 대로 CDN 에서 받는다.

   node demo/tools/art_shots.js <남길 폴더> [--q=mid] [--gpu=1] [--bench=1] [--set=crane]
   --set=crane: 두루미의 깃털 무늬 그림을 떼고 큰 빛깔 덩이로 옮긴 맛보기(그림 방향의 길 가). 가까이와 게임 거리에서 지금과 나란히.
   찍는 것: 겨울 들녘, 낮(0.40)과 해 질 녘(0.72), 세 자리(판 가장자리에서 바깥, 둘레에서 판, 탐조대 옆) x 지금, 새 물건, 새 물건과 흩뿌림. */
const fs = require('fs'), path = require('path'), os = require('os'), http = require('http'), { spawn } = require('child_process');
const ROOT = path.resolve(__dirname, '..', '..');      // game/

function serve() {
  const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css', '.json': 'application/json', '.png': 'image/png' };
  const srv = http.createServer((q, r) => {
    const p = path.join(ROOT, decodeURIComponent(q.url.split('?')[0].split('#')[0]));
    if (!p.startsWith(ROOT) || !fs.existsSync(p) || fs.statSync(p).isDirectory()) { r.writeHead(404); return r.end(); }
    r.writeHead(200, { 'Content-Type': types[path.extname(p)] || 'application/octet-stream' }); fs.createReadStream(p).pipe(r);
  });
  return new Promise(res => srv.listen(0, '127.0.0.1', () => res(srv)));
}

const PRELUDE = `(() => {
  const mb = a => () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  let game = mb(12345); const lib = mb(999);
  Math.random = function () { const l = (new Error().stack || '').split('\\n')[2] || ''; return /\\/three@/.test(l) ? lib() : game(); };
  window.__seed = n => { game = mb(n); };
  window.__realRaf = window.requestAnimationFrame.bind(window);
  window.__raf = []; window.requestAnimationFrame = cb => { window.__raf.push(cb); return window.__raf.length; };
  window.__tick = () => { const q = window.__raf.splice(0); for (const cb of q) { if (cb.name === 'frame') window.__raf.push(cb); else cb(performance.now()); } };
  try { localStorage.clear(); } catch (e) { }
})();`;

const HELPER = `(() => {
  const T = window.__gdT = {}, CFG = GD.CFG, W3 = GD.w3, WK = GD.walk;
  const css = document.createElement('style'); css.textContent = 'body>*:not(canvas){display:none !important}'; document.head.appendChild(css);
  const step0 = GD.step; GD.step = dt => { __tick(); step0(dt); };
  T.quiet = () => { let n = 40; while (GD.ui.modalOpen() && n--) GD.ui.close(); GD.sim.paused = false; };
  T.run = (sec, dt) => { dt = dt || .05; for (let t = 0; t < sec - 1e-6; t += dt) { GD.step(dt); T.quiet(); } };
  T.zone = id => { __seed(1000 + id.length * 7 + id.charCodeAt(0)); if (GD.S.zone !== id) GD.sim.setZone(id); T.quiet(); GD.dev.nextMorning(1); T.quiet(); };
  T.time = frac => { __seed(Math.round(frac * 1000) + 7); GD.setMode('tend', true); GD.S.clock = frac * CFG.dayLen; T.run(9); };
  T.stand = (x, z, yaw, pitch) => { GD.setMode('walk', true); if (WK.setBinoc) WK.setBinoc(false); WK.pos.x = x; WK.pos.z = z; WK.yaw = yaw; WK.pitch = pitch; WK.eyeY = Math.max(W3.sample(x, z), GD.vis.WL) + CFG.walk.eye; GD.step(0); GD.step(0); };
  T.look = (x, z, tx, tz, pitch) => T.stand(x, z, Math.atan2(x - tx, z - tz), pitch);
  const A = () => W3.field.view;
  T.views = {
    edgeOut: () => { const a = A(), r = W3.zoneR - .55; T.stand(Math.cos(a) * r, Math.sin(a) * r, Math.atan2(-Math.cos(a), -Math.sin(a)), -.03); },
    fieldIn: () => { const a = A(), r = W3.zoneR * 2.3; T.stand(Math.cos(a) * r, Math.sin(a) * r, Math.atan2(Math.cos(a), Math.sin(a)), -.1); },
    nearHide: () => { const h = W3.field.hides[0], d = Math.hypot(h.x, h.z), ux = h.x / d, uz = h.z / d, px = -uz, pz = ux;      // 탐조대 옆 비스듬히
      T.look(h.x + px * 2.4 - ux * 1.2, h.z + pz * 2.4 - uz * 1.2, h.x, h.z, -.06); }
  };
  T.present = () => new Promise(r => __realRaf(() => __realRaf(() => r(1))));
})();`;

// 지금 물건을 숨기고 같은 자리에 새 물건을 놓는다
const ART = `(() => {
  const A = window.__art = {}, W3 = GD.w3, G = W3.G, PR = GD.props, MU = PR.MU, WL = GD.vis.WL;
  const _m = new THREE.Matrix4(), _p = new THREE.Vector3(), _q = new THREE.Quaternion(), _s = new THREE.Vector3(), _e = new THREE.Euler(), ZERO = new THREE.Matrix4().makeScale(0, 0, 0);
  const saved = []; let group = null;
  const hide = (m, i) => { m.getMatrixAt(i, _m); saved.push([m, i, _m.clone()]); m.setMatrixAt(i, ZERO); m.instanceMatrix.needsUpdate = true; };
  A.restore = () => { for (const [m, i, M] of saved) { m.setMatrixAt(i, M); m.instanceMatrix.needsUpdate = true; } saved.length = 0; if (group) { group.parent.remove(group); group = null; } A.count = {}; };
  const lin = c => c <= .04045 ? c / 12.92 : Math.pow((c + .055) / 1.055, 2.4);
  function put(id, list, parent) {
    if (!list.length) return;
    const m = new THREE.InstancedMesh(PR.geo('field', id), PR.material(), list.length);
    list.forEach((t, i) => { _p.set(t[0], t[1], t[2]); _q.setFromEuler(_e.set(0, t[3], 0)); _s.setScalar(MU * (t[4] || 1)); _m.compose(_p, _q, _s); m.setMatrixAt(i, _m); });
    m.castShadow = parent !== W3.FAR; m.receiveShadow = true; m.frustumCulled = false; (parent || group).add(m);
    A.count[id] = (A.count[id] || 0) + list.length; A.tris += list.length * PR.info('field', id).tris;
  }
  const meshes = () => { const o = []; [W3.FBIG, W3.LAND, W3.FAR].forEach(par => par.children.forEach(m => { if (m.isInstancedMesh) o.push([par, m]); })); return o; };
  const each = (m, f) => { for (let i = 0; i < m.count; i++) { m.getMatrixAt(i, _m); _m.decompose(_p, _q, _s); f(i, _p, _q, _s); } };
  const key = (x, z) => Math.round(x * 100) + ',' + Math.round(z * 100);
  const ground = (x, z) => W3.sample(x, z) - .012;
  A.replace = () => {
    A.restore(); group = new THREE.Group(); W3.scene.add(group); A.count = {}; A.tris = 0;
    const L = meshes(), pines = {}, pinesFar = [], pinesNear = [], trunks = {}, poles = [], bales = [], bare = [];
    // 1. 소나무: 꼭대기(tip)가 하나씩 있다. 줄기와 가지는 같은 x, z 에 놓여 있다
    for (const [par, m] of L) if (m.geometry === G.cone) each(m, (i, p, q, s) => { pines[key(p.x, p.z)] = 1; (par === W3.FAR ? pinesFar : pinesNear).push([p.x, 0, p.z, 0, (p.y - ground(p.x, p.z) + s.y) / (6.66 * MU)]); hide(m, i); });
    for (const [par, m] of L) if (m.geometry === G.branch || (m.geometry === G.cyl && par !== W3.FBIG)) each(m, (i, p) => { if (pines[key(p.x, p.z)]) hide(m, i); });
    // 2. 둘레의 큰 것(FBIG): 전봇대, 잎 진 나무, 곤포 사일리지
    for (const [par, m] of L) {
      if (par !== W3.FBIG) continue;
      const ca = m.instanceColor && m.instanceColor.array;
      if (m.geometry === G.cyl) each(m, (i, p, q, s) => { const r = ca[i * 3], b = ca[i * 3 + 2], up = Math.abs(q.w) > .999; if (!up) return; if (r > .25 && Math.abs(r - b) < .04) poles.push([p.x, p.z, s.y]); else bare.push([p.x, p.z, s.y]); trunks[key(p.x, p.z)] = 1; });
      if (m.geometry === G.bale && m.material.roughness < .6) each(m, (i, p, q, s) => { if (s.x > 0) { bales.push([p.x, p.z]); hide(m, i); } });
    }
    for (const [par, m] of L) if (par === W3.FBIG && m.geometry === G.cyl) each(m, (i, p) => { if (trunks[key(p.x, p.z)]) hide(m, i); });
    // 3. 상자: 전봇대의 팔과 탐조대의 널. 먼 마을의 집과 전깃줄은 남긴다
    const hd = W3.field.hides;
    for (const [par, m] of L) if (par === W3.FBIG && m.geometry === G.box) each(m, (i, p, q, s) => {
      if (s.z > .5 && s.x < .01) return;      // 전깃줄
      if (poles.some(o => Math.hypot(o[0] - p.x, o[1] - p.z) < .02) || hd.some(h => Math.hypot(h.x - p.x, h.z - p.z) < .75)) hide(m, i);
    });
    const r = (n => () => (n = (n * 16807) % 2147483647) / 2147483647)(7);
    put('power_pole', poles.map(o => [o[0], ground(o[0], o[1]), o[1], W3.field.A + Math.PI / 2, o[2] / (8 * MU)]));
    put('bare_tree', bare.map(o => [o[0], ground(o[0], o[1]), o[1], r() * 6.28, o[2] / (.95 * 6.1 * MU)]));
    put('bale_wrap', bales.map(o => [o[0], ground(o[0], o[1]), o[1], r() * 6.28, 1]));
    put('bird_hide', hd.map(h => [h.x, ground(h.x, h.z) + .01, h.z, Math.atan2(-h.x, -h.z), 1]));
    put('snow_pine', pinesNear.map(o => [o[0], ground(o[0], o[2]), o[2], r() * 6.28, o[4]]));
    put('snow_pine', pinesFar.map(o => [o[0], ground(o[0], o[2]), o[2], r() * 6.28, o[4]]));
    return A.count;
  };
  // 작은 것을 땅에 흩뿌린다(맛보기). 판 안(칸)은 건드리지 않는다
  A.scatter = (n) => {
    if (!group) A.replace();
    const r = (k => () => (k = (k * 16807) % 2147483647) / 2147483647)(11), R = W3.field.R, zr = W3.zoneR, out = { grass_tuft: [], stone_small: [], bush: [], reed_clump: [], straw_stack: [], fence: [] };
    const ok = (x, z) => { const d = Math.hypot(x, z); return d > zr + .15 && d < R && W3.sample(x, z) > WL + .02 && !W3.onPath(x, z); };
    // 보는 자리 가까이에는 큰 것을 두지 않는다(사진기를 가리지 않게)
    const eyes = Object.keys(__gdT.views).map(v => { __gdT.views[v](); return [GD.walk.pos.x, GD.walk.pos.z]; }), near = (x, z, d) => eyes.some(e => Math.hypot(e[0] - x, e[1] - z) < d);
    for (let i = 0; i < n; i++) {
      const a = r() * 6.283, d = zr + .2 + Math.pow(r(), .8) * (R - zr), x = Math.cos(a) * d, z = Math.sin(a) * d; if (!ok(x, z)) continue;
      const u = r(), wet = W3.sample(x, z) < WL + .07;
      if (wet && r() < .5) { if (!near(x, z, 1.4)) out.reed_clump.push([x, ground(x, z), z, r() * 6.28, .7 + r() * .4]); }
      else if (u < .86) { if (near(x, z, .3)) continue; for (let k = 0; k < 3; k++) { const xx = x + (r() - .5) * .3, zz = z + (r() - .5) * .3; if (ok(xx, zz)) out.grass_tuft.push([xx, ground(xx, zz), zz, r() * 6.28, .45 + r() * .45]); } }
      else if (u < .975) { if (!near(x, z, .5)) out.stone_small.push([x, ground(x, z) + .01, z, r() * 6.28, .5 + r() * .9]); }
      else if (!near(x, z, 1.8)) out.bush.push([x, ground(x, z), z, r() * 6.28, .45 + r() * .4]);
    }
    // 낟가리 몇 개를 논 가운데에 무리로
    for (let g = 0; g < 4; g++) { const a = W3.field.A + 2.4 + g * 1.3, d = zr + 2.2 + g * .9; for (let k = 0; k < 3; k++) { const x = Math.cos(a) * d + (r() - .5) * .9, z = Math.sin(a) * d + (r() - .5) * .9; if (ok(x, z) && !near(x, z, 2.2)) out.straw_stack.push([x, ground(x, z), z, r() * 6.28, .9 + r() * .2]); } }
    for (const id in out) put(id, out[id]);
    return A.count;
  };
})();`;


// 두루미 맛보기(--set=crane): 깃털 무늬 그림을 떼고 큰 빛깔 덩이(꼭짓점 빛깔)로 옮긴다. 모양과 움직임(자세 섞기)은 그대로
const CRANE = `(() => {
  const C = window.__crane = {}, W3 = GD.w3, WK = GD.walk, A = GD.actors, CFG = GD.CFG, T = window.__gdT;
  T.stage = (sp, st) => { GD.S.met[sp] = true; GD.S.comfort[sp] = st === 3 ? 100 : st === 2 ? 60 : 10; };
  T.place = (sp, tile) => { const Z = GD.S.z[GD.S.zone]; const ks = Object.keys(Z.tiles).filter(k => Z.tiles[k] === tile).sort((p, q) => { const a = GD.hex.centerK(p), b = GD.hex.centerK(q); return Math.hypot(b[0], b[1]) - Math.hypot(a[0], a[1]); }); if (!ks.length) return false; Z.here[sp] = { cell: ks[0] }; return true; };
  T.away = () => { GD.setMode('walk', true); const r = W3.zoneR + 3; for (let k = 0; k < 12; k++) { const x = Math.cos(k * .52) * r, z = Math.sin(k * .52) * r; if (WK.canStand(x, z) && WK.clear(x, z)) { WK.pos.x = x; WK.pos.z = z; break; } } T.run(4.5); };
  const ray = new THREE.Raycaster();
  const seen = (eye, b) => { const t = new THREE.Vector3(b.x, b.obj.position.y + (b.size || .3) * .5, b.z), d = t.clone().sub(eye), l = d.length(); ray.set(eye, d.normalize()); ray.far = l - .1; return !ray.intersectObjects([W3.OBJ, W3.LAND, W3.FBIG], true).some(h => !h.object.isInstancedMesh); };
  T.aim = (sp, dist) => {
    const ms = A.list.filter(a => a.sp === sp && !a.gone); if (!ms.length) return false;
    const cx = ms.reduce((s, a) => s + a.x, 0) / ms.length, cz = ms.reduce((s, a) => s + a.z, 0) / ms.length;
    GD.setMode('walk', true);
    for (let k = 0; k < 48; k++) {
      const ang = 1.2 + (k % 16) * .392 * (k % 2 ? 1 : -1) / 2, x = cx + Math.sin(ang) * dist, z = cz + Math.cos(ang) * dist;
      if (!WK.canStand(x, z) || !WK.clear(x, z)) continue;
      WK.pos.x = x; WK.pos.z = z; WK.eyeY = Math.max(W3.sample(x, z), GD.vis.WL) + CFG.walk.eye;
      const eye = new THREE.Vector3(x, WK.eyeY, z); if (!ms.every(a => seen(eye, a))) continue;
      WK.yaw = Math.atan2(x - cx, z - cz); WK.pitch = Math.atan2(ms[0].obj.position.y + .2 - WK.eyeY, dist); GD.step(0); return true;
    }
    return false;
  };
  const mesh = () => { let m = null; A.list.filter(a => a.sp === 'crane' && !a.gone).forEach(a => a.obj.traverse(o => { if (!m && o.isMesh && o.morphTargetInfluences) m = o; })); return m; };
  C.mesh = mesh;
  C.info = () => JSON.stringify(A.list.filter(a => a.sp === 'crane').map(a => { const o = []; a.obj.traverse(x => { if (x.isMesh) o.push([x.material.type, Object.keys(x.material).filter(k => /map/i.test(k) && x.material[k]).join('|'), x.material.uuid.slice(0, 6), !!x.geometry.attributes.uv]); }); return { gone: a.gone, meshy: !!a.meshy, o: o.slice(0, 4) }; }));
  C.convert = (k) => {
    const m = mesh(); if (!m) return 'no crane';
    if (C.done) { const mt = m.material; mt.map = null; mt.vertexColors = true; mt.roughness = .9; mt.needsUpdate = true; return C.done; }
    const g = m.geometry, mat = m.material, img = mat.map.image, cv = document.createElement('canvas'); cv.width = cv.height = 512;
    const cx = cv.getContext('2d'); cx.drawImage(img, 0, 0, 512, 512); const px = cx.getImageData(0, 0, 512, 512).data;
    const uv = g.attributes.uv, n = uv.count, col = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) { const u = Math.min(511, Math.max(0, Math.round(uv.getX(i) * 511))), v = Math.min(511, Math.max(0, Math.round(uv.getY(i) * 511))), o = (v * 512 + u) * 4; col[i * 3] = px[o] / 255; col[i * 3 + 1] = px[o + 1] / 255; col[i * 3 + 2] = px[o + 2] / 255; }
    // 네 덩이로 나눈다: 붉은 정수리, 흰 몸, 검은 목과 날개 끝, 그 밖(부리와 다리)은 회갈색
    const lab = new Int32Array(n);
    for (let i = 0; i < n; i++) { const r = col[i * 3], g2 = col[i * 3 + 1], b2 = col[i * 3 + 2], l = .3 * r + .59 * g2 + .11 * b2; lab[i] = (r - g2 > .15 && r > .3) ? 3 : l > .5 ? 0 : l < .2 ? 1 : 2; }
    const cen = [[.9, .9, .9], [.04, .04, .04], [.45, .42, .36], [.7, .1, .1]];
    // 잔무늬 지우기: 이웃 꼭짓점의 덩이를 따라간다(자리가 같은 꼭짓점은 하나로 본다)
    const P = g.attributes.position, key = i => Math.round(P.getX(i) * 4000) + ',' + Math.round(P.getY(i) * 4000) + ',' + Math.round(P.getZ(i) * 4000);
    const weld = new Int32Array(n), ids = {}; for (let i = 0; i < n; i++) { const kk = key(i); if (ids[kk] === undefined) ids[kk] = i; weld[i] = ids[kk]; }
    const nb = {}, idx = g.index.array; for (let t = 0; t < idx.length; t += 3) for (let a = 0; a < 3; a++) for (let b = 0; b < 3; b++) if (a !== b) { const p = weld[idx[t + a]], q = weld[idx[t + b]]; (nb[p] = nb[p] || new Set()).add(q); }
    let L = new Int32Array(n); for (let i = 0; i < n; i++) L[i] = lab[weld[i]];
    for (let it = 0; it < 3; it++) { const L2 = L.slice(); for (const p in nb) { const c = new Array(k).fill(0); c[L[p]] += 2.5; nb[p].forEach(q => c[L[q]]++); let b = 0; for (let j = 1; j < k; j++) if (c[j] > c[b]) b = j; L2[p] = b; } for (let i = 0; i < n; i++) L2[i] = L2[weld[i]]; L = L2; }
    const hex = h => [parseInt(h.slice(1, 3), 16) / 255, parseInt(h.slice(3, 5), 16) / 255, parseInt(h.slice(5, 7), 16) / 255];
    const out = [hex('#F0EBE2'), hex('#2F2C33'), hex('#8E877C'), hex('#C2453A')];        // 따뜻한 흰빛, 먹빛, 회갈색, 단정의 붉은빛
    const toLin = x => x <= .04045 ? x / 12.92 : Math.pow((x + .055) / 1.055, 2.4), cl = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) { const c = out[L[i]]; cl[i * 3] = toLin(c[0]); cl[i * 3 + 1] = toLin(c[1]); cl[i * 3 + 2] = toLin(c[2]); }
    g.setAttribute('color', new THREE.BufferAttribute(cl, 3));
    C.saved = { map: mat.map, rough: mat.roughness }; mat.map = null; mat.vertexColors = true; mat.roughness = .9; mat.color.setRGB(1, 1, 1); mat.needsUpdate = true;
    const cnt = new Array(k).fill(0); for (let i = 0; i < n; i++) cnt[L[i]]++;
    return (C.done = JSON.stringify({ verts: n, groups: cen.map((c, j) => ({ from: c.map(x => +x.toFixed(2)), to: out[j].map(x => +x.toFixed(2)), share: +(cnt[j] / n).toFixed(3) })) }));
  };
  C.restore = () => { const m = mesh(); if (!m || !C.saved) return; const mat = m.material; mat.map = C.saved.map; mat.vertexColors = false; mat.roughness = C.saved.rough; mat.needsUpdate = true; };
})();`;

function launch(size) {
  const bin = process.env.CHROME || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'gd-art-'));
  const proc = spawn(bin, ['--headless=new', '--remote-debugging-port=0', '--user-data-dir=' + dir, '--no-first-run', '--no-default-browser-check', '--hide-scrollbars', '--mute-audio',
    '--window-size=' + size.join(','), '--force-device-scale-factor=1', '--enable-gpu', '--ignore-gpu-blocklist', '--use-angle=metal', '--enable-unsafe-webgpu', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
  return new Promise((res, rej) => {
    let buf = ''; const to = setTimeout(() => rej(new Error('Chrome 이 뜨지 않는다')), 20000);
    proc.stderr.on('data', d => { buf += d; const m = buf.match(/DevTools listening on (ws:\/\/\S+)/); if (m) { clearTimeout(to); res({ proc, ws: m[1], dir }); } });
    proc.on('exit', c => rej(new Error('Chrome 이 끝났다 ' + c)));
  });
}
function cdp(wsUrl) {
  return new Promise((res, rej) => {
    const ws = new WebSocket(wsUrl), wait = {}, subs = []; let id = 0;
    ws.onerror = () => rej(new Error('CDP 연결 실패'));
    ws.onmessage = ev => { const m = JSON.parse(ev.data); if (m.id && wait[m.id]) { const w = wait[m.id]; delete wait[m.id]; m.error ? w.rej(new Error(m.error.message)) : w.res(m.result); } else if (m.method) subs.forEach(f => f(m)); };
    ws.onopen = () => res({ send: (method, params, sessionId) => new Promise((r, j) => { const i = ++id; wait[i] = { res: r, rej: j }; ws.send(JSON.stringify({ id: i, method, params: params || {}, sessionId })); }), on: f => subs.push(f), close: () => ws.close() });
  });
}

async function main(out, opt) {
  fs.mkdirSync(out, { recursive: true });
  const srv = await serve(), port = srv.address().port, q = opt.q || 'mid', page = opt.gpu ? 'index_gpu.html' : 'index.html';
  const url = 'http://127.0.0.1:' + port + '/demo/' + page + '#auto&notut&q=' + q;
  const size = [1280, 800], ch = await launch(size), c = await cdp(ch.ws), logs = [], record = { url: page, q, shots: [], bench: {} };
  try {
    const { targetId } = await c.send('Target.createTarget', { url: 'about:blank' });
    const { sessionId: S } = await c.send('Target.attachToTarget', { targetId, flatten: true });
    const send = (m, p) => c.send(m, p, S);
    c.on(m => {
      if (m.method === 'Runtime.consoleAPICalled' && /warning|error/.test(m.params.type)) logs.push('[' + m.params.type + '] ' + m.params.args.map(a => a.value !== undefined ? a.value : a.description || '').join(' ').slice(0, 300));
      if (m.method === 'Runtime.exceptionThrown') logs.push('[exception] ' + ((m.params.exceptionDetails.exception || {}).description || m.params.exceptionDetails.text).slice(0, 300));
    });
    await send('Page.enable'); await send('Runtime.enable');
    await send('Emulation.setDeviceMetricsOverride', { width: size[0], height: size[1], deviceScaleFactor: 1, mobile: false });
    await send('Page.addScriptToEvaluateOnNewDocument', { source: PRELUDE });
    const ev = async (expr, awaitPromise) => { const r = await send('Runtime.evaluate', { expression: expr, awaitPromise: !!awaitPromise, returnByValue: true }); if (r.exceptionDetails) throw new Error(((r.exceptionDetails.exception || {}).description || r.exceptionDetails.text) + '\n  ' + expr.slice(0, 200)); return r.result.value; };
    const snap = async name => { await ev('__gdT.present()', true); const r = await send('Page.captureScreenshot', { format: 'png' }); fs.writeFileSync(path.join(out, name + '.png'), Buffer.from(r.data, 'base64')); record.shots.push(name); process.stdout.write('.'); };
    await send('Page.navigate', { url });
    let ok = false;
    for (let i = 0; i < 300 && !ok; i++) { await new Promise(r => setTimeout(r, 200)); ok = await ev('!!(window.GD && GD.step && GD.dev && GD.actors && GD.S && GD.S.started) || (document.getElementById("err") || {}).textContent || false'); }
    if (ok !== true) throw new Error('데모가 뜨지 않는다 ' + ok);
    await ev('GD.actors.ready().then(() => 1)', true);
    // 새 물건과 읽는 쪽을 쪽에 더한다(함께 쓰는 index.html 은 고치지 않는다)
    for (const f of ['models/props_field.js', 'js/props3d.js']) await ev('(async () => { const t = await (await fetch("' + f + '")).text(); (0, eval)(t); return 1; })()', true);
    await ev(HELPER); await ev(ART);
    await ev('__gdT.quiet(); GD.dev.openAll(); __gdT.zone("field"); 1');
    record.gpu = await ev('GD.w3.gpu ? "WebGPURenderer: " + GD.w3.backend : "WebGLRenderer"');
    if (opt.set === 'crane') {        // 두루미 맛보기: 가까이(약 3.5m)와 게임 거리(약 12m), 지금과 빛깔 덩이
      await ev(CRANE);
      await ev('__gdT.time(.40); __gdT.stage("crane", 2); __gdT.place("crane", "paddy"); delete GD.S.z.field.here.stork; GD.actors.sync(); __gdT.run(1.5); __gdT.away(); 1');
      record.craneInfo0 = await ev('__crane.info()');
      for (const [vn, d] of [['1가까이', 1.3], ['2게임거리', 4.4]]) {
        for (const [sn, how] of [['지금', '__crane.restore()'], ['빛깔덩이', 'record']]) {
          if (how === 'record') record.crane = await ev('__crane.convert(' + (opt.k || 4) + ')'); else await ev(how + '; 1');
          await ev('__seed(5); __gdT.aim("crane", ' + d + '); GD.actors.list.filter(a => a.sp === "crane").forEach(a => { a.state = "idle"; a.t = 9; }); __gdT.run(.3); __gdT.aim("crane", ' + d + '); GD.step(0); 1');
          await snap('두루미_' + vn + '_' + sn);
          record.craneInfo = await ev('__crane.info()');
        }
      }
      return;
    }
    for (const [tn, t] of [['낮', .40], ['해질녘', .72]]) {
      await ev('__gdT.time(' + t + '); 1');
      for (const v of ['edgeOut', 'fieldIn', 'nearHide']) {
        for (const [sn, how] of [['1지금', '__art.restore()'], ['2새물건', '__art.replace()'], ['3새물건_흩뿌림', '__art.replace(), __art.scatter(2000)']]) {
          const cnt = await ev('(' + how + ', __gdT.views.' + v + '(), __gdT.run(.2), JSON.stringify(__art.count || {}))');
          await snap(tn + '_' + v + '_' + sn);
          if (opt.bench && tn === '낮' && v === 'edgeOut') record.bench[sn] = await ev('(async () => { await GD.w3.bench(20); return Math.min(await GD.w3.bench(80), await GD.w3.bench(80), await GD.w3.bench(80)); })()', true);
          if (tn === '낮' && v === 'edgeOut') { record.count = record.count || {}; record.count[sn] = JSON.parse(cnt); record.tris = record.tris || {}; record.tris[sn] = await ev('(GD.w3.bench(1), GD.w3.stats().tris)'); }
        }
      }
    }
    await ev('__art.restore(); 1');
  } finally {
    record.logs = logs;
    fs.writeFileSync(path.join(out, '찍은_기록.json'), JSON.stringify(record, null, 1));
    c.close(); ch.proc.kill(); srv.close(); try { fs.rmSync(ch.dir, { recursive: true, force: true }); } catch (e) { }
  }
  console.log('\n찍은 곳:', out, '· 콘솔 경고와 오류', logs.length + '건'); logs.slice(0, 20).forEach(l => console.log('  ' + l));
  if (Object.keys(record.bench).length) console.log('한 장 그리는 시간(ms, 낮, 가장자리에서 바깥):', JSON.stringify(record.bench));
  console.log('세모(낮, 가장자리에서 바깥):', JSON.stringify(record.tris));
}

const args = process.argv.slice(2), opt = {}; const pos = args.filter(a => { const m = a.match(/^--(\w+)=(.*)$/); if (m) opt[m[1]] = m[2]; return !m; });
if (pos.length === 1) main(pos[0], opt).catch(e => { console.error('\n실패:', e.message); process.exit(1); });
else console.log('node demo/tools/art_shots.js <남길 폴더> [--q=mid] [--gpu=1] [--bench=1]');
