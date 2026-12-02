/* 깃들 데모: 화면 찍기와 견주기
   three.js 판을 올리거나 렌더러를 바꿀 때, 같은 자리에서 찍은 화면을 고치기 전과 뒤로 견주려고 만들었다.
   Chrome 을 창 없이 띄워서 데모를 열고, 정해진 차례대로 구역과 때를 옮기며 화면을 PNG 로 남긴다.

   찍기    node demo/tools/shots.js shoot <주소> <남길 폴더> [--q=low,mid,high] [--zones=field,stream,forest,coast] [--size=1280x800] [--bench=1]
   넓은 들 node demo/tools/shots.js shoot <주소> <남길 폴더> --set=open [--snap=mid]
           구역마다 낮에 가꾸는 화면, 판 가장자리에서 바깥, 둘레에서 판, 쌍안경, 탐조대를 찍고(--snap 의 그래픽에서만),
           모든 그래픽에서 가꾸기, 걷기, 가장자리에서 바깥의 한 장 그리는 시간을 잰다. 예전 판에서도 돌아서 전과 뒤를 같은 자리에서 견준다.
   관찰 사진 node demo/tools/shots.js shoot <주소> <남길 폴더> --set=photo [--q=mid]
           겨울 들녘에서 찍는 순간, 별이 매겨진 결과, 사진첩, 도감 표지, 렌즈 사기를 화면 그대로(안내 카드까지) 찍고,
           구역마다 걷는 화면을 사진기를 내린 채와 든 채(망원)로 한 장 그리는 시간을 잰다.
   집 안   node demo/tools/shots.js shoot <주소> <남길 폴더> --set=house [--q=mid]
           겨울 들녘에서 새벽, 낮, 해 질 녘, 밤마다 집 문 앞에 서서 들어가 방을 찍고, 걷기, 문 앞, 방의 한 장 그리는 시간을 잰다.
   견주기  node demo/tools/shots.js diff <폴더 A> <폴더 B> <남길 폴더>

   - 주소는 미리 띄워 둔 서버의 것이다. 예: http://localhost:8765/demo/index.html
   - 구역은 늘 같은 차례로 다 찍어야 견줄 수 있다. 구역을 빼면 날짜가 달라져서 이웃이 다른 자리에 온다.
   - --bench=1 을 붙이면 구역마다 낮 장면을 여러 번 그려서 한 장에 걸리는 시간을 함께 잰다.
   - 난수를 정해 두고 장면을 직접 한 장씩 넘기므로, 같은 코드면 같은 화면이 나온다.
     three.js 가 속에서 쓰는 난수(uuid)는 따로 흘려서, 판이 달라도 게임 쪽 난수가 같게 한다.
   - Chrome 의 자리는 CHROME 환경 변수로 바꿀 수 있다. 다른 것은 내려받지 않는다(node 22 이상).
   - 견주기는 화면마다 평균 차이와 크게 다른 화소의 비율을 적고, A, B, 차이(네 배로 키움)를 나란히 놓은 그림을 만든다. */
const fs = require('fs'), path = require('path'), os = require('os'), zlib = require('zlib'), { spawn } = require('child_process');

/* ================= PNG ================= */
function pngDecode(buf) {
  let p = 8, w = 0, h = 0, ct = 0; const idat = [];
  while (p < buf.length) {
    const len = buf.readUInt32BE(p), type = buf.toString('latin1', p + 4, p + 8), d = buf.subarray(p + 8, p + 8 + len);
    if (type === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); ct = d[9]; if (d[8] !== 8 || (ct !== 2 && ct !== 6) || d[12]) throw new Error('이 PNG 는 읽지 못한다'); }
    else if (type === 'IDAT') idat.push(d);
    p += 12 + len;
  }
  const bpp = ct === 6 ? 4 : 3, raw = zlib.inflateSync(Buffer.concat(idat)), st = w * bpp, out = new Uint8Array(w * h * 3), cur = new Uint8Array(st); let prev = new Uint8Array(st);
  for (let y = 0; y < h; y++) {
    const f = raw[y * (st + 1)], row = raw.subarray(y * (st + 1) + 1, (y + 1) * (st + 1));
    for (let i = 0; i < st; i++) {
      const a = i >= bpp ? cur[i - bpp] : 0, b = prev[i], c = i >= bpp ? prev[i - bpp] : 0; let v = row[i];
      if (f === 1) v += a; else if (f === 2) v += b; else if (f === 3) v += (a + b) >> 1;
      else if (f === 4) { const pa = Math.abs(b - c), pb = Math.abs(a - c), pc = Math.abs(a + b - 2 * c); v += pa <= pb && pa <= pc ? a : pb <= pc ? b : c; }
      cur[i] = v & 255;
    }
    for (let x = 0; x < w; x++) { out[(y * w + x) * 3] = cur[x * bpp]; out[(y * w + x) * 3 + 1] = cur[x * bpp + 1]; out[(y * w + x) * 3 + 2] = cur[x * bpp + 2]; }
    prev.set(cur);
  }
  return { w, h, data: out };
}
const CRC = (() => { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
function crc(buf) { let c = 0xffffffff; for (let i = 0; i < buf.length; i++) c = CRC[(c ^ buf[i]) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }
function pngEncode(w, h, rgb) {
  const raw = Buffer.alloc((w * 3 + 1) * h); for (let y = 0; y < h; y++) Buffer.from(rgb.buffer, rgb.byteOffset + y * w * 3, w * 3).copy(raw, y * (w * 3 + 1) + 1);
  const chunk = (type, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length, 0); b.write(type, 4, 'latin1'); d.copy(b, 8); b.writeUInt32BE(crc(b.subarray(4, 8 + d.length)), 8 + d.length); return b; };
  const ih = Buffer.alloc(13); ih.writeUInt32BE(w, 0); ih.writeUInt32BE(h, 4); ih[8] = 8; ih[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ih), chunk('IDAT', zlib.deflateSync(raw, { level: 6 })), chunk('IEND', Buffer.alloc(0))]);
}

