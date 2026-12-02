/* 깃들 데모: 집 안 (12월 2일, GD-40 집 1차)
   겨울 들녘의 농막에 들어간다. 걷는 화면에서 문 앞에 서서 R 을 누르면 들어가고, 방에서 R 이나 Esc 를 누르면 문 앞으로 나온다.
   - 방은 따로 된 장면(THREE.Scene)이다. 들어가 있는 동안에는 바깥 땅을 그리지 않고 방만 그린다(world3d.js 의 W3.alt).
     바깥의 시간과 이웃은 그대로 흐른다. 이웃은 나를 보지 못하므로 놀라지 않는다.
   - 고정된 시점 하나로 방 한 칸이 한눈에 보인다. 마우스를 움직이면 시선이 아주 조금 따라간다.
   - 크기는 실제 치수(m)로 적는다. 바깥 농막(벽 2.4 x 1.8m)보다 조금 큰 3.2 x 2.7m 다. 문은 긴 벽에 있고 용마루는 좌우로 달린다(바깥과 같다).
   - 모형은 코드로 만들고, 나무결, 회벽, 천의 무늬는 캔버스에 그려 붙인다. 구석과 가구 밑의 그늘은 그림에 미리 그려 둔다(방은 움직이지 않으므로).
   - 창으로 바깥의 때가 보인다. 낮에는 겨울 햇빛이 바닥에 창살 그림자를 드리우고, 해 질 녘에는 붉은 빛이 길게 들고, 밤에는 난로와 등불이 방을 데운다. */