/* ================= 견주기 ================= */
function diffDirs(dirA, dirB, out) {
  fs.mkdirSync(out, { recursive: true });
  const names = fs.readdirSync(dirA).filter(n => n.endsWith('.png') && fs.existsSync(path.join(dirB, n))).sort(), rows = [];
  for (const n of names) {
    const A = pngDecode(fs.readFileSync(path.join(dirA, n))), B = pngDecode(fs.readFileSync(path.join(dirB, n)));
    if (A.w !== B.w || A.h !== B.h) { rows.push({ name: n, note: '크기가 다르다' }); continue; }
    const N = A.w * A.h, a = A.data, b = B.data; let sum = 0, big = 0, sr = 0, sg = 0, sb = 0, la = 0, lb = 0;
    const hw = A.w >> 1, hh = A.h >> 1, sheet = new Uint8Array(hw * 3 * hh * 3), acc = new Float32Array(hw * hh * 9);
    for (let y = 0; y < A.h; y++) for (let x = 0; x < A.w; x++) {
      const i = (y * A.w + x) * 3, dr = b[i] - a[i], dg = b[i + 1] - a[i + 1], db = b[i + 2] - a[i + 2], m = (Math.abs(dr) + Math.abs(dg) + Math.abs(db)) / 3;
      sum += m; if (m > 12) big++; sr += dr; sg += dg; sb += db; la += .3 * a[i] + .59 * a[i + 1] + .11 * a[i + 2]; lb += .3 * b[i] + .59 * b[i + 1] + .11 * b[i + 2];
      if ((x >> 1) < hw && (y >> 1) < hh) { const q = ((y >> 1) * hw + (x >> 1)) * 9; for (let c = 0; c < 3; c++) { acc[q + c] += a[i + c] / 4; acc[q + 3 + c] += b[i + c] / 4; } acc[q + 6] += Math.abs(dr); acc[q + 7] += Math.abs(dg); acc[q + 8] += Math.abs(db); }
    }
    for (let y = 0; y < hh; y++) for (let x = 0; x < hw; x++) { const q = (y * hw + x) * 9; for (let k = 0; k < 3; k++) for (let c = 0; c < 3; c++) sheet[(y * hw * 3 + k * hw + x) * 3 + c] = Math.min(255, acc[q + k * 3 + c]); }
    fs.writeFileSync(path.join(out, n), pngEncode(hw * 3, hh, sheet));
    rows.push({ name: n, mean: sum / N, big: big / N * 100, dr: sr / N, dg: sg / N, db: sb / N, lumA: la / N, lumB: lb / N });
  }
  const f = (v, d) => (v >= 0 && d !== 0 ? ' ' : '') + v.toFixed(d === undefined ? 2 : d);
  const lines = ['화면\t평균 차이(0~255)\t크게 다른 화소(%)\t빨강\t초록\t파랑\t밝기 A\t밝기 B'];
  rows.forEach(r => lines.push(r.note ? r.name + '\t' + r.note : [r.name, f(r.mean), f(r.big, 1), f(r.dr), f(r.dg), f(r.db), f(r.lumA, 1), f(r.lumB, 1)].join('\t')));
  const ok = rows.filter(r => !r.note), avg = k => ok.reduce((s, r) => s + r[k], 0) / (ok.length || 1);
  lines.push(['모두 ' + ok.length + '장', f(avg('mean')), f(avg('big'), 1), f(avg('dr')), f(avg('dg')), f(avg('db')), f(avg('lumA'), 1), f(avg('lumB'), 1)].join('\t'));
  fs.writeFileSync(path.join(out, '견준_결과.tsv'), lines.join('\n') + '\n');
  console.log(lines.join('\n'));
}

/* ================= 찍기 ================= */
// 쪽이 열리기 전에 넣는 것: 정해 둔 난수, 저절로 도는 고리 멈추기, 저장 지우기
const PRELUDE = `(() => {
  const mb = a => () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  let game = mb(12345); const lib = mb(999);
  Math.random = function () { const l = (new Error().stack || '').split('\\n')[2] || ''; return /\\/three@/.test(l) ? lib() : game(); };
  window.__seed = n => { game = mb(n); };
  window.__realRaf = window.requestAnimationFrame.bind(window);
  window.__raf = []; window.requestAnimationFrame = cb => { window.__raf.push(cb); return window.__raf.length; };
  // WebGPURenderer 는 제 장면 시계(requestAnimationFrame)로 그림자와 빛을 새로 고친다. 게임의 고리(frame)만 빼고 한 번씩 돌려 준다.
  window.__tick = () => { const q = window.__raf.splice(0); for (const cb of q) { if (cb.name === 'frame') window.__raf.push(cb); else cb(performance.now()); } };
  try { localStorage.clear(); } catch (e) { }
})();`;
// 쪽 안에서 도는 도우미
const HELPER = `(() => {
  const T = window.__gdT = {};
  const CFG = GD.CFG, W3 = GD.w3, A = GD.actors, WK = GD.walk, TD = GD.tend;
  const css = document.createElement('style'); css.id = 'gdShotHide'; css.textContent = 'body>*:not(canvas){display:none !important}'; document.head.appendChild(css);
  const step0 = GD.step; GD.step = dt => { __tick(); step0(dt); };
  T.quiet = () => { let n = 40; while (GD.ui.modalOpen() && n--) GD.ui.close(); GD.sim.paused = false; };
  T.run = (sec, dt) => { dt = dt || .05; for (let t = 0; t < sec - 1e-6; t += dt) { GD.step(dt); T.quiet(); } };
  T.zone = id => { __seed(1000 + id.length * 7 + id.charCodeAt(0)); if (GD.S.zone !== id) GD.sim.setZone(id); T.quiet(); GD.dev.nextMorning(1); T.quiet(); };
  T.time = (frac, settle) => { __seed(Math.round(frac * 1000) + 7); GD.setMode('tend', true); GD.S.clock = frac * CFG.dayLen; T.run(settle === undefined ? 9 : settle); };
  T.species = () => { const o = []; A.list.forEach(a => { if (!a.gone && !a.guest && o.indexOf(a.sp) < 0) o.push(a.sp); }); return o; };
  T.tend = () => { TD.az = .677; TD.zoom = 1; GD.setMode('tend', true); GD.step(0); };
  T.walk = () => { GD.setMode('walk', true); WK.toSpawn(); GD.step(0); GD.step(0); };
  T.lookAt = (sp, dist) => {
    const a = A.list.find(a => a.sp === sp && !a.gone); if (!a) return false;
    GD.setMode('walk', true); WK.toSpawn();
    let dx = WK.pos.x - a.x, dz = WK.pos.z - a.z, l = Math.hypot(dx, dz); if (l < .01) { dx = 1; dz = 0; l = 1; }
    dist = dist || Math.max(.9, (a.size || .3) * 3.2);
    WK.pos.x = a.x + dx / l * dist; WK.pos.z = a.z + dz / l * dist; WK.yaw = Math.atan2(WK.pos.x - a.x, WK.pos.z - a.z);
    const y = a.obj.position.y + (a.size || .3) * .45; GD.step(0); WK.pitch = Math.atan2(y - WK.eyeY, dist); GD.step(0); return true;
  };
  T.present = () => new Promise(r => __realRaf(() => __realRaf(() => r(1))));
  T.info = () => ({ rev: window.THREE && THREE.REVISION, zone: GD.S.zone, day: GD.S.day, clock: +(GD.S.clock / CFG.dayLen).toFixed(3), sp: T.species(), stats: W3.stats(), err: document.getElementById('err').textContent });
})();`;