(function () {
  const CFG = GD.CFG, HC = CFG.house, W3 = GD.w3, H = GD.hex, U = GD.util;
  const RM = GD.room = { on: false, near: false, built: false, t: 0, dim: 0, dimAt: 0, resting: null, wakeIn: false };
  const RD = HC.room, W = RD.w, D = RD.d, EH = RD.eave, RH = RD.ridge;
  const X0 = -W / 2, X1 = W / 2, Z0 = -D / 2, Z1 = D / 2, WT = .14;          // 벽 두께(창의 깊이)
  const WIN = { x: -.2, w: .82, y0: .96, y1: 1.74 };                           // 뒷벽의 창
  const STOVE = { x: X0 + .52, z: Z0 + .5, ry: .72 };                          // 왼쪽 뒤 구석의 화목난로. 앞이 방 가운데를 본다
  const BED = { x0: X1 - .98, x1: X1 - .04, z0: Z0 + .02, z1: Z0 + 1.94 };   // 오른쪽 벽의 침대(머리가 뒷벽)
  const CHAIR = { x: -.3, z: -.36, ry: -2.05 };                              // 흔들의자: 난로 앞, 창 왼쪽 아래
  const PHOTO = { x0: X1 - 1.02, x1: X1 - .1, y: [1.62, 1.28] };               // 사진을 걸 자리: 침대 머리 위 뒷벽의 줄 둘
  let scene = null, root = null, mats = [], own = [], L = {}, fire = null, ready = null;
  const C = (r, g, b) => new THREE.Color(r, g, b).convertSRGBToLinear();
  const Std = W3.gpu ? THREE.MeshStandardNodeMaterial : THREE.MeshStandardMaterial;
  const sm = o => { const m = new Std(Object.assign({ roughness: .85, metalness: 0 }, o)); mats.push(m); return m; };
  const basic = o => { const m = new THREE.MeshBasicMaterial(o); mats.push(m); return m; };

  /* ================= 문 ================= */
  // 집 칸의 가운데에서 문 쪽으로 HC.door 만큼 나간 곳이 문 앞이다. 바깥 농막(objects3d.js 의 house)이 W3.houseRot 만큼 돌아 있다.
  RM.houseKey = function () {
    const s = GD.S; if (!s || HC.zones.indexOf(s.zone) < 0) return null;
    const Z = s.z[s.zone]; return Object.keys(Z.tiles).find(k => Z.tiles[k] === 'house') || null;
  };
  RM.doorSpot = function () {
    const k = RM.houseKey(); if (!k) return null;
    const c = H.centerK(k), a = W3.houseRot || 0, d = HC.door;
    return { x: c[0] + Math.sin(a) * d, z: c[1] + Math.cos(a) * d, hx: c[0], hz: c[1], yaw: a };       // yaw: 문을 바라보는 시선
  };
  // 걷는 화면에서 문 앞에 서서 집 쪽을 보고 있는가
  function nearDoor() {
    const v = GD.view, WK = GD.walk, s = GD.S;
    if (RM.on || !v || v.mode !== 'walk' || v.tw < 1 || !s || !s.started || !s.today || GD.ui.modalOpen()) return false;
    if (GD.tut && GD.tut.active()) return false;
    const d = RM.doorSpot(); if (!d) return false;
    if (Math.hypot(WK.pos.x - d.x, WK.pos.z - d.z) > HC.doorR) return false;
    const fx = -Math.sin(WK.yaw), fz = -Math.cos(WK.yaw), hx = d.hx - WK.pos.x, hz = d.hz - WK.pos.z, l = Math.hypot(hx, hz) || 1;
    return (fx * hx + fz * hz) / l > .25;
  }

  /* ================= 들어가고 나오기 ================= */
  let busy = false;          // 페이드 하는 동안에는 다시 받지 않는다
  RM.enter = function () {
    if (!RM.near || RM.on || busy) return false;
    const WK = GD.walk; WK.setSit(false); WK.setBinoc(false); WK.setCam(false); WK.unlock();
    busy = true; GD.ui.fadeTo(() => { busy = false; show(true); });
    return true;
  };
  // then: 'tend' 이면 나온 뒤 가꾸는 화면으로 간다
  RM.leave = function (then) {
    if (!RM.on || busy) return false;
    stopRest();
    busy = true; GD.ui.fadeTo(() => { busy = false; RM.exitNow(); if (then === 'tend') GD.setMode('tend'); });
    return true;
  };
  // 페이드 없이 바로 나온다(아침, 구역 옮김)
  RM.exitNow = function () {
    if (!RM.on) return;
    RM.wakeIn = false;
    show(false);
    const d = RM.doorSpot(), WK = GD.walk;
    if (d) { WK.pos.x = d.x; WK.pos.z = d.z; WK.yaw = d.yaw + Math.PI; WK.pitch = -.04; WK.ensure(); }
  };
  function show(on) {
    if (on) build();
    RM.on = on; W3.alt = on ? { scene } : null;
    document.body.classList.toggle('room', on);
    if (on) { RM.t = 0; mouse.x = mouse.y = mouse.sx = mouse.sy = 0; RM.setView('main', true); RM.dim = 0; RM.dimAt = 0; refreshWall(); }
    else { stopRest(); hover(null); }
    GD.emit('room', on); GD.ui.dirty();
  }

  /* ================= 한 장면 ================= */
  const mouse = { x: 0, y: 0, sx: 0, sy: 0 };
  window.addEventListener('mousemove', e => { if (!RM.on) return; mouse.x = e.clientX / (window.innerWidth || 1) * 2 - 1; mouse.y = e.clientY / (window.innerHeight || 1) * 2 - 1; });
  RM.update = function (dt) {
    const n = nearDoor();
    if (n !== RM.near) { RM.near = n; GD.emit('walkstate'); if (n) tipOnce('door', '집 문 앞이에요', 'R 을 누르면 들어가요.'); }
    glowOut(GD.S.clock / CFG.dayLen);
    if (!RM.on) return;
    RM.t += dt;
    mouse.sx += (mouse.x - mouse.sx) * Math.min(1, dt * 2.2); mouse.sy += (mouse.y - mouse.sy) * Math.min(1, dt * 2.2);
    light(GD.S.clock / CFG.dayLen, dt);
  };
  /* 카메라: 정해 둔 자리에서 정해 둔 곳을 본다. 창이 좁으면 가로 시야(hfov)를 지키도록 세로 시야를 넓힌다.
     보는 곳은 넷이다. main 문간에서 방 전체, wall 사진 벽 가까이, rest 흔들의자 뒤에서 난로, bed 잠들 때 침대 머리와 벽. 바뀔 때는 천천히 옮겨 간다. */
  const VIEWS = {
    main: () => HC.cam,
    wall: () => ({ pos: [.62, 1.5, .25], at: [1.0, 1.38, -1.35], fov: 46, hfov: 60 }),
    rest: () => ({ pos: [.62, 1.55, .55], at: [-.95, .5, -.85], fov: 46, hfov: 66 }),
    bed: () => ({ pos: [.3, 1.32, .75], at: [1.0, 1.1, -1.3], fov: 48, hfov: 66 })
  };
  RM.view = 'main';
  const cur = { p: new THREE.Vector3(), a: new THREE.Vector3(), f: 50, set: false };
  const dummy = new THREE.PerspectiveCamera(), _p = new THREE.Vector3(), _t = new THREE.Vector3();
  const vfov = c => { const asp = (window.innerWidth || 1) / (window.innerHeight || 1); return Math.max(c.fov, 2 * Math.atan(Math.tan(c.hfov / 2 * Math.PI / 180) / asp) * 180 / Math.PI); };
  RM.setView = function (v, instant) { RM.view = v; if (instant) cur.set = false; };
  RM.camPose = function (toP, toQ, dt) {
    const c = VIEWS[RM.view](); _p.fromArray(c.pos); _t.fromArray(c.at);
    if (!cur.set) { cur.p.copy(_p); cur.a.copy(_t); cur.f = vfov(c); cur.set = true; }
    const k = 1 - Math.exp(-(dt || 0) * 1.6); cur.p.lerp(_p, k); cur.a.lerp(_t, k); cur.f += (vfov(c) - cur.f) * k;
    dummy.position.copy(cur.p); dummy.lookAt(cur.a); dummy.rotateY(-mouse.sx * .045); dummy.rotateX(-mouse.sy * .028);
    toP.copy(cur.p); toQ.copy(dummy.quaternion);
    return cur.f;
  };

  /* ================= 빛: 바깥의 때를 따른다 ================= */
  /* t 는 하루의 몫(0~1). 새벽 0~.12, 낮 ~.62, 해 질 녘 ~.80, 밤 ~1 (config.js 의 phases).
     sun: 창으로 드는 빛(낮의 해, 해 질 녘의 붉은 해, 밤의 달빛). el 은 높이(라디안), sx 는 창에서 옆으로 기운 정도.
     sky: 창밖 하늘의 위와 아래 빛깔. land: 창밖 땅에 곱하는 빛깔. hemi: 방을 고루 채우는 빛. ex: 노출. lamp: 등불(0~1). */
  const KEYS = [
    { t: 0.00, sun: [1, .66, .58], si: .7, el: .22, sx: .55, sky: [[.42, .45, .62], [.92, .70, .62]], land: [.62, .58, .66], hemi: .16, hc: [.75, .72, .86], fill: 2.5, fc: [.8, .74, .9], fire: 4, ex: 1, lamp: .7, star: .25 },
    { t: 0.13, sun: [1, .90, .76], si: 3.4, el: .48, sx: .5, sky: [[.50, .66, .86], [.90, .88, .84]], land: [1, 1, 1], hemi: .5, hc: [.86, .9, 1], fill: 11, fc: [.9, .93, 1], fire: 2.6, ex: .92, lamp: 0, star: 0 },
    { t: 0.40, sun: [1, .95, .86], si: 4.4, el: .78, sx: -.2, sky: [[.48, .66, .88], [.88, .90, .90]], land: [1.02, 1.02, 1.03], hemi: .48, hc: [.86, .9, 1], fill: 12, fc: [.93, .96, 1], fire: 2.4, ex: .9, lamp: 0, star: 0 },
    { t: 0.60, sun: [1, .80, .58], si: 3.8, el: .42, sx: -.55, sky: [[.56, .64, .80], [.98, .84, .68]], land: [1, .92, .82], hemi: .42, hc: [.96, .9, .84], fill: 9, fc: [1, .92, .84], fire: 2.8, ex: .92, lamp: 0, star: 0 },
    { t: 0.70, sun: [1, .55, .28], si: 3.4, el: .16, sx: -.8, sky: [[.36, .36, .58], [1, .52, .3]], land: [.9, .62, .48], hemi: .24, hc: [.92, .72, .62], fill: 4, fc: [1, .74, .58], fire: 3.6, ex: .98, lamp: .85, star: 0 },
    { t: 0.79, sun: [.86, .44, .34], si: .8, el: .06, sx: -.85, sky: [[.16, .17, .34], [.72, .36, .32]], land: [.42, .32, .38], hemi: .1, hc: [.52, .46, .62], fill: 1.2, fc: [.6, .55, .78], fire: 4.4, ex: 1, lamp: 1, star: .3 },
    { t: 0.86, sun: [.55, .66, 1], si: .7, el: .62, sx: .3, sky: [[.05, .07, .15], [.12, .15, .26]], land: [.16, .19, .29], hemi: .04, hc: [.4, .5, .8], fill: .45, fc: [.5, .6, 1], fire: 4.8, ex: 1, lamp: 1, star: 1 },
    { t: 1.00, sun: [.55, .66, 1], si: .6, el: .66, sx: .2, sky: [[.04, .05, .12], [.10, .12, .22]], land: [.13, .15, .24], hemi: .035, hc: [.4, .5, .8], fill: .4, fc: [.5, .6, 1], fire: 4.8, ex: 1, lamp: 1, star: 1 }
  ];
  const LK = Math.PI, _c = new THREE.Color(), _d = new THREE.Vector3();
  function light(t, dt) {
    let i = 0; while (i < KEYS.length - 2 && t > KEYS[i + 1].t) i++;
    const a = KEYS[i], b = KEYS[i + 1], f = U.sstep(a.t, b.t, t), M = (x, y) => x + (y - x) * f, M3 = (x, y) => [M(x[0], y[0]), M(x[1], y[1]), M(x[2], y[2])];
    // 창으로 드는 빛. 해 질 녘에서 밤으로 넘어갈 때는 해가 지고 달이 뜬다: 세기를 한 번 0 으로 내렸다가 올린다
    const jump = a.t === .79, si = jump ? M(a.si, b.si) * Math.abs(f * 2 - 1) : M(a.si, b.si), el = jump ? (f < .5 ? a.el : b.el) : M(a.el, b.el), sx = jump ? (f < .5 ? a.sx : b.sx) : M(a.sx, b.sx);
    const sc = M3(a.sun, b.sun);
    _d.set(sx, Math.sin(el), -Math.cos(el)).normalize();
    L.sun.color.copy(C(sc[0], sc[1], sc[2])); L.sun.intensity = si * LK * .9;
    L.sun.target.position.set(0, 1, 0); L.sun.position.copy(L.sun.target.position).addScaledVector(_d, 7);
    // 그림자가 없는 낮음 설정: 창 모양의 빛 자리를 바닥에 깐다
    if (L.patch) {
      const k = (WIN.y0 + WIN.y1) / 2 / Math.max(.05, _d.y), px = WIN.x - _d.x * k, pz = Z0 - _d.z * k;
      L.patch.position.set(px, .004, Math.min(Z1 - .3, pz)); L.patch.scale.set(WIN.w * 1.05, 1, (WIN.y1 - WIN.y0) / Math.max(.12, _d.y) * Math.abs(_d.z) * .95);
      L.patch.rotation.y = Math.atan2(-_d.x, -_d.z) * .9; L.patch.material.color.copy(C(sc[0], sc[1], sc[2])).multiplyScalar(si * .1);
    }
    L.hemi.intensity = M(a.hemi, b.hemi) * LK; const hc = M3(a.hc, b.hc); L.hemi.color.copy(C(hc[0], hc[1], hc[2]));
    // 문 쪽 창(바깥 농막의 앞벽에 창이 둘 있다)으로 드는 고른 빛. 카메라 뒤에서 온다
    const fc = M3(a.fc, b.fc); L.fill.color.copy(C(fc[0], fc[1], fc[2])); L.fill.intensity = M(a.fill, b.fill) * HC.fillI;
    const sk = M3(a.sky[0], b.sky[0]), sh = M3(a.sky[1], b.sky[1]), ld = M3(a.land, b.land);
    L.skyTop.copy(C(sk[0], sk[1], sk[2])); L.skyBot.copy(C(sh[0], sh[1], sh[2])); L.paintSky();
    L.land.color.setRGB(ld[0], ld[1], ld[2]);
    L.stars.opacity = M(a.star, b.star);
    if (RM.dimAt) RM.dim = Math.min(1, (performance.now() - RM.dimAt) / (HC.sleepScene * 800)); const dim = RM.dim;      // 잠들 때: 등불을 끄고 난로가 사그라든다(장면의 8할 동안. 실제 시간으로 센다)
    W3.R.toneMappingExposure = M(a.ex, b.ex) * (1 - .22 * dim);
    // 창으로 드는 빛이 커튼에 비친다
    L.curtain.emissive.copy(C(sc[0], sc[1], sc[2])).multiplyScalar(si * .045);
    // 난로: 늘 타고 있다. 흔들리는 빛
    const T = RM.t, fl = 1 + .1 * Math.sin(T * 9.1) + .07 * Math.sin(T * 15.7 + 1) + .05 * Math.sin(T * 23.3 + 2);
    L.fire.intensity = M(a.fire, b.fire) * HC.fireI * fl * (1 - .6 * dim); L.bounce.intensity = L.fire.intensity * .22; L.fireGlow.material.opacity = .32 + .12 * (fl - 1) * 4;
    fire.forEach((p, k) => { const s = 1 + .14 * Math.sin(T * (6 + k * 1.7) + k) + .08 * Math.sin(T * (13 + k) + k * 2); p.scale.set(p.userData.sx * (1 + .06 * Math.sin(T * 7 + k)), p.userData.sy * s, 1); p.position.x = p.userData.x + .006 * Math.sin(T * 5 + k * 3); });
    L.ember.emissiveIntensity = 1.6 + .5 * Math.sin(T * 2.3) + .3 * Math.sin(T * 5.1);
    // 등불: 해 질 녘부터 켠다
    const lp = M(a.lamp, b.lamp);
    const lq = lp * (1 - dim); L.lamp.intensity = lq * HC.lampI * (1 + .03 * Math.sin(T * 11)); L.lampFlame.visible = lq > .05; L.lampGlass.emissiveIntensity = lq * 1.4;
    fire.forEach(p => { p.material.opacity = .95 * (1 - .75 * dim); });
    // 쉬는 동안 흔들의자가 천천히 흔들린다
    if (RM.chair) RM.chair.rotation.x = RM.resting ? .045 * Math.sin(T * 1.6) : RM.chair.rotation.x * .9;
  }

  // 바깥 농막의 창과 문 옆 등: 낮에는 하늘이 비치는 어두운 유리, 해 질 녘부터 방의 불빛(objects3d.js 의 house)
  function glowOut(t) {
    const X = W3.houseGlow && W3.houseGlow(); if (!X) return;
    const k = t < .1 ? .8 : t < .16 ? .8 - (t - .1) / .06 * .7 : t < .6 ? .1 : t < .72 ? .1 + (t - .6) / .12 * .9 : 1;
    X.glass.emissiveIntensity = k * 1.6; X.lamp.emissiveIntensity = k > .5 ? (k - .5) * 4 : 0;
  }

  /* ================= 그림(캔버스) ================= */
  const css = (c, a) => 'rgba(' + Math.round(Math.min(1, c[0]) * 255) + ',' + Math.round(Math.min(1, c[1]) * 255) + ',' + Math.round(Math.min(1, c[2]) * 255) + ',' + (a === undefined ? 1 : a) + ')';
  const mul = (c, k) => [c[0] * k, c[1] * k, c[2] * k];
  function canvas(w, h) { const k = document.createElement('canvas'); k.width = w; k.height = h; return k; }
  function ctex(k, srgb) { const t = new THREE.CanvasTexture(k); if (srgb !== false) t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; t.wrapS = t.wrapT = THREE.RepeatWrapping; own.push(t); return t; }
  // 둥근 얼룩(회벽의 얼룩, 천의 고르지 않음)
  function mottle(g, w, h, rnd, n, r0, r1, cols, a0, a1) {
    for (let i = 0; i < n; i++) {
      const x = rnd() * w, y = rnd() * h, r = r0 + rnd() * (r1 - r0), c = cols[rnd() * cols.length | 0], a = a0 + rnd() * (a1 - a0), gr = g.createRadialGradient(x, y, 0, x, y, r);
      gr.addColorStop(0, css(c, a)); gr.addColorStop(1, css(c, 0)); g.fillStyle = gr; g.fillRect(x - r, y - r, 2 * r, 2 * r);
    }
  }
  function speck(g, w, h, rnd, n, cols, a0, a1, s) { for (let i = 0; i < n; i++) { g.fillStyle = css(cols[rnd() * cols.length | 0], a0 + rnd() * (a1 - a0)); const z = (s || 1) * (.5 + rnd()); g.fillRect(rnd() * w, rnd() * h, z, z); } }
  // 부드러운 그늘: 네모를 캔버스 밖에 그리고 그 그림자만 들인다
  function soft(g, x, y, w, h, blur, a, ell) {
    g.save(); g.shadowColor = 'rgba(28,18,10,' + a + ')'; g.shadowBlur = blur; g.shadowOffsetX = 5000; g.fillStyle = '#000';
    if (ell) { g.beginPath(); g.ellipse(x - 5000 + w / 2, y + h / 2, w / 2, h / 2, 0, 0, 7); g.fill(); } else g.fillRect(x - 5000, y, w, h);
    g.restore();
  }
  // 가장자리 그늘: side 는 'l' 'r' 't' 'b'
  function edge(g, x, y, w, h, side, size, a) {
    const gr = side === 'l' ? g.createLinearGradient(x, 0, x + size, 0) : side === 'r' ? g.createLinearGradient(x + w, 0, x + w - size, 0) : side === 't' ? g.createLinearGradient(0, y, 0, y + size) : g.createLinearGradient(0, y + h, 0, y + h - size);
    gr.addColorStop(0, 'rgba(30,20,12,' + a + ')'); gr.addColorStop(.45, 'rgba(30,20,12,' + a * .35 + ')'); gr.addColorStop(1, 'rgba(30,20,12,0)'); g.fillStyle = gr; g.fillRect(x, y, w, h);
  }
  // 나무판 하나. 결은 길이 방향으로 흐른다(vert 이면 세로)
  function board(g, x, y, w, h, base, rnd, vert, o) {
    o = o || {};
    const c = mul(base, 1 + (rnd() - .5) * (o.vary || .18)), c2 = [c[0] * (1 + (rnd() - .5) * .06), c[1], c[2] * (1 + (rnd() - .5) * .08)];
    g.save(); g.beginPath(); g.rect(x, y, w, h); g.clip();
    g.fillStyle = css(c2); g.fillRect(x, y, w, h);
    const len = vert ? h : w, acr = vert ? w : h, n = Math.max(5, acr / 1.6 | 0);
    // 넓은 결의 띠(늦은 나무). 판마다 고르지 않게
    for (let i = 0; i < n * .35; i++) {
      const o2 = rnd() * acr, wd = 2 + rnd() * acr * .12, amp = rnd() * acr * .1, fr = (1 + rnd() * 2) / len * 6.28, ph = rnd() * 6;
      g.strokeStyle = css(mul(c, .8 - rnd() * .08), .12 + rnd() * .12); g.lineWidth = wd; g.beginPath();
      for (let s = -8; s <= len + 8; s += 8) { const d = o2 + Math.sin(s * fr + ph) * amp; if (vert) (s > -8 ? g.lineTo(x + d, y + s) : g.moveTo(x + d, y + s)); else (s > -8 ? g.lineTo(x + s, y + d) : g.moveTo(x + s, y + d)); }
      g.stroke();
    }
    for (let i = 0; i < n; i++) {
      const o2 = rnd() * acr, amp = .5 + rnd() * acr * .06, fr = (1 + rnd() * 3) / len * 6.28, ph = rnd() * 6, dk = rnd() < .65;
      g.strokeStyle = dk ? css(mul(c, .6), .08 + rnd() * .16) : css(mul(c, 1.16), .05 + rnd() * .09); g.lineWidth = .5 + rnd() * 1.1; g.beginPath();
      for (let s = -6; s <= len + 6; s += 6) { const d = o2 + Math.sin(s * fr + ph) * amp + Math.sin(s * fr * 3.3 + ph * 2) * amp * .25; if (vert) (s > -6 ? g.lineTo(x + d, y + s) : g.moveTo(x + d, y + s)); else (s > -6 ? g.lineTo(x + s, y + d) : g.moveTo(x + s, y + d)); }
      g.stroke();
    }
    if (rnd() < (o.knot === undefined ? .3 : o.knot)) {          // 옹이
      const kx = vert ? x + w * (.3 + rnd() * .4) : x + rnd() * w, ky = vert ? y + rnd() * h : y + h * (.3 + rnd() * .4), r = Math.min(w, h) * (.12 + rnd() * .1);
      for (let k = 4; k >= 0; k--) { g.fillStyle = css(mul(c, .5 + k * .08), .45); g.beginPath(); g.ellipse(kx, ky, (vert ? r : r * 2.4) * (k + 1) / 5, (vert ? r * 2.4 : r) * (k + 1) / 5, 0, 0, 7); g.fill(); }
    }
    // 판의 가장자리: 조금 어둡고, 한쪽은 빛을 받는다
    const e0 = vert ? g.createLinearGradient(x, 0, x + w, 0) : g.createLinearGradient(0, y, 0, y + h);
    e0.addColorStop(0, 'rgba(255,240,220,.10)'); e0.addColorStop(.12, 'rgba(0,0,0,0)'); e0.addColorStop(.85, 'rgba(0,0,0,0)'); e0.addColorStop(1, 'rgba(40,24,12,.22)');
    g.fillStyle = e0; g.fillRect(x, y, w, h);
    g.restore();
    g.fillStyle = 'rgba(34,22,13,' + (o.gap || .55) + ')';                    // 판 사이의 틈
    if (vert) g.fillRect(x + w - 1.2, y, 1.4, h); else g.fillRect(x, y + h - 1.2, w, 1.4);
    if (o.end) { if (vert) g.fillRect(x, y + h - 1.2, w, 1.4); else g.fillRect(x + w - 1.2, y, 1.4, h); }
  }

  /* ---------- 바닥: 길이로 깐 마루. 가구 밑과 벽 가는 그늘을 미리 그린다 ---------- */
  const PX = 300;                                                              // 그림의 1m
  function floorTex() {
    const cw = Math.round(W * PX), ch = Math.round(D * PX), k = canvas(cw, ch), g = k.getContext('2d'), rnd = U.rng(11);
    const fx = x => (x - X0) / W * cw, fz = z => (z - Z0) / D * ch, base = [.58, .43, .30], bw = .135 * PX;
    for (let x = 0; x < cw; x += bw) {
      let y = -rnd() * 1.6 * PX;
      while (y < ch) { const l = (.9 + rnd() * 1.1) * PX; board(g, x, y, Math.min(bw, cw - x + 2), l, base, rnd, true, { end: true, vary: .22, knot: .18 }); y += l; }
    }
    // 오래 쓴 결: 가운데(걷는 곳)는 조금 밝고 닳았다
    const wear = g.createRadialGradient(cw * .5, ch * .62, 10, cw * .5, ch * .62, cw * .5); wear.addColorStop(0, 'rgba(255,236,205,.07)'); wear.addColorStop(1, 'rgba(255,236,205,0)'); g.fillStyle = wear; g.fillRect(0, 0, cw, ch);
    // 그늘: 벽 가, 침대 밑, 난로 받침 둘레, 의자와 탁자의 발
    ['l', 'r', 't'].forEach(s => edge(g, 0, 0, cw, ch, s, .16 * PX, .42)); edge(g, 0, 0, cw, ch, 'b', .06 * PX, .2);
    soft(g, fx(BED.x0) + 6, fz(BED.z0), fx(BED.x1) - fx(BED.x0) - 6, fz(BED.z1) - fz(BED.z0) - 8, 26, .78);
    soft(g, fx(BED.x0) + 16, fz(BED.z0), fx(BED.x1) - fx(BED.x0) - 24, fz(BED.z1) - fz(BED.z0) - 24, 18, .5);
    soft(g, fx(STOVE.x) - .5 * PX, fz(STOVE.z) - .5 * PX, PX, PX, 30, .35, true);
    soft(g, fx(CHAIR.x) - .3 * PX, fz(CHAIR.z) - .28 * PX, .6 * PX, .56 * PX, 22, .3, true);      // 의자
    soft(g, fx(X0 + .02), fz(STOVE.z + .78), .38 * PX, .44 * PX, 14, .45);                                  // 장작더미
    soft(g, fx(BED.x0 - .27) - .18 * PX, fz(Z0 + .2) - .16 * PX, .36 * PX, .32 * PX, 14, .45, true);   // 침대 옆 탁자
    return ctex(k);
  }
  /* ---------- 벽: 위는 회벽, 아래는 세로 널판(징두리). 구석과 바닥 가는 어둡다 ---------- */
  function wallTex(ww, hh, opt) {
    const cw = Math.round(ww * PX), ch = Math.round(hh * PX), k = canvas(cw, ch), g = k.getContext('2d'), rnd = U.rng(opt.seed || 3);
    const fy = v => (hh - v) * PX, plaster = [.9, .855, .77];
    g.fillStyle = css(plaster); g.fillRect(0, 0, cw, ch);
    mottle(g, cw, ch, rnd, 160, 20, 120, [[.95, .92, .85], [.82, .76, .66], [.88, .82, .72]], .05, .16);
    mottle(g, cw, ch, rnd, 300, 3, 14, [[.76, .7, .6], [1, .97, .9]], .04, .12);
    speck(g, cw, ch, rnd, 2600, [[.6, .55, .48], [1, 1, .96]], .05, .18, 1.2);
    // 흙손 자국: 길고 옅은 붓질
    for (let i = 0; i < 70; i++) { const x = rnd() * cw, y = rnd() * ch, l = 30 + rnd() * 90, a = rnd() * 3.14; g.strokeStyle = css(rnd() < .5 ? [1, .98, .92] : [.78, .72, .62], .05 + rnd() * .05); g.lineWidth = 4 + rnd() * 10; g.beginPath(); g.moveTo(x, y); g.quadraticCurveTo(x + Math.cos(a) * l * .5 + (rnd() - .5) * 20, y + Math.sin(a) * l * .5, x + Math.cos(a) * l, y + Math.sin(a) * l); g.stroke(); }
    // 징두리 널판
    const wh = opt.wains || .86, top = fy(wh), base = [.55, .37, .23], bw = .115 * PX;
    for (let x = -rnd() * bw; x < cw; x += bw) board(g, x, top, bw, ch - top, base, rnd, true, { vary: .16, knot: .12, gap: .65 });
    soft(g, 0, top - 4, cw, 6, 8, .5);                                         // 띠장 밑 그늘
    g.fillStyle = css([.4, .26, .16]); g.fillRect(0, top - .05 * PX, cw, .05 * PX); // 띠장(위가 둥근 나무 띠)
    const rl = g.createLinearGradient(0, top - .05 * PX, 0, top); rl.addColorStop(0, 'rgba(255,230,190,.28)'); rl.addColorStop(.5, 'rgba(0,0,0,0)'); rl.addColorStop(1, 'rgba(0,0,0,.25)'); g.fillStyle = rl; g.fillRect(0, top - .05 * PX, cw, .05 * PX);
    g.fillStyle = css([.36, .23, .14]); g.fillRect(0, ch - .09 * PX, cw, .09 * PX);                // 걸레받이
    g.fillStyle = 'rgba(255,230,190,.16)'; g.fillRect(0, ch - .09 * PX, cw, 2);
    // 그늘
    edge(g, 0, 0, cw, ch, 'b', .14 * PX, .5); edge(g, 0, 0, cw, ch, 'l', .14 * PX, .36); edge(g, 0, 0, cw, ch, 'r', .14 * PX, .36);
    if (opt.gable) {                                                            // 박공벽: 비스듬한 천장 밑이 어둡다
      g.save(); g.lineWidth = .22 * PX; g.strokeStyle = 'rgba(30,20,12,.22)'; g.filter = 'blur(14px)'; g.beginPath(); g.moveTo(0, fy(EH)); g.lineTo(cw / 2, fy(RH)); g.lineTo(cw, fy(EH)); g.stroke(); g.restore();
      soft(g, 0, fy(EH) - 2, cw, .02 * PX, 22, .4);
    } else edge(g, 0, 0, cw, ch, 't', .16 * PX, .4);
    (opt.shade || []).forEach(s => soft(g, s[0] * PX, fy(s[1] + s[3]), s[2] * PX, s[3] * PX, s[4] || 24, s[5] || .4, s[6]));
    return ctex(k);
  }
  /* ---------- 천장: 서까래 사이의 소나무 널 ---------- */
  function ceilTex(ww, ll) {
    const cw = Math.round(ww * PX), ch = Math.round(ll * PX), k = canvas(cw, ch), g = k.getContext('2d'), rnd = U.rng(21), bh = .12 * PX;
    for (let y = 0; y < ch; y += bh) { let x = -rnd() * PX; while (x < cw) { const l = (1.2 + rnd() * 1.4) * PX; board(g, x, y, l, bh, [.74, .58, .41], rnd, false, { end: true, vary: .14, knot: .35, gap: .5 }); x += l; } }
    edge(g, 0, 0, cw, ch, 'b', .25 * PX, .5); edge(g, 0, 0, cw, ch, 't', .12 * PX, .3);
    return ctex(k);
  }
  /* ---------- 천과 그 밖의 것 ---------- */
  function quiltTex() {          // 이불: 쪽빛 바탕에 누빈 줄
    const k = canvas(512, 512), g = k.getContext('2d'), rnd = U.rng(31);
    g.fillStyle = css([.32, .4, .52]); g.fillRect(0, 0, 512, 512);
    mottle(g, 512, 512, rnd, 80, 20, 80, [[.38, .47, .6], [.27, .34, .45]], .1, .25);
    speck(g, 512, 512, rnd, 5000, [[.5, .58, .7], [.2, .25, .34]], .06, .2, 1);
    // 누빔: 마름모 줄을 따라 살짝 꺼진 자국과 실땀
    g.lineWidth = 7; g.strokeStyle = 'rgba(16,22,34,.18)';
    for (let i = -512; i < 1024; i += 64) { g.beginPath(); g.moveTo(i, 0); g.lineTo(i + 512, 512); g.stroke(); g.beginPath(); g.moveTo(i, 512); g.lineTo(i + 512, 0); g.stroke(); }
    g.lineWidth = 1.6; g.strokeStyle = 'rgba(236,228,206,.55)'; g.setLineDash([5, 5]);
    for (let i = -512; i < 1024; i += 64) { g.beginPath(); g.moveTo(i, 0); g.lineTo(i + 512, 512); g.stroke(); g.beginPath(); g.moveTo(i, 512); g.lineTo(i + 512, 0); g.stroke(); }
    g.setLineDash([]);
    // 작은 꽃 무늬
    for (let x = 32; x < 512; x += 64) for (let y = 0; y < 512; y += 64) { g.fillStyle = 'rgba(232,214,180,.5)'; for (let p = 0; p < 5; p++) { const a = p / 5 * 6.28; g.beginPath(); g.arc(x + Math.cos(a) * 4, y + Math.sin(a) * 4, 2.6, 0, 7); g.fill(); } g.fillStyle = 'rgba(200,120,80,.6)'; g.beginPath(); g.arc(x, y, 2, 0, 7); g.fill(); }
    return ctex(k);
  }
  function plaidTex(a, b, c) {   // 모포와 담요: 격자 무늬
    const k = canvas(256, 256), g = k.getContext('2d'), rnd = U.rng(41);
    g.fillStyle = css(a); g.fillRect(0, 0, 256, 256);
    const band = (x, w, col, al) => { g.fillStyle = css(col, al); g.fillRect(x, 0, w, 256); g.fillRect(0, x, 256, w); };
    band(20, 46, b, .55); band(150, 46, b, .55); band(36, 6, c, .7); band(166, 6, c, .7); band(110, 3, c, .6); band(236, 3, c, .6);
    speck(g, 256, 256, rnd, 4000, [mul(a, 1.25), mul(a, .7)], .08, .22, 1);
    for (let y = 0; y < 256; y += 2) { g.fillStyle = 'rgba(0,0,0,' + (y % 4 ? .04 : 0) + ')'; g.fillRect(0, y, 256, 1); }
    return ctex(k);
  }
  function linenTex(col, seed) {
    const k = canvas(256, 256), g = k.getContext('2d'), rnd = U.rng(seed || 51);
    g.fillStyle = css(col); g.fillRect(0, 0, 256, 256);
    for (let i = 0; i < 256; i += 2) { g.fillStyle = 'rgba(0,0,0,' + (.02 + rnd() * .04) + ')'; g.fillRect(i, 0, 1, 256); g.fillStyle = 'rgba(255,255,255,' + (.02 + rnd() * .04) + ')'; g.fillRect(0, i, 256, 1); }
    mottle(g, 256, 256, rnd, 30, 10, 50, [mul(col, 1.05), mul(col, .92)], .1, .25);
    return ctex(k);
  }
  function rugTex() {            // 땋은 타원 깔개: 고리마다 빛깔이 바뀐다
    const cw = 1024, ch = 720, k = canvas(cw, ch), g = k.getContext('2d'), rnd = U.rng(61);
    const cols = [[.56, .36, .28], [.84, .79, .68], [.52, .55, .56], [.7, .6, .44], [.48, .32, .26], [.8, .76, .66], [.5, .5, .42], [.66, .56, .48]], n = 20;
    for (let r = n; r > 0; r--) {
      const f = r / n, c = cols[(n - r) % cols.length];
      g.fillStyle = css(c); g.beginPath(); g.ellipse(cw / 2, ch / 2, cw / 2 * f - 1, ch / 2 * f - 1, 0, 0, 7); g.fill();
      // 땋은 결: 고리를 따라 비스듬한 짧은 줄
      const rx = cw / 2 * (f - .5 / n), ry = ch / 2 * (f - .5 / n), m = Math.round(rx * 1.1);
      for (let i = 0; i < m; i++) { const a = i / m * 6.283, x = cw / 2 + Math.cos(a) * rx, y = ch / 2 + Math.sin(a) * ry; g.strokeStyle = i % 2 ? css(mul(c, .7), .5) : css(mul(c, 1.2), .35); g.lineWidth = 2; g.beginPath(); g.moveTo(x - 3, y - 3); g.lineTo(x + 3, y + 3); g.stroke(); }
      g.strokeStyle = 'rgba(30,18,10,.35)'; g.lineWidth = 1.5; g.beginPath(); g.ellipse(cw / 2, ch / 2, cw / 2 * f - 1, ch / 2 * f - 1, 0, 0, 7); g.stroke();
    }
    speck(g, cw, ch, rnd, 9000, [[1, .95, .85], [.2, .12, .08]], .04, .14, 1.4);
    return ctex(k);
  }
  function brickTex() {
    const k = canvas(512, 512), g = k.getContext('2d'), rnd = U.rng(71), bh = 32, bw = 96;
    g.fillStyle = css([.7, .66, .6]); g.fillRect(0, 0, 512, 512);
    speck(g, 512, 512, rnd, 3000, [[.55, .52, .47], [.82, .79, .73]], .2, .5, 1.3);
    for (let r = 0; r < 512 / bh; r++) for (let x = (r % 2 ? -bw / 2 : 0); x < 512; x += bw) {
      const c = [.47 + rnd() * .1, .3 + rnd() * .06, .23 + rnd() * .05], x0 = x + 3, y0 = r * bh + 3, w = bw - 6, h = bh - 6;
      g.fillStyle = css(c); g.fillRect(x0, y0, w, h);
      for (let i = 0; i < 14; i++) { g.fillStyle = css(mul(c, .75 + rnd() * .5), .25); g.fillRect(x0 + rnd() * w, y0 + rnd() * h, 2 + rnd() * 8, 1 + rnd() * 3); }
      const gr = g.createLinearGradient(0, y0, 0, y0 + h); gr.addColorStop(0, 'rgba(255,220,190,.14)'); gr.addColorStop(1, 'rgba(0,0,0,.18)'); g.fillStyle = gr; g.fillRect(x0, y0, w, h);
      const sx = g.createLinearGradient(x0, 0, x0 + w, 0); sx.addColorStop(0, 'rgba(0,0,0,0)'); sx.addColorStop(.6, 'rgba(0,0,0,0)'); sx.addColorStop(1, 'rgba(20,10,5,' + (rnd() * .25) + ')'); g.fillStyle = sx; g.fillRect(x0, y0, w, h);
    }
    // 위로 갈수록 그을음
    const so = g.createLinearGradient(0, 0, 0, 512); so.addColorStop(0, 'rgba(30,24,20,.28)'); so.addColorStop(.5, 'rgba(30,24,20,.05)'); so.addColorStop(1, 'rgba(30,24,20,0)'); g.fillStyle = so; g.fillRect(0, 0, 512, 512);
    return ctex(k);
  }
  function slateTex() {
    const k = canvas(512, 512), g = k.getContext('2d'), rnd = U.rng(81), s = 128;
    g.fillStyle = '#2a2826'; g.fillRect(0, 0, 512, 512);
    for (let y = 0; y < 512; y += s) for (let x = 0; x < 512; x += s) { const c = [.32 + rnd() * .08, .31 + rnd() * .07, .3 + rnd() * .07]; g.fillStyle = css(c); g.fillRect(x + 3, y + 3, s - 6, s - 6); for (let i = 0; i < 40; i++) { g.strokeStyle = css(mul(c, rnd() < .5 ? .8 : 1.2), .2); g.lineWidth = 1; g.beginPath(); const yy = y + 3 + rnd() * (s - 6); g.moveTo(x + 3, yy); g.lineTo(x + s - 3, yy + (rnd() - .5) * 10); g.stroke(); } }
    return ctex(k);
  }
  function barkTex() {
    const k = canvas(256, 256), g = k.getContext('2d'), rnd = U.rng(91);
    g.fillStyle = css([.36, .27, .19]); g.fillRect(0, 0, 256, 256);
    for (let i = 0; i < 260; i++) { const x = rnd() * 256; g.strokeStyle = css(rnd() < .5 ? [.2, .15, .1] : [.55, .45, .34], .2 + rnd() * .3); g.lineWidth = 1 + rnd() * 3; g.beginPath(); g.moveTo(x, 0); g.bezierCurveTo(x + (rnd() - .5) * 20, 80, x + (rnd() - .5) * 20, 170, x + (rnd() - .5) * 10, 256); g.stroke(); }
    return ctex(k);
  }
  function ringTex() {           // 장작의 잘린 면: 나이테
    const k = canvas(128, 128), g = k.getContext('2d'), rnd = U.rng(97);
    g.fillStyle = css([.78, .62, .42]); g.fillRect(0, 0, 128, 128);
    for (let r = 60; r > 2; r -= 3 + rnd() * 3) { g.strokeStyle = css([.55, .4, .25], .35 + rnd() * .3); g.lineWidth = 1 + rnd(); g.beginPath(); g.arc(64 + rnd() * 2, 64 + rnd() * 2, r, 0, 7); g.stroke(); }
    g.strokeStyle = css([.3, .2, .12], .6); g.lineWidth = 5; g.beginPath(); g.arc(64, 64, 61, 0, 7); g.stroke();
    return ctex(k);
  }
  function emberTex() {          // 타는 장작: 검게 그을린 바탕에 붉은 틈
    const k = canvas(256, 128), g = k.getContext('2d'), rnd = U.rng(131);
    g.fillStyle = '#1a120c'; g.fillRect(0, 0, 256, 128);
    for (let i = 0; i < 70; i++) { const x = rnd() * 256, y = rnd() * 128, l = 10 + rnd() * 40; g.strokeStyle = 'rgba(255,' + (90 + rnd() * 90 | 0) + ',30,' + (.5 + rnd() * .5) + ')'; g.lineWidth = 1 + rnd() * 2.5; g.beginPath(); g.moveTo(x, y); g.lineTo(x + l, y + (rnd() - .5) * 8); g.stroke(); }
    for (let i = 0; i < 40; i++) { const x = rnd() * 256, y = rnd() * 128; g.strokeStyle = 'rgba(255,120,40,.7)'; g.lineWidth = 1; g.beginPath(); g.moveTo(x, y); g.lineTo(x + (rnd() - .5) * 6, y + 8 + rnd() * 10); g.stroke(); }
    return ctex(k);
  }
  function flameTex() {
    const k = canvas(128, 256), g = k.getContext('2d');
    const gr = g.createRadialGradient(64, 200, 4, 64, 170, 110); gr.addColorStop(0, 'rgba(255,246,200,1)'); gr.addColorStop(.25, 'rgba(255,196,90,.95)'); gr.addColorStop(.55, 'rgba(240,110,30,.6)'); gr.addColorStop(1, 'rgba(160,40,10,0)');
    g.fillStyle = gr; g.beginPath(); g.moveTo(64, 6); g.bezierCurveTo(98, 90, 124, 150, 104, 214); g.quadraticCurveTo(64, 256, 24, 214); g.bezierCurveTo(4, 150, 30, 90, 64, 6); g.fill();
    return ctex(k);
  }
  function glowTex() {
    const k = canvas(128, 128), g = k.getContext('2d'), gr = g.createRadialGradient(64, 64, 0, 64, 64, 64);
    gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(.3, 'rgba(255,255,255,.4)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 128, 128); return ctex(k);
  }
  function blobTex() {
    const k = canvas(128, 128), g = k.getContext('2d'), gr = g.createRadialGradient(64, 64, 0, 64, 64, 64);
    gr.addColorStop(0, 'rgba(0,0,0,.6)'); gr.addColorStop(.5, 'rgba(0,0,0,.3)'); gr.addColorStop(1, 'rgba(0,0,0,0)'); g.fillStyle = gr; g.fillRect(0, 0, 128, 128); return ctex(k);
  }
  function frostTex() {          // 겨울 유리창 가의 성에
    const k = canvas(256, 256), g = k.getContext('2d'), rnd = U.rng(101);
    for (let i = 0; i < 900; i++) {
      const side = rnd() * 4 | 0, t = rnd(), d = Math.pow(rnd(), 2.2) * 70, x = side === 0 ? d : side === 1 ? 256 - d : t * 256, y = side === 2 ? d : side === 3 ? 256 - d : t * 256;
      const a = rnd() * 6.28, l = 3 + rnd() * 10 * (1 - d / 70); g.strokeStyle = 'rgba(255,255,255,' + (.12 + rnd() * .25) * (1 - d / 80) + ')'; g.lineWidth = .7; g.beginPath(); g.moveTo(x, y); g.lineTo(x + Math.cos(a) * l, y + Math.sin(a) * l); g.stroke();
    }
    ['l', 'r', 't', 'b'].forEach(s => { const gr = s === 'l' ? g.createLinearGradient(0, 0, 50, 0) : s === 'r' ? g.createLinearGradient(256, 0, 206, 0) : s === 't' ? g.createLinearGradient(0, 0, 0, 50) : g.createLinearGradient(0, 256, 0, 190); gr.addColorStop(0, 'rgba(255,255,255,.3)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 256, 256); });
    return ctex(k);
  }
  // 창밖: 눈 덮인 들, 먼 산과 나무 줄. 빛깔은 때에 따라 곱한다(L.land). 사람이 그린 풍경이 아니라 바깥의 결을 옮긴 것
  function viewTex() {
    const cw = 1024, ch = 512, k = canvas(cw, ch), g = k.getContext('2d'), rnd = U.rng(111), hz = ch * .52;
    // 먼 산 두 겹
    const ridge = (y0, amp, col, sm) => { g.fillStyle = css(col); g.beginPath(); g.moveTo(0, ch); for (let x = 0; x <= cw; x += 8) g.lineTo(x, y0 - amp * (U.fbm(x / sm + y0, y0 * .1) - .3)); g.lineTo(cw, ch); g.fill(); };
    ridge(hz - 6, 120, [.66, .7, .8], 220); ridge(hz + 4, 70, [.56, .6, .68], 140);
    // 먼 나무 줄
    for (let x = 0; x < cw; x += 3) { const h = 6 + U.fbm(x / 40, 3) * 26; if (U.fbm(x / 90, 9) < .42) continue; g.fillStyle = css([.36, .36, .38], .8); g.fillRect(x, hz + 8 - h, 2.4, h); }
    // 눈 들판
    const sn = g.createLinearGradient(0, hz + 6, 0, ch); sn.addColorStop(0, css([.84, .86, .9])); sn.addColorStop(1, css([.95, .96, .98])); g.fillStyle = sn; g.fillRect(0, hz + 6, cw, ch - hz);
    // 논두렁과 그루터기 줄
    for (let i = 0; i < 9; i++) { const y = hz + 12 + Math.pow(i / 9, 1.8) * (ch - hz); g.strokeStyle = css([.55, .5, .44], .35); g.lineWidth = 1 + i * .5; g.beginPath(); g.moveTo(0, y); for (let x = 0; x <= cw; x += 16) g.lineTo(x, y + Math.sin(x / 140 + i) * (2 + i)); g.stroke(); }
    speck(g, cw, ch - hz, rnd, 1600, [[.6, .54, .45]], .15, .35, 1.3);
    // 가까운 잎 진 나무 둘과 전봇대
    const tree = (x, y, h) => { g.strokeStyle = css([.25, .21, .18]); const br = (x0, y0, a, l, w, d) => { if (d > 6 || l < 3) return; const x1 = x0 + Math.cos(a) * l, y1 = y0 - Math.sin(a) * l; g.lineWidth = w; g.beginPath(); g.moveTo(x0, y0); g.lineTo(x1, y1); g.stroke(); br(x1, y1, a + .35 + rnd() * .3, l * .72, w * .66, d + 1); br(x1, y1, a - .35 - rnd() * .3, l * .72, w * .66, d + 1); }; br(x, y, 1.57, h * .4, h * .06, 0); };
    tree(cw * .18, hz + 40, 110); tree(cw * .83, hz + 30, 80);
    g.fillStyle = css([.3, .28, .26]); g.fillRect(cw * .62, hz - 70, 4, 96); g.fillRect(cw * .62 - 14, hz - 64, 32, 3);
    g.strokeStyle = 'rgba(40,36,34,.6)'; g.lineWidth = 1; g.beginPath(); g.moveTo(0, hz - 40); g.quadraticCurveTo(cw * .32, hz - 30, cw * .62 - 14, hz - 63); g.moveTo(cw * .62 + 18, hz - 63); g.quadraticCurveTo(cw * .85, hz - 40, cw, hz - 52); g.stroke();
    // 위쪽은 비운다(하늘이 비친다)
    g.globalCompositeOperation = 'destination-out'; g.fillStyle = '#000';
    const cut = (y0, amp, sm) => { g.beginPath(); g.moveTo(0, 0); for (let x = 0; x <= cw; x += 8) g.lineTo(x, y0 - amp * (U.fbm(x / sm + y0, y0 * .1) - .3) - 1); g.lineTo(cw, 0); g.fill(); };
    cut(hz - 6, 120, 220);
    g.globalCompositeOperation = 'source-over';
    tree(cw * .18, hz + 40, 110); tree(cw * .83, hz + 30, 80);                   // 하늘 쪽으로 뻗은 가지를 다시 그린다
    g.fillStyle = css([.3, .28, .26]); g.fillRect(cw * .62, hz - 70, 4, 96); g.fillRect(cw * .62 - 14, hz - 64, 32, 3);
    return ctex(k);
  }
  function starTex() {
    const k = canvas(512, 256), g = k.getContext('2d'), rnd = U.rng(121);
    for (let i = 0; i < 160; i++) { const x = rnd() * 512, y = rnd() * 150, r = rnd() < .1 ? 1.3 : .7; g.fillStyle = 'rgba(255,250,235,' + (.4 + rnd() * .6) + ')'; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); }
    const m = g.createRadialGradient(400, 50, 0, 400, 50, 22); m.addColorStop(0, 'rgba(255,250,235,1)'); m.addColorStop(.35, 'rgba(255,250,235,1)'); m.addColorStop(.42, 'rgba(255,250,235,.25)'); m.addColorStop(1, 'rgba(255,250,235,0)');
    g.fillStyle = m; g.fillRect(370, 20, 60, 60);
    return ctex(k);
  }
  function patchTex() {          // 낮음 설정의 바닥 빛 자리: 창살 넷
    const k = canvas(256, 256), g = k.getContext('2d');
    g.filter = 'blur(6px)'; g.fillStyle = '#fff';
    for (const [x, y] of [[0, 0], [1, 0], [0, 1], [1, 1]]) g.fillRect(14 + x * 118, 14 + y * 118, 110, 110);
    return ctex(k, false);
  }

  /* ---------- 바깥 농막의 그림(objects3d.js 의 house 가 쓴다). 방과 같은 나무와 회벽 ---------- */
  let EXT = null;
  RM.extTex = function () {
    if (EXT) return EXT;
    const P2 = 320;
    // 벽: 아래는 세로 널판(방의 징두리와 같은 빛깔, 바깥이라 조금 바랬다), 위는 회벽
    const wk = canvas(2.4 * P2, 2.1 * P2), g = wk.getContext('2d'), rnd = U.rng(201), cw = wk.width, ch = wk.height, top = ch - .82 * P2;
    g.fillStyle = css([.9, .86, .78]); g.fillRect(0, 0, cw, ch);
    mottle(g, cw, ch, rnd, 140, 20, 110, [[.95, .92, .86], [.8, .75, .66], [.86, .8, .7]], .06, .18); speck(g, cw, ch, rnd, 2200, [[.58, .54, .48], [1, 1, .96]], .05, .18, 1.2);
    for (let x = -rnd() * 40; x < cw; x += .12 * P2) board(g, x, top, .12 * P2, ch - top, [.5, .36, .24], rnd, true, { vary: .18, knot: .15, gap: .6 });
    g.fillStyle = css([.42, .29, .19]); g.fillRect(0, top - .045 * P2, cw, .045 * P2); soft(g, 0, top, cw, 4, 8, .45);
    const dirt = g.createLinearGradient(0, ch - .3 * P2, 0, ch); dirt.addColorStop(0, 'rgba(60,44,30,0)'); dirt.addColorStop(1, 'rgba(60,44,30,.35)'); g.fillStyle = dirt; g.fillRect(0, ch - .3 * P2, cw, .3 * P2);
    edge(g, 0, 0, cw, ch, 't', .22 * P2, .3);
    // 문: 세로 널 넷과 Z 자 띠장
    const dk = canvas(256, 576), d = dk.getContext('2d'), r2 = U.rng(203);
    for (let x = 0; x < 256; x += 64) board(d, x, 0, 64, 576, [.5, .34, .21], r2, true, { vary: .14, knot: .25, gap: .7 });
    d.fillStyle = css([.42, .28, .17]); [70, 470].forEach(y => { soft(d, 8, y + 4, 240, 46, 10, .5); d.fillRect(8, y, 240, 46); });
    d.save(); d.translate(128, 293); d.rotate(-.9); soft(d, -225, -20, 450, 42, 10, .45); d.fillRect(-225, -23, 450, 42); d.restore();
    // 지붕: 검푸른 기와 줄
    const rk = canvas(512, 512), q = rk.getContext('2d'), r3 = U.rng(205);
    q.fillStyle = css([.25, .27, .3]); q.fillRect(0, 0, 512, 512);
    for (let y = 0; y < 512; y += 32) { const gr = q.createLinearGradient(0, y, 0, y + 32); gr.addColorStop(0, 'rgba(255,255,255,.10)'); gr.addColorStop(.7, 'rgba(0,0,0,0)'); gr.addColorStop(1, 'rgba(0,0,0,.35)'); q.fillStyle = gr; q.fillRect(0, y, 512, 32); for (let x = (y / 32 % 2) * 21; x < 512; x += 42) { q.fillStyle = 'rgba(0,0,0,.25)'; q.fillRect(x, y, 2, 32); } }
    speck(q, 512, 512, r3, 3000, [[.4, .42, .46], [.15, .16, .18]], .1, .3, 1.2);
    // 창: 안에서 비치는 불빛과 양옆의 커튼(바깥에서 본 방)
    const gk = canvas(256, 224), w2 = gk.getContext('2d');
    const gl = w2.createRadialGradient(128, 130, 10, 128, 120, 170); gl.addColorStop(0, '#fff1c8'); gl.addColorStop(.5, '#f2b768'); gl.addColorStop(1, '#8a4a22'); w2.fillStyle = gl; w2.fillRect(0, 0, 256, 224);
    w2.fillStyle = 'rgba(250,236,210,.9)'; for (const s of [0, 1]) { w2.beginPath(); const x0 = s ? 256 : 0, k = s ? -1 : 1; w2.moveTo(x0, 0); w2.lineTo(x0 + k * 62, 0); w2.quadraticCurveTo(x0 + k * 30, 120, x0 + k * 40, 224); w2.lineTo(x0, 224); w2.fill(); }
    w2.fillStyle = 'rgba(70,40,22,.55)'; w2.fillRect(0, 178, 256, 46);       // 창턱 그늘
    // 연기
    const sk = canvas(128, 128), m2 = sk.getContext('2d'), sg = m2.createRadialGradient(64, 64, 0, 64, 64, 64); sg.addColorStop(0, 'rgba(255,255,255,.55)'); sg.addColorStop(.5, 'rgba(255,255,255,.22)'); sg.addColorStop(1, 'rgba(255,255,255,0)'); m2.fillStyle = sg; m2.fillRect(0, 0, 128, 128);
    EXT = { wall: ctex(wk), door: ctex(dk), roof: ctex(rk), glow: ctex(gk), smoke: ctex(sk), bark: barkTex(), ring: ringTex() };
    EXT.roof.repeat.set(1.6, 1);
    return EXT;
  };
  RM.rbox = (w, h, d, r, seg) => rbox(w, h, d, r, seg);

  /* ================= 모양 ================= */
  // 모서리가 둥근 상자. 각진 상자보다 빛을 받는 가장자리가 생겨 덜 투박하다
  function rbox(w, h, d, r, seg) {
    seg = seg || 2; r = Math.max(1e-4, Math.min(r, w / 2 - 1e-4, h / 2 - 1e-4, d / 2 - 1e-4));
    const n = seg * 2 + 1, g = new THREE.BoxGeometry(1, 1, 1, n, n, n), p = g.attributes.position, nm = g.attributes.normal, v = new THREE.Vector3(), q = new THREE.Vector3(), hs = .5 / n;
    const hx = w / 2 - r, hy = h / 2 - r, hz = d / 2 - r;
    for (let i = 0; i < p.count; i++) {
      v.fromBufferAttribute(p, i); const sx = Math.sign(v.x), sy = Math.sign(v.y), sz = Math.sign(v.z);
      q.set(v.x - sx * hs, v.y - sy * hs, v.z - sz * hs).normalize();
      nm.setXYZ(i, q.x, q.y, q.z); p.setXYZ(i, q.x * r + sx * hx, q.y * r + sy * hy, q.z * r + sz * hz);
    }
    own.push(g); return g;
  }
  // 네 점으로 된 판. 점은 보이는 쪽에서 볼 때 시계 반대로 적는다
  function quad(a, b, c, d, uv) {
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute([...a, ...b, ...c, ...d], 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(uv || [0, 0, 1, 0, 1, 1, 0, 1], 2)); g.setIndex([0, 1, 2, 0, 2, 3]); g.computeVertexNormals(); own.push(g); return g;
  }
  // 벽 모양(2D, m). uv 는 모양의 크기에 맞춘다
  function shapeGeo(pts, holes, ww, hh) {
    const sh = new THREE.Shape(pts.map(p => new THREE.Vector2(p[0], p[1])));
    (holes || []).forEach(hp => sh.holes.push(new THREE.Path(hp.map(p => new THREE.Vector2(p[0], p[1])))));
    const g = new THREE.ShapeGeometry(sh), p = g.attributes.position, uv = g.attributes.uv;
    for (let i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / ww, p.getY(i) / hh);
    own.push(g); return g;
  }
  function cyl(rt, rb, h, seg, open) { const g = new THREE.CylinderGeometry(rt, rb, h, seg || 16, 1, !!open); own.push(g); return g; }
  function put(geo, m, x, y, z, par, o) {
    const e = new THREE.Mesh(geo, m); e.position.set(x, y, z); o = o || {};
    if (o.ry) e.rotation.y = o.ry; if (o.rx) e.rotation.x = o.rx; if (o.rz) e.rotation.z = o.rz; if (o.s) e.scale.set(o.s[0], o.s[1], o.s[2]);
    e.castShadow = o.cast !== false; e.receiveShadow = o.recv !== false; (par || root).add(e); return e;
  }
  const grp = (x, y, z, ry, par) => { const g = new THREE.Group(); g.position.set(x, y, z); g.rotation.y = ry || 0; (par || root).add(g); return g; };

  /* ================= 방 짓기 ================= */
  function build() {
    if (RM.built) return;
    RM.built = true;
    scene = new THREE.Scene(); root = new THREE.Group(); scene.add(root);
    const Q = W3.Q || { shadow: 1024 }, shadow = Q.shadow > 0;
    // 재질
    const M = RM.M = {
      floor: sm({ map: floorTex(), roughness: .62 }),
      beam: sm({ color: C(.36, .24, .15), roughness: .75 }),
      beamL: sm({ color: C(.5, .35, .22), roughness: .7 }),
      oak: sm({ color: C(.62, .45, .29), roughness: .55 }),
      oakD: sm({ color: C(.42, .29, .18), roughness: .6 }),
      iron: sm({ color: C(.075, .072, .07), roughness: .55, metalness: .6 }),
      ironE: sm({ color: C(.12, .11, .1), roughness: .4, metalness: .7 }),
      brass: sm({ color: C(.72, .55, .3), roughness: .3, metalness: .9 }),
      enamel: sm({ color: C(.27, .47, .44), roughness: .28 }),
      cream: sm({ color: C(.93, .9, .83), roughness: .5 }),
      plaster: sm({ color: C(.88, .84, .76), roughness: .95 }),
      sheet: sm({ map: linenTex([.93, .91, .86], 52), roughness: .95 }),
      pillow: sm({ map: linenTex([.92, .88, .8], 53), roughness: .95 }),
      quilt: sm({ map: quiltTex(), roughness: .92, color: C(1.08, 1.08, 1.1) }),
      throw: sm({ map: plaidTex([.66, .4, .2], [.5, .28, .14], [.9, .78, .5]), roughness: 1 }),
      blanket: sm({ map: plaidTex([.78, .7, .54], [.56, .26, .18], [.3, .34, .4]), roughness: 1 }),
      cushion: sm({ map: linenTex([.64, .34, .2], 54), roughness: 1 }),
      rug: sm({ map: rugTex(), roughness: 1, transparent: false }),
      brick: sm({ map: brickTex(), roughness: .9 }),
      slate: sm({ map: slateTex(), roughness: .6 }),
      bark: sm({ map: barkTex(), roughness: 1 }),
      ring: sm({ map: ringTex(), roughness: .9 }),
      twine: sm({ color: C(.74, .62, .44), roughness: 1 }),
      pot: sm({ color: C(.62, .36, .24), roughness: .8 }),
      leaf: sm({ color: C(.32, .44, .26), roughness: .8 }),
      paper: sm({ color: C(.9, .86, .76), roughness: .9 }), paper2: sm({ color: C(.95, .93, .88), roughness: .85 }),
      book1: sm({ color: C(.44, .2, .16), roughness: .8 }), book2: sm({ color: C(.24, .32, .36), roughness: .8 }), book3: sm({ color: C(.6, .52, .34), roughness: .8 }),
      glass: sm({ color: C(.8, .88, .92), roughness: .05, transparent: true, opacity: .1, depthWrite: false }),
      curtain: sm({ map: linenTex([.88, .82, .7], 55), roughness: 1, side: THREE.DoubleSide })
    };
    M.floor.map.repeat.set(1, 1);
    // 벽은 바깥에서 보면 보이지 않는(한 면) 판이라, 그림자는 두 면 모두 드리우게 한다
    const wallM = (tex) => { const m = sm({ map: tex, roughness: .95 }); m.shadowSide = THREE.DoubleSide; return m; };
    L.curtain = M.curtain;

    /* ---------- 바닥과 벽과 천장 ---------- */
    const fl = new THREE.PlaneGeometry(W, D); fl.rotateX(-Math.PI / 2); own.push(fl); put(fl, M.floor, 0, 0, 0, root, { cast: false });
    // 뒷벽: 창 구멍
    const hole = [[WIN.x - WIN.w / 2 - X0, WIN.y0], [WIN.x - WIN.w / 2 - X0, WIN.y1], [WIN.x + WIN.w / 2 - X0, WIN.y1], [WIN.x + WIN.w / 2 - X0, WIN.y0]];
    const backT = wallTex(W, EH, { seed: 5, shade: [
      [STOVE.x - .55 - X0, 0, 1.0, 1.25, 50, .28],                          // 난로 뒤
      [BED.x0 - X0 - .02, 0, BED.x1 - BED.x0 + .04, .62, 22, .55],          // 침대 머리판 뒤
      [WIN.x - WIN.w / 2 - X0 - .03, WIN.y0 - .1, WIN.w + .06, .08, 10, .45] // 창턱 밑
    ] });
    put(shapeGeo([[0, 0], [W, 0], [W, EH], [0, EH]], [hole], W, EH), wallM(backT), X0, 0, Z0, root, { cast: true });
    // 앞벽(문이 있는 벽): 카메라 뒤에 있어서 보이지 않는다. 빛을 막으려고 둔다
    const front = put(shapeGeo([[0, 0], [W, 0], [W, EH], [0, EH]], null, W, EH), wallM(backT), X1, 0, Z1, root, { ry: Math.PI });
    // 박공벽 둘(왼쪽, 오른쪽)
    const gable = [[0, 0], [D, 0], [D, EH], [D / 2, RH], [0, EH]];
    const leftT = wallTex(D, RH, { seed: 7, gable: true, shade: [[Z1 - STOVE.z - .55, 0, 1.1, 1.3, 50, .3]] });
    const rightT = wallTex(D, RH, { seed: 9, gable: true, shade: [[0, 0, BED.z1 - BED.z0 + .02, .6, 20, .5]] });
    put(shapeGeo(gable, null, D, RH), wallM(leftT), X0, 0, Z1, root, { ry: Math.PI / 2 });
    put(shapeGeo(gable, null, D, RH), wallM(rightT), X1, 0, Z0, root, { ry: -Math.PI / 2 });
    // 창의 깊이(벽 두께)
    const wx0 = WIN.x - WIN.w / 2, wx1 = WIN.x + WIN.w / 2, zi = Z0, zo = Z0 - WT;
    put(quad([wx0, WIN.y0, zi], [wx0, WIN.y0, zo], [wx0, WIN.y1, zo], [wx0, WIN.y1, zi]), M.plaster, 0, 0, 0);
    put(quad([wx1, WIN.y0, zo], [wx1, WIN.y0, zi], [wx1, WIN.y1, zi], [wx1, WIN.y1, zo]), M.plaster, 0, 0, 0);
    put(quad([wx0, WIN.y1, zo], [wx1, WIN.y1, zo], [wx1, WIN.y1, zi], [wx0, WIN.y1, zi]), M.plaster, 0, 0, 0);
    // 천장: 뒤와 앞의 비탈. 소나무 널을 서까래 위에 깔았다
    const LS = Math.hypot(D / 2, RH - EH), cT = ceilTex(W, LS), cM = sm({ map: cT, roughness: .8 }); cM.shadowSide = THREE.DoubleSide;
    put(quad([X0, EH, Z0], [X1, EH, Z0], [X1, RH, 0], [X0, RH, 0]), cM, 0, 0, 0);
    put(quad([X1, EH, Z1], [X0, EH, Z1], [X0, RH, 0], [X1, RH, 0]), cM, 0, 0, 0);
    /* ---------- 뼈대: 기둥, 도리, 서까래, 마룻대 ---------- */
    const B = .11, slope = Math.atan2(RH - EH, D / 2);
    [[X0, Z0], [X1, Z0], [X0, Z1], [X1, Z1]].forEach(([x, z]) => put(rbox(B, EH, B, .012), M.beam, x + Math.sign(-x) * B * .3, EH / 2, z + Math.sign(-z) * B * .3));
    put(rbox(.09, RH - .02, .09, .012), M.beam, X0 + .03, (RH - .02) / 2, 0); put(rbox(.09, RH - .02, .09, .012), M.beam, X1 - .03, (RH - .02) / 2, 0);   // 박공벽 가운데 기둥
    put(rbox(W, B * 1.2, B, .014), M.beam, 0, EH - B * .4, Z0 + B * .35); put(rbox(W, B * 1.2, B, .014), M.beam, 0, EH - B * .4, Z1 - B * .35);       // 도리
    put(rbox(W + .02, B * 1.6, B * 1.1, .016), M.beam, 0, RH - B * .7, 0);                                                                           // 마룻대
    for (let x = X0 + .45; x < X1 - .2; x += .58) {
      for (const s of [-1, 1]) { const r = put(rbox(.075, .1, LS + .1, .01), M.beamL, x, (EH + RH) / 2 - .06, s * D / 4, root); r.rotation.x = s * slope; }
    }
    // 가로지른 보 하나: 방이 덜 높아 보이고 아늑하다
    put(rbox(W, .13, .12, .015), M.beam, 0, EH + .02, -.05);
    /* ---------- 창: 나무 틀, 십자 살, 유리, 성에, 창턱, 커튼 ---------- */
    const wf = grp(WIN.x, 0, Z0 - WT + .035);
    const fb = .055, fm = .03, ww = WIN.w, wh = WIN.y1 - WIN.y0, fy = (WIN.y0 + WIN.y1) / 2;
    put(rbox(ww, fb, .07, .008), M.oak, 0, WIN.y0 + fb / 2, 0, wf); put(rbox(ww, fb, .07, .008), M.oak, 0, WIN.y1 - fb / 2, 0, wf);
    put(rbox(fb, wh, .07, .008), M.oak, -ww / 2 + fb / 2, fy, 0, wf); put(rbox(fb, wh, .07, .008), M.oak, ww / 2 - fb / 2, fy, 0, wf);
    put(rbox(fm, wh - fb, .05, .006), M.oak, 0, fy, 0, wf); put(rbox(ww - fb, fm, .05, .006), M.oak, 0, fy, 0, wf);
    const gl = new THREE.PlaneGeometry(ww - fb, wh - fb); own.push(gl); put(gl, M.glass, 0, fy, -.012, wf, { cast: false, recv: false });
    const fr = basic({ map: frostTex(), transparent: true, opacity: .85, depthWrite: false }); put(gl, fr, 0, fy, -.008, wf, { cast: false, recv: false });
    put(rbox(ww + .16, .04, WT + .1, .01), M.oak, WIN.x, WIN.y0 - .02, Z0 - WT / 2 + .045);                                  // 창턱
    put(rbox(ww + .1, .05, .02, .006), M.oakD, WIN.x, WIN.y0 - .065, Z0 + .03);
    // 창턱의 작은 화분과 찻잔
    const pg = grp(WIN.x - .22, WIN.y0, Z0 - .02);
    put(cyl(.045, .035, .08, 18), M.pot, 0, .04, 0, pg);
    for (let i = 0; i < 9; i++) { const a = i * 2.4, l = put(rbox(.016, .07 + (i % 3) * .02, .03, .007), M.leaf, Math.cos(a) * .015, .1 + (i % 3) * .01, Math.sin(a) * .015, pg); l.rotation.set(Math.sin(a) * .5, a, Math.cos(a) * .5); }
    const cup = grp(WIN.x + .24, WIN.y0, Z0 - .01); put(cyl(.03, .025, .07, 18), M.cream, 0, .035, 0, cup);
    const hd = new THREE.TorusGeometry(.017, .005, 6, 12, Math.PI); own.push(hd); put(hd, M.cream, .032, .038, 0, cup, { rz: -Math.PI / 2 });
    // 커튼: 짧은 무명 커튼 둘을 양옆으로 묶었다
    put(cyl(.011, .011, ww + .34, 10), M.oakD, WIN.x, WIN.y1 + .1, Z0 + .07, root, { rz: Math.PI / 2 });
    for (const s of [-1, 1]) { const kb = new THREE.SphereGeometry(.02, 12, 8); own.push(kb); put(kb, M.oakD, WIN.x + s * (ww / 2 + .19), WIN.y1 + .1, Z0 + .07); put(rbox(.02, .02, .07, .006), M.oakD, WIN.x + s * (ww / 2 + .12), WIN.y1 + .1, Z0 + .035); }
    for (const s of [-1, 1]) {
      const cg = new THREE.PlaneGeometry(.2, wh + .12, 12, 16), cp = cg.attributes.position; own.push(cg);
      for (let i = 0; i < cp.count; i++) { const x = cp.getX(i), y = cp.getY(i), tie = Math.exp(-Math.pow((y + .05) / .12, 2)); cp.setZ(i, .018 * Math.sin((x + .1) / .2 * Math.PI * 4) * (1 - tie * .6)); cp.setX(i, x * (1 - tie * .55) - s * tie * .025); }
      cg.computeVertexNormals();
      put(cg, M.curtain, WIN.x + s * (ww / 2 + .02), fy + .02, Z0 + .06, root, { cast: true });
      put(rbox(.13, .025, .04, .01), M.twine, WIN.x + s * (ww / 2 + .02), fy - .03, Z0 + .07);
    }
    /* ---------- 창밖: 하늘, 별, 들 ---------- */
    const sky = new THREE.PlaneGeometry(14, 8, 1, 8); own.push(sky);
    const sc = new Float32Array(sky.attributes.position.count * 3); sky.setAttribute('color', new THREE.BufferAttribute(sc, 3));
    const skyM = basic({ vertexColors: true, fog: false, depthWrite: false }); put(sky, skyM, WIN.x, 2.2, Z0 - 9, root, { cast: false, recv: false });
    L.skyTop = new THREE.Color(); L.skyBot = new THREE.Color();
    L.paintSky = () => { const p = sky.attributes.position; for (let i = 0; i < p.count; i++) { const t = U.sstep(-1.2, 3, p.getY(i)); _c.copy(L.skyBot).lerp(L.skyTop, t); sc[i * 3] = _c.r; sc[i * 3 + 1] = _c.g; sc[i * 3 + 2] = _c.b; } sky.attributes.color.needsUpdate = true; };
    const stG = new THREE.PlaneGeometry(14, 7); own.push(stG); L.stars = basic({ map: starTex(), transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false, fog: false }); put(stG, L.stars, WIN.x, 3.2, Z0 - 8.9, root, { cast: false, recv: false });
    const ld = new THREE.PlaneGeometry(10, 5); own.push(ld); L.land = basic({ map: viewTex(), transparent: true, depthWrite: false, fog: false }); put(ld, L.land, WIN.x - .3, .95, Z0 - 6, root, { cast: false, recv: false });
    /* ---------- 난로: 왼쪽 뒤 구석의 무쇠 화목난로 ---------- */
    const hearth = put(rbox(.95, .04, .95, .012), M.slate, STOVE.x + .05, .02, STOVE.z + .05, root, { ry: STOVE.ry, cast: false });
    // 구석 두 벽에 붙인 벽돌 열막이
    put(new THREE.PlaneGeometry(1.0, 1.3).translate(0, .65, 0), M.brick, X0 + .012, 0, STOVE.z + .08, root, { ry: Math.PI / 2, cast: false });
    put(new THREE.PlaneGeometry(1.0, 1.3).translate(0, .65, 0), M.brick, STOVE.x + .08, 0, Z0 + .012, root, { cast: false });
    // 열막이 가장자리의 나무 테
    put(rbox(.035, 1.32, .035, .008), M.oakD, X0 + .02, .66, STOVE.z + .58); put(rbox(.035, .035, 1.0, .008), M.oakD, X0 + .02, 1.31, STOVE.z + .08);
    put(rbox(.035, 1.32, .035, .008), M.oakD, STOVE.x + .58, .66, Z0 + .02); put(rbox(1.0, .035, .035, .008), M.oakD, STOVE.x + .08, 1.31, Z0 + .02);
    M.brick.map.repeat.set(.9, 1.15);
    const st = grp(STOVE.x, .04, STOVE.z, STOVE.ry); RM.stove = st;
    for (const [x, z] of [[-.17, -.15], [.17, -.15], [-.17, .15], [.17, .15]]) put(cyl(.022, .016, .14, 10), M.iron, x, .07, z, st);
    put(rbox(.48, .46, .3, .025), M.iron, 0, .37, -.06, st);                                                 // 몸통
    // 불 넣는 앞쪽: 가운데에 유리창(.26 x .2)이 난 무쇠 틀
    put(rbox(.48, .12, .14, .02), M.iron, 0, .54, .15, st); put(rbox(.48, .14, .14, .02), M.iron, 0, .21, .15, st);
    for (const s of [-1, 1]) put(rbox(.11, .22, .14, .015), M.iron, s * .185, .38, .15, st);
    put(rbox(.54, .035, .48, .012), M.ironE, 0, .615, 0, st);                                                 // 윗판
    put(rbox(.5, .03, .44, .01), M.ironE, 0, .155, 0, st);                                                    // 밑판
    // 앞문: 유리 둘레의 테. 유리 너머로 장작과 불이 보인다
    for (const [w, h, x, y] of [[.34, .035, 0, .118], [.34, .035, 0, -.118], [.035, .27, -.153, 0], [.035, .27, .153, 0]]) put(rbox(w, h, .025, .008), M.ironE, x, .38 + y, .228, st);
    const ins = grp(0, .38, .2, 0, st);
    const glw = new THREE.PlaneGeometry(.26, .2); own.push(glw);
    put(glw, basic({ color: C(.3, .1, .04) }), 0, 0, -.1, ins, { cast: false, recv: false });
    const et = emberTex(); L.ember = sm({ color: C(.16, .1, .07), map: et, emissive: C(1, .42, .14), emissiveMap: et, emissiveIntensity: 1.6, roughness: 1 });
    for (let i = 0; i < 3; i++) put(cyl(.022, .022, .22, 10), L.ember, (i - 1) * .015, -.07 + (i === 1 ? .03 : 0), -.07 + i * .025, ins, { rz: Math.PI / 2, ry: (i - 1) * .3, cast: false });
    put(new THREE.PlaneGeometry(.26, .05), basic({ map: glowTex(), color: C(1, .45, .12), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }), 0, -.085, -.02, ins, { cast: false, recv: false });   // 숯불
    const flT = flameTex(); fire = [];
    for (let i = 0; i < 5; i++) {
      const pm = basic({ map: flT, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, color: C(1, .9, .8), opacity: .95 }), fg = new THREE.PlaneGeometry(.085, .17).translate(0, .07, 0); own.push(fg);
      const p = put(fg, pm, (i - 2) * .042, -.07, -.04 + (i % 2) * .02, ins, { cast: false, recv: false }); p.userData = { x: p.position.x, sx: .8 + (i % 3) * .2, sy: .7 + ((i * 7) % 5) * .12 }; fire.push(p);
    }
    put(glw, sm({ color: C(.05, .04, .04), roughness: .05, metalness: .2, transparent: true, opacity: .18, depthWrite: false }), 0, 0, .022, ins, { cast: false, recv: false });
    put(rbox(.025, .06, .025, .008), M.brass, .2, .38, .245, st);                                             // 손잡이
    // 불빛이 번지는 자리(앞문 바로 앞)
    L.fireGlow = new THREE.Mesh(new THREE.PlaneGeometry(.9, .6), basic({ map: glowTex(), color: C(1, .5, .2), transparent: true, opacity: .6, blending: THREE.AdditiveBlending, depthWrite: false }));
    L.fireGlow.position.set(0, .36, .26); st.add(L.fireGlow);
    // 연통
    put(cyl(.065, .065, RH - .9, 18, true), M.iron, 0, .63 + (RH - .9) / 2, -.06, st);
    put(cyl(.075, .075, .04, 18), M.ironE, 0, .66, -.06, st);
    put(cyl(.075, .075, .03, 18), M.ironE, 0, 1.6, -.06, st);
    // 주전자
    const kp = [[0, 0], [.07, 0], [.085, .02], [.088, .06], [.075, .1], [.045, .125], [.02, .13], [.018, .145], [0, .148]].map(p => new THREE.Vector2(p[0], p[1]));
    const kg = new THREE.LatheGeometry(kp, 28); own.push(kg); const ke = grp(-.07, .633, .03, .6, st); put(kg, M.enamel, 0, 0, 0, ke);
    const sp = new THREE.TubeGeometry(new THREE.CatmullRomCurve3([new THREE.Vector3(.07, .04, 0), new THREE.Vector3(.12, .08, 0), new THREE.Vector3(.15, .13, 0)]), 8, .012, 8); own.push(sp); put(sp, M.enamel, 0, 0, 0, ke);
    const hdl = new THREE.TorusGeometry(.06, .007, 6, 16, Math.PI); own.push(hdl); put(hdl, M.iron, 0, .14, 0, ke);
    // 왼쪽 벽에 쌓은 장작더미: 잘린 면이 방 쪽을 본다
    const lp = grp(X0 + .2, 0, STOVE.z + 1.0, 0), lr = U.rng(7), lgE = new THREE.CircleGeometry(1, 14); own.push(lgE);
    [[3, .055], [2, .055], [2, .05], [1, .05]].forEach(([n, r], row) => { for (let i = 0; i < n; i++) {
      const rr = r * (.85 + lr() * .3), x = (i - (n - 1) / 2) * .115 + (row % 2 ? .02 : 0), y = .055 + row * .095, z = (lr() - .5) * .05, l = .34 + lr() * .06, lg = grp(x, y, z, (lr() - .5) * .12, lp);
      put(cyl(rr, rr * 1.02, l, 9), M.bark, 0, 0, 0, lg, { rx: Math.PI / 2 }); put(lgE, M.ring, 0, 0, l / 2 + .001, lg, { s: [rr, rr, 1], cast: false }); put(lgE, M.ring, 0, 0, -l / 2 - .001, lg, { s: [rr, rr, 1], ry: Math.PI, cast: false });
    } });
    // 장작 몇 개를 난로 옆 바닥에
    for (let i = 0; i < 3; i++) { const lg = grp(STOVE.x + .42 - i * .05, .04 + i * .065, Z0 + .2, .1 + i * .2); put(cyl(.035, .035, .34, 10), M.bark, 0, 0, 0, lg, { rz: Math.PI / 2 }); const e1 = new THREE.CircleGeometry(.035, 14); own.push(e1); put(e1, M.ring, .171, 0, 0, lg, { ry: Math.PI / 2, cast: false }); }
    /* ---------- 깔개와 안락의자 ---------- */
    const rg = new THREE.CircleGeometry(1, 64); rg.rotateX(-Math.PI / 2); own.push(rg);
    put(rg, M.rug, -.28, .006, -.12, root, { s: [.86, 1, .6], ry: .25, cast: false });
    const ch = grp(CHAIR.x, 0, CHAIR.z, CHAIR.ry); RM.chair = ch;             // 흔들의자: 난로를 보고 앉는다. 등살 사이로 불빛이 비친다
    // 흔들 다리: 둥글게 휜 나무 두 줄
    const rk = new THREE.Shape(); { const R0 = 1.25, a0 = -.36, a1 = .36, th = .035; for (let i = 0; i <= 16; i++) { const a = a0 + (a1 - a0) * i / 16; rk[i ? 'lineTo' : 'moveTo'](Math.sin(a) * R0, R0 - Math.cos(a) * R0); } for (let i = 16; i >= 0; i--) { const a = a0 + (a1 - a0) * i / 16; rk.lineTo(Math.sin(a) * (R0 - th), R0 - Math.cos(a) * (R0 - th) + th); } }
    const rkg = new THREE.ExtrudeGeometry(rk, { depth: .028, bevelEnabled: true, bevelSize: .006, bevelThickness: .006, bevelSegments: 2, curveSegments: 4 }); rkg.translate(0, 0, -.014); rkg.rotateY(Math.PI / 2); own.push(rkg);
    for (const s of [-1, 1]) put(rkg, M.oakD, s * .23, .006, 0, ch);
    for (const [x, z, h] of [[-.23, .17, .3], [.23, .17, .3], [-.23, -.19, .31], [.23, -.19, .31]]) put(cyl(.016, .019, h, 10), M.oak, x, h / 2 + .03, z, ch);
    put(rbox(.52, .045, .46, .018), M.oak, 0, .34, -.01, ch);                                             // 앉는 판
    put(rbox(.46, .07, .42, .034, 3), M.cushion, 0, .395, .0, ch);                                       // 방석
    const bk2 = grp(0, .34, -.21, 0, ch); bk2.rotation.x = -.2;                                          // 등받이: 기둥 둘, 살 다섯, 휜 윗살
    for (const s of [-1, 1]) put(cyl(.017, .02, .66, 10), M.oak, s * .22, .33, 0, bk2);
    for (let i = 0; i < 5; i++) { const x = (i - 2) * .085; put(cyl(.009, .011, .55, 8), M.oak, x, .3, -.004 * Math.abs(i - 2) * Math.abs(i - 2), bk2); }
    const tr = rbox(.52, .075, .035, .014, 3), tp = tr.attributes.position; for (let i = 0; i < tp.count; i++) tp.setZ(i, tp.getZ(i) - .25 * tp.getX(i) * tp.getX(i)); tr.computeVertexNormals();
    put(tr, M.oak, 0, .63, .005, bk2);
    put(rbox(.46, .04, .03, .012), M.oak, 0, .05, 0, bk2);
    for (const s of [-1, 1]) { put(rbox(.05, .03, .44, .014), M.oak, s * .25, .56, .0, ch); put(cyl(.012, .014, .19, 8), M.oak, s * .25, .46, .17, ch); }
    /* ---------- 침대: 오른쪽 벽, 머리는 뒷벽 ---------- */
    const bx = (BED.x0 + BED.x1) / 2, bz = (BED.z0 + BED.z1) / 2, bw = BED.x1 - BED.x0, bl = BED.z1 - BED.z0, bd = grp(bx, 0, bz); RM.bed = bd;
    put(rbox(bw, .2, bl, .02), M.oak, 0, .2, 0, bd);                                                          // 틀
    for (const [x, z] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) put(rbox(.07, .2, .07, .012), M.oakD, x * (bw / 2 - .04), .1, z * (bl / 2 - .04), bd);
    const hb = grp(0, 0, -bl / 2 + .03, 0, bd);                                                             // 머리판: 기둥 둘과 살
    for (const s of [-1, 1]) put(rbox(.07, .92, .07, .014), M.oakD, s * (bw / 2 - .035), .46, 0, hb);
    put(rbox(bw, .07, .05, .014), M.oak, 0, .88, 0, hb); put(rbox(bw - .1, .05, .035, .01), M.oak, 0, .52, 0, hb);
    for (let i = 0; i < 5; i++) put(rbox(.05, .32, .025, .008), M.oak, (i - 2) * .16, .7, 0, hb);
    const fb2 = grp(0, 0, bl / 2 - .03, 0, bd);                                                              // 발판: 낮은 기둥 둘과 살
    for (const s of [-1, 1]) put(rbox(.07, .58, .07, .014), M.oakD, s * (bw / 2 - .035), .29, 0, fb2);
    put(rbox(bw, .06, .05, .014), M.oak, 0, .56, 0, fb2); put(rbox(bw - .1, .045, .035, .01), M.oak, 0, .34, 0, fb2);
    for (let i = 0; i < 5; i++) put(rbox(.045, .2, .022, .007), M.oak, (i - 2) * .16, .45, 0, fb2);
    put(rbox(bw - .06, .16, bl - .1, .05), M.sheet, 0, .37, 0, bd);                                          // 요
    // 이불: 위가 둥글고 옆으로 조금 흘러내린다. 머리 쪽은 접혀서 흰 홑청이 보인다
    const qg = rbox(bw + .02, .1, bl - .5, .045, 3), qp = qg.attributes.position;
    for (let i = 0; i < qp.count; i++) { const x = qp.getX(i), y = qp.getY(i), z = qp.getZ(i); qp.setY(i, y + .012 * Math.sin(x * 17 + z * 5) * (y > 0 ? 1 : 0) + .006 * Math.sin(z * 23)); if (y < 0 && Math.abs(x) > bw / 2 - .05) qp.setY(i, y - .07); }
    qg.computeVertexNormals(); put(qg, M.quilt, 0, .48, .2, bd); M.quilt.map.repeat.set(2, 3);
    put(rbox(bw + .02, .06, .26, .03), M.sheet, 0, .5, -bl / 2 + .55, bd);                                  // 접은 홑청
    put(rbox(bw - .08, .05, .22, .025), M.quilt, 0, .54, -bl / 2 + .52, bd);
    put(rbox(.62, .13, .34, .065, 3), M.pillow, 0, .52, -bl / 2 + .24, bd, { rx: -.12 });                 // 베개
    put(rbox(bw + .04, .07, .42, .035), M.blanket, 0, .55, bl / 2 - .3, bd);                                // 발치의 모포
    /* ---------- 침대 옆 작은 탁자와 등불, 책 ---------- */
    const tb = grp(BED.x0 - .27, 0, Z0 + .2, .08);
    for (const [x, z] of [[-.12, -.1], [.12, -.1], [-.12, .1], [.12, .1]]) put(rbox(.035, .5, .035, .008), M.oakD, x, .25, z, tb);
    put(rbox(.34, .035, .28, .01), M.oak, 0, .515, 0, tb); put(rbox(.3, .02, .24, .006), M.oak, 0, .18, 0, tb);
    put(rbox(.2, .03, .15, .006), M.book1, .0, .21, 0, tb); put(rbox(.19, .025, .14, .006), M.book2, .01, .237, 0, tb, { ry: .1 });
    put(rbox(.16, .022, .12, .005), M.book3, -.07, .545, .05, tb, { ry: -.3 });
    const lm = grp(.06, .533, -.03, 0, tb);
    put(cyl(.05, .055, .02, 16), M.brass, 0, .01, 0, lm); put(cyl(.04, .04, .012, 16), M.brass, 0, .17, 0, lm);
    L.lampGlass = sm({ color: C(.95, .9, .78), emissive: C(1, .72, .4), emissiveIntensity: 0, roughness: .1, transparent: true, opacity: .45, depthWrite: false });
    put(cyl(.032, .038, .14, 18), L.lampGlass, 0, .09, 0, lm, { cast: false });
    for (const a of [0, 1.57, 3.14, 4.71]) put(cyl(.003, .003, .15, 4), M.brass, Math.cos(a) * .041, .09, Math.sin(a) * .041, lm);
    const ha = new THREE.TorusGeometry(.03, .003, 6, 16, Math.PI); own.push(ha); put(ha, M.brass, 0, .18, 0, lm);
    L.lampFlame = put(new THREE.PlaneGeometry(.02, .04), basic({ map: flT, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }), 0, .07, 0, lm, { cast: false, recv: false });
    /* ---------- 사진을 걸 자리: 침대 머리 위 뒷벽에 무명실 두 줄과 나무 집게 ---------- */
    const pw = grp(0, 0, Z0 + .012); RM.photoWall = pw;
    RM.wallHit = new THREE.Mesh(new THREE.PlaneGeometry(PHOTO.x1 - PHOTO.x0 + .1, .62), basic({ visible: false })); RM.wallHit.position.set((PHOTO.x0 + PHOTO.x1) / 2, 1.38, Z0 + .03); root.add(RM.wallHit);
    PHOTO.y.forEach((y, r) => {
      const pts = []; for (let i = 0; i <= 12; i++) { const t = i / 12, x = PHOTO.x0 + (PHOTO.x1 - PHOTO.x0) * t; pts.push(new THREE.Vector3(x, y - .05 * Math.sin(t * Math.PI), .008)); }
      const tg = new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts), 40, .0025, 5); own.push(tg); put(tg, M.twine, 0, 0, 0, pw, { cast: true });
      for (const x of [PHOTO.x0, PHOTO.x1]) put(cyl(.006, .004, .02, 6), M.brass, x, y + .002, .01, pw, { rx: Math.PI / 2 });
      for (let i = 0; i < HC.perRow; i++) {      // 집게: 사진 한 장에 하나. 둘째 토막에서 사진을 단다
        const t = (i + .5) / HC.perRow, x = PHOTO.x0 + (PHOTO.x1 - PHOTO.x0) * t, y2 = y - .05 * Math.sin(t * Math.PI);
        put(rbox(.012, .05, .012, .003), M.oak, x, y2 - .012, .015, pw, { rz: (i % 2 ? .05 : -.05) });
      }
    });
    /* ---------- 빛 ---------- */
    L.hemi = new THREE.HemisphereLight(C(.86, .86, .9), C(.6, .45, .32), .4); scene.add(L.hemi);
    L.sun = new THREE.DirectionalLight(0xffffff, 3); scene.add(L.sun); scene.add(L.sun.target);
    if (shadow) {
      L.sun.castShadow = true; L.sun.shadow.mapSize.set(Q.shadow, Q.shadow); const c = L.sun.shadow.camera; c.left = -3.2; c.right = 3.2; c.top = 3.2; c.bottom = -3.2; c.near = 2; c.far = 13; c.updateProjectionMatrix();
      L.sun.shadow.bias = -.0005; L.sun.shadow.normalBias = .02; L.sun.shadow.radius = 3;
    } else {
      // 그림자가 없으면 해가 벽을 지나 방 전체를 비춘다. 그래서 해는 끄고 창 모양의 빛 자리를 바닥에 깐다
      L.sun.visible = false; L.sun = new THREE.DirectionalLight(0xffffff, 0); scene.add(L.sun.target);
      L.patch = new THREE.Mesh(new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2), basic({ map: patchTex(), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false })); root.add(L.patch);
    }
    L.fire = new THREE.PointLight(C(1, .55, .24), HC.fireI, 7, 2); L.fire.position.set(STOVE.x + Math.sin(STOVE.ry) * .45, .42, STOVE.z + Math.cos(STOVE.ry) * .45); scene.add(L.fire);
    if (shadow && Q.id === 'high') { L.fire.castShadow = true; L.fire.shadow.mapSize.set(512, 512); L.fire.shadow.bias = -.004; L.fire.shadow.camera.near = .05; }
    L.fill = new THREE.SpotLight(0xffffff, 0, 0, 1.15, 1, 2); L.fill.position.set(.1, 1.75, Z1 - .05); L.fill.target.position.set(-.1, .4, Z0 + .5); scene.add(L.fill, L.fill.target);
    L.bounce = new THREE.PointLight(C(1, .6, .32), 0, 3, 2); L.bounce.position.set(STOVE.x + .05, 1.05, STOVE.z + .05); scene.add(L.bounce);      // 난로 위로 번지는 빛(그림자 없음). 난로 뒤 벽돌이 까맣게 되지 않게
    L.lamp = new THREE.PointLight(C(1, .68, .38), 0, 4, 2); scene.add(L.lamp);
    lm.updateWorldMatrix(true, false); L.lamp.position.copy(lm.localToWorld(new THREE.Vector3(0, .1, 0)));
    // 가구 밑 그늘: 깔개 위의 의자 다리
    const bl2 = basic({ map: blobTex(), transparent: true, depthWrite: false, opacity: .6 }), bg = new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2); own.push(bg);
    put(bg, bl2, CHAIR.x, .012, CHAIR.z, root, { s: [.7, 1, .62], ry: CHAIR.ry, cast: false, recv: false });
    root.updateMatrixWorld(true);
    light(GD.S.clock / CFG.dayLen, 0);
  }
  RM.build = build;

  /* ================= 방에서 하는 일 =================
     누를 수 있는 것은 셋이다. 사진 벽(사진 걸기), 흔들의자와 난로(쉬기), 침대(잠자리). 마우스를 올리면 이름이 뜬다. */
  const ray = new THREE.Raycaster(), _m = new THREE.Vector2();
  let hot = null, tipEl = null;
  function targets() { return [['wall', RM.wallHit], ['rest', RM.chair], ['rest', RM.stove], ['bed', RM.bed]].filter(t => t[1]); }
  function pick(e) {
    if (!RM.on || RM.busy() || GD.ui.modalOpen() || e.target !== W3.canvas) return null;
    _m.set(e.clientX / innerWidth * 2 - 1, -(e.clientY / innerHeight) * 2 + 1); ray.setFromCamera(_m, W3.cam);
    let best = null; for (const [id, o] of targets()) { const h = ray.intersectObject(o, true)[0]; if (h && (!best || h.distance < best.d)) best = { id, d: h.distance }; }
    return best && best.id;
  }
  function label(id) {
    if (id === 'wall') return '사진 벽';
    if (id === 'rest') { if (RM.resting) return '일어나기'; const n = nextPhase(); return n ? '쉬기 · ' + n.name + '까지' : '밤이 깊었어요'; }
    if (id === 'bed') return GD.sim.canSleep() ? '잠자리에 들기' : '잠자리 · 해 질 녘부터';
    return '';
  }
  function hover(id, e) {
    hot = id; W3.canvas.style.cursor = id ? 'pointer' : '';
    if (!tipEl) { tipEl = document.createElement('div'); tipEl.id = 'rtip'; tipEl.className = 'card'; document.body.appendChild(tipEl); }
    tipEl.style.display = id ? 'block' : 'none';
    if (id && e) { tipEl.textContent = label(id); tipEl.style.left = (e.clientX + 14) + 'px'; tipEl.style.top = (e.clientY + 12) + 'px'; }
  }
  window.addEventListener('mousemove', e => { if (RM.on) hover(pick(e), e); });
  window.addEventListener('mousedown', e => { if (e.button !== 0 || !RM.on || e.target !== W3.canvas) return; const id = pick(e); if (!id) { if (RM.resting) stopRest(); return; } hover(null); RM.act(id); });
  RM.act = function (id) {
    if (id === 'wall') return RM.wallOpen();
    if (id === 'rest') return RM.resting ? stopRest() : RM.rest();
    if (id === 'bed') { if (!GD.sim.canSleep()) { GD.ui.toast('해가 지면 잘 수 있어요', '흔들의자에서 쉬면 시간이 빨리 가요.'); return; } stopRest(); GD.ui.sleep(false); }
  };
  RM.busy = () => busy;

  /* ---------- 난로 앞에서 쉬기 ----------
     다음 때(새벽에서 낮, 낮에서 해 질 녘, 해 질 녘에서 밤)까지 시간이 빨리 흐른다(HC.restSpeed). 건너뛰지 않으므로
     그 사이에 일어날 일(때가 바뀜, 이웃이 오고 감, 구경꾼)은 평소와 똑같이 일어난다. 이웃을 바라보지 않으므로 바깥에서 앉아 있는 것보다 얻는 것이 없다. */
  function nextPhase() { const ph = GD.sim.phase(), P = CFG.phases, i = P.indexOf(ph); return i >= 0 && i < P.length - 1 ? P[i + 1] : null; }
  RM.rest = function () {
    if (!RM.on || RM.resting) return false;
    const n = nextPhase(); if (!n) { GD.ui.toast('밤이 깊었어요', '침대에서 하루를 마무리해요.'); return false; }
    RM.resting = n.id; GD.sim.speed = HC.restSpeed; RM.setView('rest'); GD.emit('rest', true); GD.ui.dirty(); return true;
  };
  function stopRest() { if (!RM.resting) return; RM.resting = null; GD.sim.speed = 1; if (RM.view === 'rest') RM.setView('main'); GD.emit('rest', false); GD.ui.dirty(); }
  RM.stopRest = stopRest;
  GD.on('phase', ph => { if (RM.resting && ph === RM.resting) stopRest(); });

  /* ---------- 잠자리 ----------
     어디서든 자는 단추(Z)는 그대로다. 집 안에서 잠들면 덤으로 장면이 하나 있다: 침대 머리와 사진 벽 쪽으로 다가가며 등불이 꺼지고 난로가 사그라든다.
     다음 날 아침에는 집 안에서 깬다. 창으로 새벽빛이 든다. 숫자(돈, 편안함, 단계)는 어디서 자든 같다. */
  RM.sleepScene = function (next) {
    if (!RM.on) return false;
    stopRest(); GD.sim.paused = true; RM.setView('bed'); RM.dimAt = performance.now(); RM.wakeIn = true;
    setTimeout(next, HC.sleepScene * 1000); return true;
  };
  RM.wake = function () {
    if (!RM.on || !RM.wakeIn) return false;
    RM.wakeIn = false; RM.dim = 0; RM.dimAt = 0; RM.setView('bed', true);
    setTimeout(() => { if (RM.on && RM.view === 'bed') RM.setView('main'); }, 2600);
    return true;
  };

  /* ---------- 벽에 사진 걸기 ----------
     그날 찍은 사진(photo.js 의 PH.today) 가운데 한 장을 골라 침대 머리 위의 실에 건다. 하루에 한 장이다. 같은 날 다시 고르면 그날의 사진을 바꾼다.
     벽에는 두 줄에 HC.perRow 장씩 걸린다. 다 차면 내릴 사진을 하나 고른다(가장 오래된 것을 먼저 권한다). 저장은 GD.S.house.wall 에 칸마다 작게 한다. */
  const CAP = () => HC.perRow * 2;
  const W_ = () => { const s = GD.S; if (!s.house || !Array.isArray(s.house.wall)) s.house = { wall: [] }; return s.house.wall; };
  const isToday = r => r && r.y === GD.S.year && r.d === GD.S.day;
  function slotPos(i) {
    const row = i < HC.perRow ? 0 : 1, k = i % HC.perRow, t = (k + .5) / HC.perRow, y = PHOTO.y[row];
    return { x: PHOTO.x0 + (PHOTO.x1 - PHOTO.x0) * t, y: y - .05 * Math.sin(t * Math.PI) - .022, rz: ((i * 7919) % 11 - 5) * .012 };
  }
  const texCache = {};
  function photoTex(id) {
    if (texCache[id]) return texCache[id];
    const src = GD.photo.img(id); if (!src) return null;
    const im = new Image(), t = new THREE.Texture(im); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4;
    im.onload = () => { t.needsUpdate = true; }; im.src = src; texCache[id] = t; return t;
  }
  let cards = null, cardG = null;
  function refreshWall() {
    if (!RM.built) return;
    if (!cards) { cards = new THREE.Group(); root.add(cards); cardG = { b: rbox(.168, .128, .004, .002, 1), p: new THREE.PlaneGeometry(.15, .1) }; }
    cards.children.slice().forEach(c => { cards.remove(c); c.traverse(o => { if (o.material && o.material.userData.own) o.material.dispose(); }); });
    W_().forEach((r, i) => {
      if (!r) return;
      const q = slotPos(i), g = grp(q.x, q.y, Z0 + .022, 0, cards); g.rotation.z = q.rz;
      put(cardG.b, RM.M.paper2, 0, -.064, 0, g, { cast: false });
      const t = photoTex(r.id), m = sm({ map: t || null, color: t ? 0xffffff : C(.62, .66, .7), roughness: .55 }); m.userData.own = 1;
      put(cardG.p, m, 0, -.056, .0025, g, { cast: false });
      g.userData.slot = i;
    });
  }
  RM.refreshWall = refreshWall;
  function hang(r, slot) {
    const w = W_(), rec = { id: r.id, sp: r.sp, sc: r.sc, st: r.st, y: GD.S.year, d: GD.S.day };
    if (slot == null) { slot = w.findIndex(isToday); if (slot < 0) slot = w.length < CAP() ? w.length : -1; }
    if (slot < 0) return false;
    w[slot] = rec; GD.state.saveNow(); refreshWall();
    RM.setView('wall'); clearTimeout(RM._back); RM._back = setTimeout(() => { if (RM.view === 'wall' && !GD.ui.modalOpen()) RM.setView('main'); }, 3800);
    const sc = r.sc ? GD.ui.h.sceneName(r.sp, r.sc) : '';
    GD.ui.toast('벽에 사진을 걸었어요', GD.SP[r.sp].name + (sc ? ' · ' + sc : '') + ' · ' + GD.S.year + '해째 ' + GD.S.day + '일째');
    return true;
  }
  RM.hang = hang;
  function cardHtml(r, attr, extra) {
    const h = GD.ui.h, src = GD.photo.img(r.id), sc = r.sc ? h.sceneName(r.sp, r.sc) : '';
    return '<div class="aslot on' + (extra || '') + '" ' + attr + '><i class="ph">' + (src ? '<img src="' + src + '" alt="">' : h.ic('cam')) + '</i><span>' + h.esc(GD.SP[r.sp].name + (sc ? ' · ' + sc : '')) + '</span>' + h.starRow(r.st, true) + '</div>';
  }
  function wallHtml(mode, pickId) {
    const h = GD.ui.h, w = W_(), td = GD.photo.today(), hungToday = w.findIndex(isToday);
    let o = '<div id="wallbox">';
    if (mode === 'swap') {
      const old = w.reduce((b, r, i) => r && (b < 0 || r.y * 100 + r.d < w[b].y * 100 + w[b].d) ? i : b, -1);
      o += '<p>벽이 다 찼어요. 내릴 사진을 골라요.</p><div class="wallgrid">' + w.map((r, i) => cardHtml(r, 'data-swap="' + i + '" title="' + h.when(r) + '"', i === old ? ' due' : '')).join('') + '</div>';
      return o + '</div>';
    }
    if (td.length) o += '<p>' + (hungToday >= 0 ? '오늘 건 사진을 바꿔요.' : '오늘 찍은 사진 가운데 한 장을 걸어요.') + '</p><div class="wallgrid pick">' + td.map(r => cardHtml(r, 'data-pick="' + r.id + '"', w[hungToday] && w[hungToday].id === r.id ? ' cov' : '')).join('') + '</div>';
    else o += '<p>오늘 찍은 사진이 없어요. 걷는 화면에서 V로 찍어 와요.</p>';
    const n = w.filter(Boolean).length;
    o += '<h3>벽 ' + n + ' / ' + CAP() + '</h3>' + (n ? '<div class="wallgrid small">' + w.map(r => r ? cardHtml(r, 'title="' + h.when(r) + '"') + '' : '').join('') + '</div>' : '<p class="dim">아직 걸린 사진이 없어요.</p>');
    return o + '</div>';
  }
  RM.wallOpen = function () {
    if (!RM.on) return;
    stopRest(); RM.setView('wall');
    let chosen = null;
    const bind = () => {
      const box = document.getElementById('wallbox'); if (!box) return;
      box.onclick = e => {
        const pk = e.target.closest('[data-pick]'), sw = e.target.closest('[data-swap]');
        if (pk) {
          chosen = GD.photo.today().find(r => r.id === pk.dataset.pick); if (!chosen) return;
          const w = W_(); if (w.findIndex(isToday) < 0 && w.length >= CAP()) { document.getElementById('mb').innerHTML = wallHtml('swap'); bind(); return; }
          GD.ui.close(); hang(chosen);
        } else if (sw && chosen) { GD.ui.close(); hang(chosen, +sw.dataset.swap); }
      };
    };
    GD.ui.modal('사진 벽', wallHtml(), [['닫기', () => { setTimeout(() => { if (RM.view === 'wall') RM.setView('main'); }, 300); }]], { wide: true, after: bind });
  };

  /* ================= 글쇠 ================= */
  // R: 문 앞이면 들어가고, 방 안이면 나온다. 방 안에서는 Esc 로도 나온다. ui.js 가 부른다
  RM.key = function (code) {
    if (RM.on && RM.resting && (code === 'Escape' || code === 'KeyC')) { stopRest(); return true; }
    if (code === 'KeyC' && RM.on) return RM.rest() || true;
    if (code === 'KeyR') { if (RM.on) return RM.leave(); if (RM.near) return RM.enter(); return false; }
    if (code === 'Escape' && RM.on) return RM.leave();
    return false;
  };
  GD.on('zone', () => { if (RM.on) { show(false); } });
  GD.on('morning', () => { if (RM.on && !RM.wakeIn) RM.exitNow(); });
  const told = {};
  function tipOnce(id, msg, sub) { if (told[id]) return; told[id] = 1; GD.emit('toast', { msg, sub }); }
})();