// --set=open 에서 더 쓰는 도우미. 예전 판(넓은 들이 없는 판)에서도 돌아서 전과 뒤를 같은 자리에서 찍는다.
const OPEN_HELPER = `(() => {
  const T = window.__gdT, W3 = GD.w3, WK = GD.walk, CFG = GD.CFG;
  const ANG = { field: -0.6, stream: 2.2, forest: 0.9, coast: 2.9 };     // 구역마다 바라볼 쪽(라디안). 넓은 들이 있으면 그쪽이 정한 길 쪽을 쓴다
  T.ang = () => (W3.field && W3.field.view !== undefined) ? W3.field.view : ANG[GD.S.zone];
  T.stand = (x, z, yaw, pitch) => { GD.setMode('walk', true); if (WK.setBinoc) WK.setBinoc(false); WK.pos.x = x; WK.pos.z = z; WK.yaw = yaw; WK.pitch = pitch; WK.eyeY = Math.max(W3.sample(x, z), GD.vis.WL) + CFG.walk.eye; GD.step(0); GD.step(0); };
  T.edgeOut = () => { const a = T.ang(), r = W3.zoneR - .55; T.stand(Math.cos(a) * r, Math.sin(a) * r, Math.atan2(-Math.cos(a), -Math.sin(a)), -.03); };
  T.fieldIn = () => { const a = T.ang(), r = W3.zoneR * 2.3; T.stand(Math.cos(a) * r, Math.sin(a) * r, Math.atan2(Math.cos(a), Math.sin(a)), -.1); };
  T.hide = () => { const h = W3.field && W3.field.hides && W3.field.hides[0]; if (!h) return false; T.stand(h.x, h.z, Math.atan2(h.x, h.z), -.08); return true; };
  T.binoc = on => {
    if (!WK.setBinoc) return false;
    if (on) {        // 둘레에서 판 쪽, 탐조대 두 곳 가운데 가리지 않은 이웃이 보이는 자리에서, 가장 큰 이웃을 겨눈다(물고기와 풀은 빼고)
      const ray = new THREE.Raycaster(), spots = [() => T.fieldIn()].concat((W3.field.hides || []).map(h => () => T.stand(h.x, h.z, Math.atan2(h.x, h.z), -.05)));
      let a = null;
      for (const go of spots) {
        go(); const eye = new THREE.Vector3(WK.pos.x, WK.eyeY, WK.pos.z);
        const seen = b => { const t = new THREE.Vector3(b.x, b.obj.position.y + (b.size || .3) * .4, b.z), d = t.clone().sub(eye), l = d.length(); ray.set(eye, d.normalize()); ray.far = l - .1; return !ray.intersectObjects([W3.OBJ, W3.LAND, W3.FBIG], true).length; };
        a = GD.actors.list.filter(b => !b.gone && !b.guest && !b.intruder && b.obj && b.obj.visible && b.move !== 'swim' && b.move !== 'plant' && seen(b)).sort((p, q) => (q.size || .3) - (p.size || .3))[0];
        if (a) break;
      }
      if (!a) T.fieldIn();
      else { const d = Math.hypot(a.x - WK.pos.x, a.z - WK.pos.z); WK.yaw = Math.atan2(WK.pos.x - a.x, WK.pos.z - a.z); WK.pitch = Math.atan2(a.obj.position.y + (a.size || .3) * .4 - WK.eyeY, d); }
    }
    WK.setBinoc(on); for (let i = 0; i < 30; i++) GD.step(.03);
    const s = document.getElementById('gdShotBinoc'); if (s) s.remove();
    if (on) { const c = document.createElement('style'); c.id = 'gdShotBinoc'; c.textContent = 'body>#binoc{display:block !important}'; document.head.appendChild(c); }
    return true;
  };
})();`;

// --set=photo 에서 더 쓰는 도우미. 안내 카드를 숨기지 않고 찍는다.
const PHOTO_HELPER = `(() => {
  const T = window.__gdT, W3 = GD.w3, WK = GD.walk, A = GD.actors, CFG = GD.CFG;
  const hideCss = document.getElementById('gdShotHide'); if (hideCss) hideCss.remove();
  const tutCss = document.createElement('style'); tutCss.textContent = '#dev,#fps,#tut{display:none !important}'; document.head.appendChild(tutCss);
  const ray = new THREE.Raycaster();
  const seen = (eye, b) => { const t = new THREE.Vector3(b.x, b.obj.position.y + (b.size || .3) * .5, b.z), d = t.clone().sub(eye), l = d.length(); ray.set(eye, d.normalize()); ray.far = l - .1; return !ray.intersectObjects([W3.OBJ, W3.LAND, W3.FBIG], true).some(h => h.object.renderOrder !== 2 && !h.object.isInstancedMesh); };
  // 그 종의 무리를 거리 dist 에서 겨눈다. 가리는 것이 없는 쪽을 찾는다
  T.aim = (sp, dist) => {
    const ms = A.list.filter(a => a.sp === sp && !a.gone); if (!ms.length) return false;
    const cx = ms.reduce((s, a) => s + a.x, 0) / ms.length, cz = ms.reduce((s, a) => s + a.z, 0) / ms.length;
    GD.setMode('walk', true);
    const a0 = ms[0], f = a0.meshy ? [Math.cos(a0.yaw), -Math.sin(a0.yaw)] : [Math.sin(a0.yaw), Math.cos(a0.yaw)], front = Math.atan2(f[0], f[1]) + .9;     // 앞에서 비스듬히부터 찾는다
    for (let k = 0; k < 48; k++) {
      const ang = front + (k % 16) * .392 * (k % 2 ? 1 : -1) / 2 + (k >= 16 ? .2 : 0), d = dist * (k >= 32 ? .8 : 1), x = cx + Math.sin(ang) * d, z = cz + Math.cos(ang) * d;
      if (!WK.canStand(x, z) || !WK.clear(x, z)) continue;
      WK.pos.x = x; WK.pos.z = z; WK.eyeY = Math.max(W3.sample(x, z), GD.vis.WL) + CFG.walk.eye;
      const eye = new THREE.Vector3(x, WK.eyeY, z); if (!ms.every(a => seen(eye, a))) continue;
      WK.yaw = Math.atan2(x - cx, z - cz); WK.pitch = Math.atan2(ms[0].obj.position.y + (ms[0].size || .4) * .4 - WK.eyeY, d);
      GD.step(0); return true;
    }
    return false;
  };
  // 멀리 떨어져 가만히 서서 이웃들을 진정시킨다(놀람이 다음 장면으로 이어지지 않게)
  T.away = () => { GD.setMode('walk', true); WK.setCam(false); const r = W3.zoneR + 3; for (let k = 0; k < 12; k++) { const x = Math.cos(k * .52) * r, z = Math.sin(k * .52) * r; if (WK.canStand(x, z) && WK.clear(x, z)) { WK.pos.x = x; WK.pos.z = z; break; } } T.run(4.5); };
  T.clean = () => { document.getElementById('notes').innerHTML = ''; document.getElementById('shot').classList.remove('on'); return 1; };      // 앞 장면의 알림과 결과 카드를 치운다
  T.stage = (sp, st) => { GD.S.met[sp] = true; GD.S.comfort[sp] = st === 3 ? 100 : st === 2 ? 60 : 10; };
  T.place = (sp, tile) => { const Z = GD.S.z[GD.S.zone]; const ks = Object.keys(Z.tiles).filter(k => Z.tiles[k] === tile).sort((p, q) => { const a = GD.hex.centerK(p), b = GD.hex.centerK(q); return Math.hypot(b[0], b[1]) - Math.hypot(a[0], a[1]); }); if (!ks.length) return false; Z.here[sp] = { cell: ks[0] }; return true; };
  T.sync = () => { A.sync(); T.run(1.5); };
  T.shot = () => { GD.photo.cool = 0; GD.photo.shoot(); GD.step(.016); return GD.photo.last ? { sp: GD.photo.last.sp, st: GD.photo.last.st, scene: GD.photo.last.scene && GD.photo.last.scene.name, tip: GD.photo.last.tip, kept: GD.photo.last.kept, fill: GD.photo.last.fill && +GD.photo.last.fill.toFixed(2), ruined: !!GD.photo.last.ruined, none: !!GD.photo.last.none } : null; };
})();`;

// --set=house 에서 더 쓰는 도우미. 겨울 들녘의 집 문 앞에 서고, 들어가고, 나온다
const HOUSE_HELPER = `(() => {
  const T = window.__gdT, WK = GD.walk, RM = GD.room, CFG = GD.CFG;
  T.door = () => { if (RM.on) RM.exitNow(); GD.setMode('walk', true); const d = RM.doorSpot(), back = .4; WK.pos.x = d.x + Math.sin(d.yaw) * back; WK.pos.z = d.z + Math.cos(d.yaw) * back; WK.yaw = d.yaw; WK.pitch = .03; WK.eyeY = Math.max(GD.w3.sample(d.x, d.z), GD.vis.WL) + CFG.walk.eye; for (let i = 0; i < 20; i++) GD.step(.03); return RM.near; };
  T.enter = () => { T.door(); return RM.enter(); };
  // 집을 비스듬히 바라보는 자리: ang 은 문 쪽에서 돈 각(라디안), dist 는 집 가운데에서의 거리(땅 단위)
  T.houseView = (ang, dist, pitch) => { if (RM.on) RM.exitNow(); GD.setMode('walk', true); const d = RM.doorSpot(), a = d.yaw + ang; let x = d.hx + Math.sin(a) * dist, z = d.hz + Math.cos(a) * dist; WK.pos.x = x; WK.pos.z = z; WK.yaw = Math.atan2(x - d.hx, z - d.hz); WK.pitch = pitch || .06; WK.eyeY = Math.max(GD.w3.sample(x, z), GD.vis.WL) + CFG.walk.eye; for (let i = 0; i < 20; i++) GD.step(.03); return 1; };
  T.out = () => { if (RM.on) RM.exitNow(); GD.step(0); return 1; };
})();`;

const GD_SLEEP = 3.2;        // config.js 의 house.sleepScene 과 같다
function launch(size) {
  const bin = process.env.CHROME || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'gd-shots-'));
  const proc = spawn(bin, ['--headless=new', '--remote-debugging-port=0', '--user-data-dir=' + dir, '--no-first-run', '--no-default-browser-check', '--hide-scrollbars', '--mute-audio',
    '--window-size=' + size.join(','), '--force-device-scale-factor=1', '--enable-gpu', '--ignore-gpu-blocklist', '--use-angle=metal', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
  return new Promise((res, rej) => {
    let buf = ''; const to = setTimeout(() => rej(new Error('Chrome 이 뜨지 않는다')), 20000);
    proc.stderr.on('data', d => { buf += d; const m = buf.match(/DevTools listening on (ws:\/\/\S+)/); if (m) { clearTimeout(to); res({ proc, ws: m[1], dir }); } });
    proc.on('exit', c => rej(new Error('Chrome 이 끝났다 ' + c + '\n' + buf)));
  });
}
function cdp(wsUrl) {
  return new Promise((res, rej) => {
    const ws = new WebSocket(wsUrl), wait = {}, subs = []; let id = 0;
    ws.onerror = e => rej(new Error('CDP 연결 실패'));
    ws.onmessage = ev => { const m = JSON.parse(ev.data); if (m.id && wait[m.id]) { const w = wait[m.id]; delete wait[m.id]; m.error ? w.rej(new Error(m.error.message)) : w.res(m.result); } else if (m.method) subs.forEach(f => f(m)); };
    ws.onopen = () => res({ send: (method, params, sessionId) => new Promise((r, j) => { const i = ++id; wait[i] = { res: r, rej: j }; ws.send(JSON.stringify({ id: i, method, params: params || {}, sessionId })); }), on: f => subs.push(f), close: () => ws.close() });
  });
}

async function shoot(url, out, opt) {
  fs.mkdirSync(out, { recursive: true });
  const size = (opt.size || '1280x800').split('x').map(Number), qs = (opt.q || 'low,mid,high').split(','), zones = (opt.zones || 'field,stream,forest,coast').split(',');
  const ch = await launch(size), c = await cdp(ch.ws), logs = [], report = [], bench = [], urls = {}, failed = [];
  try {
    const { targetId } = await c.send('Target.createTarget', { url: 'about:blank' });
    const { sessionId: S } = await c.send('Target.attachToTarget', { targetId, flatten: true });
    const send = (m, p) => c.send(m, p, S);
    c.on(m => {
      if (m.method === 'Runtime.consoleAPICalled' && /warning|error/.test(m.params.type)) logs.push('[' + m.params.type + '] ' + m.params.args.map(a => a.value !== undefined ? a.value : a.description || '').join(' ').slice(0, 400));
      if (m.method === 'Runtime.exceptionThrown') logs.push('[exception] ' + ((m.params.exceptionDetails.exception || {}).description || m.params.exceptionDetails.text).slice(0, 400));
      if (m.method === 'Log.entryAdded' && /warning|error/.test(m.params.entry.level)) logs.push('[log ' + m.params.entry.level + '] ' + m.params.entry.text.slice(0, 300) + ' ' + (m.params.entry.url || ''));
      if (m.method === 'Network.requestWillBeSent') urls[m.params.requestId] = m.params.request.url;
      if (m.method === 'Network.loadingFailed') { failed.push(urls[m.params.requestId] || '?'); logs.push('[못 받음] ' + (urls[m.params.requestId] || '?') + ' ' + m.params.errorText); }
    });
    await send('Page.enable'); await send('Runtime.enable'); await send('Log.enable'); await send('Network.enable');
    await send('Emulation.setDeviceMetricsOverride', { width: size[0], height: size[1], deviceScaleFactor: 1, mobile: false });
    await send('Page.addScriptToEvaluateOnNewDocument', { source: PRELUDE });
    const ev = async (expr, awaitPromise) => { const r = await send('Runtime.evaluate', { expression: expr, awaitPromise: !!awaitPromise, returnByValue: true }); if (r.exceptionDetails) throw new Error(((r.exceptionDetails.exception || {}).description || r.exceptionDetails.text) + '\n  ' + expr.slice(0, 200)); return r.result.value; };
    const snap = async name => { await ev('__gdT.present()', true); const r = await send('Page.captureScreenshot', { format: 'png' }); fs.writeFileSync(path.join(out, name + '.png'), Buffer.from(r.data, 'base64')); process.stdout.write('.'); };
    for (const q of qs) {
      logs.push('--- ' + q);
      let ok = false;
      for (let n = 0; n < 4 && ok !== true; n++) {       // 개발용 서버가 파일 하나를 못 주는 때가 있다. 그때는 쪽을 다시 연다.
        failed.length = 0; ok = false;
        await send('Page.navigate', { url: 'about:blank' }); await new Promise(r => setTimeout(r, 200 + n * 500));
        await send('Page.navigate', { url: url + '#auto&notut&q=' + q });
        for (let i = 0; i < 300 && !ok; i++) { await new Promise(r => setTimeout(r, 200)); ok = await ev('!!(window.GD && GD.step && GD.dev && GD.actors && GD.S && GD.S.started) || (document.getElementById("err") || {}).textContent || false'); }
        if (typeof ok === 'string' && !failed.some(u => /\.js$/.test(u))) throw new Error('쪽의 오류: ' + ok);
        if (ok !== true) logs.push('[다시 엶] ' + q + ' ' + failed.join(', ') + ' ' + ok);
      }
      if (ok !== true) throw new Error('데모가 뜨지 않는다 (' + q + ') ' + ok);
      await ev('GD.actors.ready().then(() => 1)', true);
      await ev(HELPER); await ev('__gdT.quiet(); GD.dev.openAll(); 1');
      const gpu = await ev('(() => { if (GD.w3.gpu) return "WebGPURenderer: " + GD.w3.backend; const g = GD.w3.R.getContext(), e = g.getExtension("WEBGL_debug_renderer_info"); return e ? g.getParameter(e.UNMASKED_RENDERER_WEBGL) : "?"; })()');
      if (opt.set === 'photo') {       // 관찰 사진: 겨울 들녘에서 장면 다섯을 찍고, 구역마다 사진기를 든 채로 빠르기를 잰다
        await ev(PHOTO_HELPER);
        const pre = q + '_', results = [];
        await ev('__gdT.zone("field"); __gdT.time(.36); GD.S.money += 300; 1');
        // 1 렌즈 사기: 사진첩을 열고 망원 렌즈를 산다
        await ev('__gdT.clean(); GD.ui.dex("album"); 1'); await snap(pre + '5렌즈_사기_전');
        await ev('document.querySelector("[data-buy=tele]").click(); 1'); await ev('__gdT.run(.6); 1'); await snap(pre + '5렌즈_산_뒤');
        await ev('__gdT.quiet(); 1');
        // 2 두루미를 깃듦으로 올리고 무논에 둔다. 한 마리가 춤추게 하고 망원으로 겨눈다
        await ev('__gdT.stage("crane", 3); __gdT.place("crane", "paddy"); __gdT.sync(); __gdT.away(); 1');
        const ok = await ev('__gdT.aim("crane", 3.2)');
        await ev('GD.walk.setCam(true); __gdT.run(1.2); GD.actors.list.filter(a => a.sp === "crane" && !a.gone).forEach((a, i) => { if (i === 0) { a.state = "dance"; a.t = 6; } }); __gdT.run(.6); __gdT.aim("crane", 3.2); GD.walk.setCam(true); for (let i = 0; i < 30; i++) GD.step(.03); 1');
        await ev('__gdT.clean()'); await snap(pre + '1찍는_순간');
        // 춤추는 두루미는 돌아서기도 한다. 몸이 이쪽을 볼 때를 기다려 다시 찍는다(사람이 하는 일과 같다). 여러 번 찍어도 좋은 것만 남는다
        let best = null; for (let n = 0; n < 14; n++) { const r = await ev('__gdT.shot()'); best = !best || (r && r.st > best.st) ? r : best; if (r && r.st === 3) break; await ev('GD.actors.list.filter(a => a.sp === "crane" && !a.gone).forEach((a, i) => { if (i === 0 && a.state !== "dance") { a.state = "dance"; a.t = 6; } }); __gdT.run(.35); 1'); }
        results.push(Object.assign({ what: '두루미 깃듦, 망원, 3.2 (몸이 이쪽을 볼 때까지 다시 찍음)', aimed: ok }, best));
        await ev('__gdT.run(.4); 1'); await snap(pre + '2별_결과');
        await ev('GD.photo.use("base"); __gdT.aim("crane", 3.2); GD.walk.setCam(true); for (let i = 0; i < 40; i++) GD.step(.03); 1');
        results.push(Object.assign({ what: '두루미 깃듦, 기본 렌즈, 3.2' }, await ev('__gdT.shot()')));
        // 3 황새를 들름으로 두고 기본 렌즈로 다가간다. 알아챌 거리 안이면 경계하고, 더 다가가면 물러난다
        await ev('__gdT.stage("stork", 1); __gdT.place("stork", "paddy"); delete GD.S.z.field.here.crane; __gdT.sync(); __gdT.away(); 1');
        await ev('__gdT.aim("stork", 3.0); GD.walk.setCam(true); for (let i = 0; i < 40; i++) GD.step(.03); 1');
        results.push(Object.assign({ what: '황새 들름, 기본 렌즈, 3.0 (알아채지 않는 거리)' }, await ev('__gdT.shot()')));
        await ev('__gdT.aim("stork", 1.6); GD.walk.setCam(true); for (let i = 0; i < 20; i++) { GD.walk.stillT = 0; GD.step(.03); } 1');
        results.push(Object.assign({ what: '황새 들름, 1.6 (알아챔)' }, await ev('__gdT.shot()')));
        await ev('__gdT.run(.3); document.getElementById("notes").innerHTML = ""; 1'); await snap(pre + '6가까이_경계');
        await ev('__gdT.aim("stork", 0.95); GD.walk.setCam(true); for (let i = 0; i < 12; i++) { GD.walk.stillT = 0; GD.step(.03); } 1');
        results.push(Object.assign({ what: '황새 들름, 0.95 (물러남)' }, await ev('__gdT.shot()')));
        await ev('__gdT.run(.3); 1'); await snap(pre + '7너무_가까이');
        // 3b 들름의 몸짓: 두루미 한 쌍이 번갈아 살피며 먹는다(한 마리는 고개를 들고, 한 마리는 반쯤 숙인다). 쇠기러기는 고개를 든다
        await ev('__gdT.stage("crane", 1); __gdT.place("crane", "paddy"); delete GD.S.z.field.here.stork; __gdT.sync(); __gdT.away(); GD.photo.use("tele"); 1');
        await ev('__gdT.aim("crane", 3.0); GD.walk.setCam(true); for (let i = 0; i < 30; i++) GD.step(.03); GD.actors.list.filter(a => a.sp === "crane" && !a.gone).forEach((a, i) => { a.state = i ? "feed" : "scan"; a.t = 8; }); for (let i = 0; i < 50; i++) GD.step(.03); 1');
        await ev('__gdT.clean()'); await snap(pre + '8들름_번갈아_살피기');
        results.push(Object.assign({ what: '두루미 들름, 망원, 3.0' }, await ev('__gdT.shot()')));
        await ev('__gdT.stage("wfgoose", 1); __gdT.place("wfgoose", "grass"); delete GD.S.z.field.here.crane; __gdT.sync(); __gdT.away(); GD.photo.use("tele"); __gdT.aim("wfgoose", 2.6); GD.walk.setCam(true); for (let i = 0; i < 30; i++) GD.step(.03); GD.actors.list.filter(a => a.sp === "wfgoose" && !a.gone).forEach((a, i) => { a.state = i % 2 ? "feed" : "scan"; a.t = 8; }); for (let i = 0; i < 50; i++) GD.step(.03); 1');
        await ev('__gdT.clean()'); await snap(pre + '9들름_쇠기러기');
        results.push(Object.assign({ what: '쇠기러기 들름, 망원, 2.6' }, await ev('__gdT.shot()')));
        // 4 사진첩과 도감 표지
        await ev('GD.walk.setCam(false); __gdT.run(.3); GD.ui.dex("album"); 1'); await snap(pre + '3사진첩');
        await ev('__gdT.quiet(); GD.ui.dex("dex"); document.querySelector(".drow[data-sp=crane]").click(); 1'); await snap(pre + '4도감_표지');
        await ev('__gdT.quiet(); 1');
        results.push({ what: '저장', photoKB: await ev('Math.round(((localStorage.getItem(GD.CFG.saveKey + "_photos") || "").length) / 1024)'), saveKB: await ev('(GD.state.saveNow(), Math.round(localStorage.getItem(GD.CFG.saveKey).length / 1024))'), album: await ev('JSON.stringify(GD.S.photo)') });
        report.push({ quality: q, gpu, photo: results });
        console.log('\n' + q + ' ' + JSON.stringify(results));
        // 빠르기: 구역마다 낮의 걷는 화면, 사진기를 내린 채와 든 채(망원)
        for (const z of zones) {
          await ev('__gdT.zone("' + z + '"); __gdT.time(.36); 1');
          const ms = {};
          for (const [k, cam] of [['walk', 0], ['cam', 1]]) ms[k] = await ev('(async () => { __gdT.walk(); GD.photo.use("tele"); GD.walk.setCam(' + cam + '); for (let i = 0; i < 40; i++) GD.step(.03); await GD.w3.bench(20); return Math.min(await GD.w3.bench(80), await GD.w3.bench(80), await GD.w3.bench(80)); })()', true);
          // 이 구역에서 보이는 이웃 하나를 찍어 본다(장면표가 없는 종은 움직임의 갈래로 장면을 정한다)
          const zs = await ev('(() => { const out = []; const seen = {}; for (const a of GD.actors.list) { if (a.gone || a.guest || a.intruder || !a.obj.visible || seen[a.sp]) continue; seen[a.sp] = 1; __gdT.away(); if (!__gdT.aim(a.sp, 2.4)) continue; GD.walk.setCam(true); for (let i = 0; i < 30; i++) GD.step(.03); const r = __gdT.shot(); out.push(a.sp + " " + (r ? (r.none ? "없음" : r.sp + " 별" + r.st + (r.scene ? " " + r.scene : "") + (r.tip ? " (" + r.tip + ")" : "")) : "?")); if (out.length >= 3) break; } return out; })()');
          report.push({ quality: q, zone: z, shots: zs }); console.log(q + ' ' + z + ' ' + zs.join(' / '));
          await ev('GD.walk.setCam(false); 1');
          bench.push(q + '\t' + z + '\t' + ms.walk.toFixed(2) + '\t' + ms.cam.toFixed(2));
        }
        continue;
      }
      if (opt.set === 'house') {       // 집 안: 문 앞, 때마다의 방, 그리는 시간
        await ev(PHOTO_HELPER); await ev(HOUSE_HELPER);
        const pre = (opt.pre || '') + q + '_', wait = ms => new Promise(r => setTimeout(r, ms)), res = { quality: q, gpu, ms: {} };
        await ev('__gdT.zone("field"); 1');
        for (const [tn, frac] of [['1새벽', .06], ['2낮', .36], ['3해질녘', .71], ['4밤', .9]]) {
          await ev('__gdT.out(); __gdT.time(' + frac + '); 1');
          const near = await ev('__gdT.door()');
          if (tn === '2낮' || tn === '3해질녘') { await ev('__gdT.clean(); __gdT.run(.3); 1'); await snap(pre + '0문앞_' + tn); }
          if (tn !== '1새벽') { await ev('__gdT.houseView(.75, 1.9); __gdT.clean(); 1'); await snap(pre + '0집_비스듬히_' + tn); }
          if (tn === '2낮' || tn === '4밤') { await ev('__gdT.out(); __gdT.tend(); __gdT.clean(); 1'); await snap(pre + '0가꾸기_' + tn); }
          res['near_' + tn] = near;
          await ev('__gdT.enter()'); await wait(800); await ev('__gdT.quiet(); __gdT.run(1.5); __gdT.clean(); 1'); await wait(700);
          await snap(pre + '방_' + tn);
          if (tn === '2낮') res.ms.room = await ev('(async () => { await GD.w3.bench(20); return Math.min(await GD.w3.bench(80), await GD.w3.bench(80), await GD.w3.bench(80)); })()', true);
          if (tn === '4밤') res.ms.roomNight = await ev('(async () => { await GD.w3.bench(20); return Math.min(await GD.w3.bench(80), await GD.w3.bench(80), await GD.w3.bench(80)); })()', true);
          res['stats_' + tn] = await ev('(GD.w3.bench(1), GD.w3.stats())');
        }
        // 집에서 하는 일: 사진 고르기, 벽에 걸기(여러 날), 쉬기, 잠자리와 결산, 잠드는 장면, 집 안에서 깬 아침
        if (opt.acts !== '0') {
          await ev('__gdT.out(); __gdT.time(.36); GD.S.money += 300; GD.photo.buy("tele"); 1');
          const shots = [];
          for (const [sp, st, tile, dist] of [['crane', 3, 'paddy', 3.2], ['wfgoose', 1, 'grass', 2.6], ['swan', 2, 'water', 3.0], ['crane', 1, 'paddy', 3.0], ['stork', 2, 'paddy', 3.0], ['mallard', 2, 'water', 2.4]]) {
            shots.push(await ev('(() => { __gdT.stage("' + sp + '", ' + st + '); for (const k in GD.S.z.field.here) delete GD.S.z.field.here[k]; __gdT.place("' + sp + '", "' + tile + '") || __gdT.place("' + sp + '", "paddy"); __gdT.sync(); __gdT.away(); GD.photo.use("tele"); if (!__gdT.aim("' + sp + '", ' + dist + ')) return "' + sp + ' 못 겨눔"; GD.walk.setCam(true); for (let i = 0; i < 40; i++) GD.step(.03); if ("' + sp + '" === "crane" && ' + st + ' === 3) GD.actors.list.filter(a => a.sp === "crane" && !a.gone).forEach((a, i) => { if (!i) { a.state = "dance"; a.t = 6; } }); for (let i = 0; i < 10; i++) GD.step(.03); let r = null; for (let n = 0; n < 6; n++) { const q = __gdT.shot(); if (!r || (q && q.st > r.st)) r = q; if (r && r.st >= 2) break; for (let i = 0; i < 20; i++) GD.step(.03); } GD.walk.setCam(false); return "' + sp + ' " + (r ? r.st : "-"); })()'));
          }
          res.shots = shots; res.today = await ev('GD.photo.today().length');
          await ev('__gdT.clean(); __gdT.time(.42); __gdT.enter()'); await wait(800); await ev('__gdT.quiet(); __gdT.run(1); __gdT.clean(); 1'); await wait(700);
          const steps = n => 'for (let i = 0; i < ' + n + '; i++) GD.step(.05);';      // 창을 닫지 않고 장면을 넘긴다(__gdT.run 은 창을 닫는다)
          await ev('GD.room.wallOpen(); ' + steps(30) + ' 1'); await snap(pre + '방_사진_고르기');
          res.picked = await ev('(() => { const b = document.querySelector("[data-pick]"); if (!b) return false; b.click(); return true; })()'); await wait(400);
          await ev(steps(50) + ' __gdT.clean(); 1'); await wait(300); await ev(steps(4) + ' 1'); await snap(pre + '방_사진_한장_걸림');
          // 날이 지나며 벽이 차는 모습: 오늘의 후보를 하루에 한 장씩 건다(날짜만 넘긴다)
          res.wall = await ev('(() => { const d0 = GD.S.day, td = GD.photo.today().slice(); for (let i = 1; i < 9; i++) { GD.S.day = d0 + i; GD.room.hang(td[i % td.length]); } GD.S.day = d0; GD.photo.today(); __gdT.run(3); return GD.S.house.wall.length; })()');
          await wait(400); await ev('__gdT.run(.2); __gdT.clean(); 1'); await snap(pre + '방_사진이_걸린_벽');
          await ev('GD.room.setView("main"); __gdT.run(3); __gdT.clean(); 1'); await snap(pre + '방_사진이_걸린_방');
          // 쉬기: 낮에 흔들의자를 누르면 해 질 녘까지 빨리 흐른다
          res.rest = await ev('(() => { GD.S.clock = .45 * GD.CFG.dayLen; GD.sim.resetPhase(); const c0 = GD.S.clock; GD.room.act("rest"); __gdT.run(1.6); return { on: GD.room.resting, speed: GD.sim.speed, adv: +((GD.S.clock - c0) / 1.6).toFixed(2) }; })()');
          await ev('__gdT.clean(); 1'); await snap(pre + '방_쉬는_모습');
          res.restEnd = await ev('(() => { let n = 0; while (GD.room.resting && n++ < 2000) GD.step(.05); return { steps: n, phase: GD.sim.phase().id, clock: +(GD.S.clock / GD.CFG.dayLen).toFixed(3), speed: GD.sim.speed }; })()');
          // 잠자리: 해 질 녘에 침대를 누르면 결산, 잠들면 장면, 아침은 집 안에서
          await ev('GD.S.clock = .74 * GD.CFG.dayLen; GD.sim.resetPhase(); __gdT.run(1); __gdT.quiet(); GD.room.act("bed"); 1'); await snap(pre + '방_잠자리_결산');
          await ev('document.querySelector("#mbtn button").click(); ' + steps(10) + ' 1'); await wait(2500); await ev(steps(30) + ' 1'); await snap(pre + '방_잠드는_장면');
          await wait(Math.round(GD_SLEEP * 1000) - 900);
          await ev('__gdT.quiet(); __gdT.run(.6); __gdT.clean(); 1'); await snap(pre + '방_집에서_깬_아침');
          res.woke = await ev('({ on: GD.room.on, day: GD.S.day, view: GD.room.view })');
          await ev('__gdT.run(3.5); __gdT.clean(); 1'); await snap(pre + '방_아침');
        }
        await ev('__gdT.out(); __gdT.time(.36); 1');
        res.ms.walk = await ev('(async () => { __gdT.walk(); await GD.w3.bench(20); return Math.min(await GD.w3.bench(80), await GD.w3.bench(80), await GD.w3.bench(80)); })()', true);
        res.ms.door = await ev('(async () => { __gdT.door(); await GD.w3.bench(20); return Math.min(await GD.w3.bench(80), await GD.w3.bench(80), await GD.w3.bench(80)); })()', true);
        report.push(res); console.log('\n' + q + ' ' + JSON.stringify(res.ms));
        bench.push(q + '\t' + ['walk', 'door', 'room', 'roomNight'].map(k => (res.ms[k] || 0).toFixed(2)).join('\t'));
        continue;
      }
      if (opt.set === 'open') {       // 넓은 들: 판 가장자리에서 바깥, 둘레에서 판, 가꾸는 화면, 탐조대, 쌍안경
        await ev(OPEN_HELPER);
        const snapQ = (opt.snap || 'mid').split(',').indexOf(q) >= 0;
        for (const z of zones) {
          await ev('__gdT.zone("' + z + '"); __gdT.time(.36); 1');
          const pre = q + '_' + z + '_', info = Object.assign({ shot: pre }, await ev('__gdT.info()'));
          if (snapQ) {
            await ev('__gdT.tend(); 1'); await snap(pre + '1가꾸기');
            await ev('__gdT.edgeOut(); 1'); await snap(pre + '2가장자리에서_바깥');
            await ev('__gdT.fieldIn(); 1'); await snap(pre + '3둘레에서_판');
            if (await ev('__gdT.binoc(true)')) { await snap(pre + '4쌍안경'); await ev('__gdT.binoc(false); 1'); }
            if (await ev('__gdT.hide()')) await snap(pre + '5탐조대');
          }
          info.ms = {}; for (const v of ['tend', 'walk', 'edgeOut']) info.ms[v] = await ev('(async () => { __gdT.' + v + '(); await GD.w3.bench(20); return Math.min(await GD.w3.bench(80), await GD.w3.bench(80), await GD.w3.bench(80)); })()', true);
          info.tris = await ev('(__gdT.edgeOut(), GD.w3.bench(1), GD.w3.stats().tris)');
          bench.push(q + '\t' + z + '\t' + info.ms.tend.toFixed(2) + '\t' + info.ms.walk.toFixed(2) + '\t' + info.ms.edgeOut.toFixed(2));
          report.push(info);
        }
        report.push({ quality: q, gpu });
        continue;
      }
      for (const z of zones) {
        await ev('__gdT.zone("' + z + '"); 1');
        for (const [tn, frac] of [['1새벽', .04], ['2낮', .36], ['3해질녘', .71], ['4밤', .9]]) {
          await ev('__gdT.time(' + frac + '); 1');
          const pre = q + '_' + z + '_' + tn + '_';
          await ev('__gdT.tend(); 1'); await snap(pre + '가꾸기');
          const walk = await ev('GD.zone("' + z + '").hasWalk');
          if (walk) {
            await ev('__gdT.walk(); 1'); await snap(pre + '걷기');
            if (tn === '2낮' || tn === '4밤') { const sp = await ev('__gdT.species()'); for (const id of sp.slice(0, tn === '2낮' ? 5 : 2)) { if (await ev('__gdT.lookAt("' + id + '")')) await snap(pre + '이웃_' + id); } }
          }
          const info = Object.assign({ shot: pre }, await ev('__gdT.info()'));
          if (opt.bench !== undefined && tn === '2낮') {       // 같은 장면을 여러 번 그려서 한 장에 걸리는 시간(ms)을 잰다
            info.ms = {}; for (const v of walk ? ['tend', 'walk'] : ['tend']) info.ms[v] = await ev('(async () => { __gdT.' + v + '(); await GD.w3.bench(20); return Math.min(await GD.w3.bench(80), await GD.w3.bench(80), await GD.w3.bench(80)); })()', true);
            bench.push(q + '\t' + z + '\t' + info.ms.tend.toFixed(2) + '\t' + (info.ms.walk || 0).toFixed(2));
          }
          report.push(info);
        }
        if (z === zones[0]) {       // 새가 내려앉는 순간: 새 아침을 맞고 낮으로 넘긴 뒤 2초
          await ev('__gdT.zone("' + z + '"); __gdT.time(.04); __seed(77); GD.S.clock = .125 * GD.CFG.dayLen; __gdT.run(2.2); 1');
          const sp = await ev('(GD.actors.list.find(a => a.state === "land" && a.obj.visible) || {}).sp || ""');
          if (sp && await ev('__gdT.lookAt("' + sp + '", 1.6)')) await snap(q + '_' + z + '_5내려앉기_' + sp);
        }
      }
      report.push({ quality: q, gpu });
    }
  } finally {
    fs.writeFileSync(path.join(out, '찍은_기록.json'), JSON.stringify({ url, when: new Date().toISOString(), report, logs }, null, 1));
    c.close(); ch.proc.kill(); try { fs.rmSync(ch.dir, { recursive: true, force: true }); } catch (e) { }
  }
  const bad = logs.filter(l => !l.startsWith('---') && !/favicon/.test(l));
  if (bench.length) console.log('\n한 장 그리는 시간(ms)\n그래픽\t구역\t' + (opt.set === 'house' ? '걷기\t문 앞\t방(낮)\t방(밤)' : opt.set === 'photo' ? '걷기\t사진기(망원)' : '가꾸기\t걷기' + (opt.set === 'open' ? '\t가장자리에서 바깥' : '')) + '\n' + bench.join('\n'));
  console.log('\n찍은 곳:', out, '· 콘솔 경고와 오류', bad.length + '건'); bad.slice(0, 30).forEach(l => console.log('  ' + l));
}

const args = process.argv.slice(2), opt = {}; const pos = args.filter(a => { const m = a.match(/^--(\w+)=(.*)$/); if (m) opt[m[1]] = m[2]; return !m; });
if (pos[0] === 'shoot' && pos.length === 3) shoot(pos[1], pos[2], opt).catch(e => { console.error('\n실패:', e.message); process.exit(1); });
else if (pos[0] === 'diff' && pos.length === 4) diffDirs(pos[1], pos[2], pos[3]);
else console.log('찍기    node demo/tools/shots.js shoot <주소> <남길 폴더> [--q=low,mid,high] [--zones=field,stream,forest,coast] [--size=1280x800] [--bench=1] [--set=open --snap=mid]\n견주기  node demo/tools/shots.js diff <폴더 A> <폴더 B> <남길 폴더>');
