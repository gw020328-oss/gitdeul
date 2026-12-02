/* 깃들 데모: 땅 위의 물건
   집, 비닐하우스, 아이템(물꼬, 푯말, 가림막, 쉴 자리 등), 꾸밈(돌담, 정자), 자리 이름 팻말, 솟대, 흔적, 폐비닐.
   개수가 적어서 바뀔 때마다 통째로 다시 놓는다. 모형은 모두 데모용 임시 모형이다. */
(function () {
  const W3 = GD.w3, H = GD.hex, U = GD.util, V = GD.vis, WL = V.WL;
  const C = W3.C, mat = W3.mat;
  let M = null, G = null;
  const own = [];          // 다시 놓을 때 버릴 것들
  const texCache = {};

  function init() {
    G = W3.G;
    M = {
      wood: mat(C(.54, .42, .27), { roughness: .9 }), dark: mat(C(.33, .23, .15)), board: mat(C(.95, .92, .83), { roughness: .8 }),
      wall: mat(C(.95, .92, .85)), stone: mat(C(.56, .54, .5), { flatShading: true }), tile: mat(C(.2, .21, .25), { roughness: .7 }),
      snow: mat(C(.87, .885, .92), { roughness: .85, envMapIntensity: .3 }), straw: mat(C(.82, .7, .4), { roughness: 1 }),
      house: mat(C(.96, .97, .95), { roughness: .32, transparent: true, opacity: .9, envMapIntensity: .9 }), rib: mat(C(.6, .64, .61), { roughness: .6 }),
      trash: mat(C(.17, .18, .2), { roughness: .5, flatShading: true }), print: mat(C(.25, .2, .16), { roughness: 1 }), white: mat(C(.95, .95, .93), { roughness: .8 }),
      pot: mat(C(.26, .17, .12), { roughness: .35, envMapIntensity: .9 }), green: mat(C(.4, .5, .3), { roughness: 1 }), net: mat(C(.42, .5, .55), { roughness: .8 }),
      glow: new THREE.MeshBasicMaterial({ color: new THREE.Color(2.2, 1.35, .5) }),     // 창. 집 안(room.js)이 때에 맞춰 빛깔을 바꾼다: 낮에는 어두운 유리, 해 질 녘부터 불빛
      brass: mat(C(.72, .55, .3), { roughness: .35, metalness: .8 }),
      hint: new THREE.MeshBasicMaterial({ color: W3.LIN(0xfff2c4), transparent: true, opacity: .0, depthWrite: false, fog: false }),
      ring: new THREE.MeshBasicMaterial({ color: W3.LIN(0xfff6d8), transparent: true, opacity: .75, depthWrite: false, fog: false, side: THREE.DoubleSide })
    };
    G.post = new THREE.CylinderGeometry(1, 1, 1, 6); G.post.translate(0, .5, 0);
    G.gh = new THREE.CylinderGeometry(.17, .17, .74, 14, 1, false, 0, Math.PI); G.gh.rotateZ(Math.PI / 2); G.gh.rotateY(Math.PI / 2);
    G.rib = new THREE.TorusGeometry(.172, .006, 4, 10, Math.PI);
    G.hintGeo = new THREE.OctahedronGeometry(.03, 0);
    G.ringGeo = new THREE.RingGeometry(.1, .13, 24); G.ringGeo.rotateX(-Math.PI / 2);
    G.hexEdge = new THREE.RingGeometry(H.R * .9, H.R, 6, 1, Math.PI / 6); G.hexEdge.rotateX(-Math.PI / 2);
    G.hexRing = new THREE.RingGeometry(H.R * .79, H.R * .9, 6, 1, Math.PI / 6); G.hexRing.rotateX(-Math.PI / 2);
    G.hexFill = new THREE.CircleGeometry(H.R * .79, 6, Math.PI / 6); G.hexFill.rotateX(-Math.PI / 2);
    /* 가꾸는 화면에서 마우스가 올라간 칸: 두 겹 테두리와 옅은 속.
       바깥은 먹빛, 안쪽은 밝은 빛이라 눈밭에서도 어두운 땅에서도 보인다. 속은 고른 땅의 빛깔로 옅게 칠해 바뀔 모습을 미리 보인다. */
    const hov = new THREE.Group(), hm = (c, o) => new THREE.MeshBasicMaterial({ color: c, transparent: true, opacity: o, depthTest: false, fog: false });
    const a = new THREE.Mesh(G.hexRing, hm(0xfffaf0, .96)), b = new THREE.Mesh(G.hexFill, hm(0xffffff, .14)), e = new THREE.Mesh(G.hexEdge, hm(0x2c2823, .9));
    e.renderOrder = 999; a.renderOrder = 999; b.renderOrder = 998; hov.add(a, b, e); hov.visible = false; W3.scene.add(hov); W3.hover = hov;
    /* 가꾸는 화면에서 고른 땅과 같은 종류인 칸들의 표시. 속(아주 옅게), 밝은 띠, 먹빛 띠 세 겹이고, 모양은 W3.markType 이 그때그때 만든다 */
    const mk = new THREE.Group(), mm = (c, o) => new THREE.MeshBasicMaterial({ color: c, transparent: true, opacity: o, depthTest: false, depthWrite: false, fog: false, side: THREE.DoubleSide });
    [mm(0xfffaf0, .16), mm(0xfffaf0, .92), mm(0x2c2823, .85)].forEach((m, i) => { const o = new THREE.Mesh(new THREE.BufferGeometry(), m); o.renderOrder = 995 + i; o.frustumCulled = false; o.visible = false; mk.add(o); });
    mk.visible = false; W3.scene.add(mk); W3.mark = mk;
  }
  const add = (geo, m, x, y, z, parent, shadow) => { const o = new THREE.Mesh(geo, m); o.position.set(x, y, z); o.castShadow = shadow !== false; o.receiveShadow = true; parent.add(o); return o; };
  const box = (w, h, d, m, x, y, z, parent) => { const o = add(G.box, m, x, y - h / 2, z, parent); o.scale.set(w, h, d); return o; };
  const post = (r, h, m, x, y, z, parent) => { const o = add(G.post, m, x, y, z, parent); o.scale.set(r, h, r); return o; };
  const ground = (x, z) => Math.max(W3.sample(x, z), WL);
  function groupAt(x, z, ry) { const g = new THREE.Group(); g.position.set(x, ground(x, z) - .008, z); g.rotation.y = ry || 0; W3.OBJ.add(g); return g; }

  /* ---------- 집 ---------- */
  /* 크기는 실제 치수(m)로 적고 1/2.7 을 곱해 땅의 단위로 바꾼다(config.js: 1 은 약 2.7m, 두루미 1.5m 가 0.56).
     한 칸의 폭이 2.9m 라서 여느 집(8~10m)은 들어가지 않는다. 한 칸에 들어가는 가장 큰 실제 건물인 농막과 소형 비닐하우스의 치수를 쓴다. */
  const MU = 1 / 2.7;
  W3.houseRot = .42;         // 집이 돌아 있는 각. 문(앞, +z)의 자리를 room.js 가 같은 값으로 찾는다
  function house(key) {      // 농막: 벽 2.4 x 1.8m, 처마 2.25m, 용마루 3.1m
    const c = H.centerK(key), g = groupAt(c[0], c[1], W3.houseRot);
    const b = (w, h, d, m, x, y, z) => box(w * MU, h * MU, d * MU, m, x * MU, y * MU, z * MU, g);
    b(2.7, .15, 2.1, M.stone, 0, .075, 0); b(2.4, 2.1, 1.8, M.wall, 0, 1.2, 0);
    [-1.2, -.4, .4, 1.2].forEach(x => { b(.1, 2.1, .1, M.dark, x, 1.2, .9); b(.1, 2.1, .1, M.dark, x, 1.2, -.9); }); b(2.5, .1, .1, M.dark, 0, 2.2, .9);
    b(.8, 1.8, .06, M.dark, 0, 1.05, .91); [.5, 1.6].forEach(y => b(.74, .08, .03, M.wood, 0, y, .95)); { const k = add(G.sph, M.brass || M.wood, .28 * MU, 1.05 * MU, .96 * MU, g, false); k.scale.setScalar(.035 * MU); }      // 문의 띠장과 손잡이
    [-.82, .82].forEach(x => { const w = new THREE.Mesh(G.box, M.glow); w.scale.set(.62 * MU, .55 * MU, .05 * MU); w.position.set(x * MU, 1.18 * MU, .91 * MU); g.add(w); b(.72, .06, .07, M.dark, x, 1.45, .92); b(.06, .62, .07, M.dark, x, 1.45, .92); });
    const prism = (hw, hgt, len, m, y) => { const sh = new THREE.Shape(); sh.moveTo(-hw * MU, 0); sh.lineTo(hw * MU, 0); sh.lineTo(0, hgt * MU); sh.closePath(); const ge = new THREE.ExtrudeGeometry(sh, { depth: len * MU, bevelEnabled: false }); ge.translate(0, 0, -len * MU / 2); ge.rotateY(Math.PI / 2); own.push(ge); return add(ge, m, 0, y * MU, 0, g); };
    prism(1.25, .85, 2.9, M.tile, 2.25); if (GD.zone(W3.T.zone).cfg.snow) prism(1.08, .8, 2.76, M.snow, 2.37);
    b(.3, .8, .3, M.wall, .7, 3.0, -.3);
    b(1.6, .1, .4, M.dark, 0, .2, 1.1);
    [[-1.6, .3, .2], [-1.85, .0, .16], [-1.55, -.2, .13]].forEach(([x, z, r]) => { const p = add(G.sph, M.pot, x * MU, r * 1.05 * MU, z * MU, g); p.scale.set(r * MU, r * 1.15 * MU, r * MU); });
    W3.solids.push({ x: c[0], z: c[1], hw: 1.25 * MU, hd: .95 * MU, a: .42 });
  }
  function greenhouse(key) {      // 소형 단동 비닐하우스: 폭 2.6m, 높이 2.0m, 길이 2.8m
    const c = H.centerK(key), g = groupAt(c[0], c[1], 0), sx = 1.3 * MU / .17, sy = 2.0 * MU / .17, sz = 2.8 * MU / .74;
    add(G.gh, M.house, 0, 0, 0, g).scale.set(sx, sy, sz);
    for (const dz of [-1.38, -.69, 0, .69, 1.38]) add(G.rib, M.rib, 0, 0, dz * MU, g, false).scale.set(sx, sy, 1.6);
    W3.solids.push({ x: c[0], z: c[1], hw: 1.35 * MU, hd: 1.45 * MU, a: 0 });
  }
  function pavilion(key) {
    const c = H.centerK(key), g = groupAt(c[0], c[1], .3); g.scale.set(1.9, 2.6, 1.9);      // 정자: 바닥 2.4m, 기둥 2.1m, 지붕 끝 3.5m
    box(.46, .03, .46, M.dark, 0, .045, 0, g);
    for (const [x, z] of [[-.19, -.19], [.19, -.19], [-.19, .19], [.19, .19]]) post(.018, .3, M.dark, x, .04, z, g);
    const r = add(G.roof, M.tile, 0, .34, 0, g); r.scale.set(.42, .16, .42);
  }

  /* ---------- 아이템과 꾸밈 ---------- */
  const SLOT = [[.0, .34], [.3, -.17], [-.3, -.17], [.0, -.36], [.3, .17], [-.3, .17]];   // 한 칸에 여러 개가 놓일 때의 자리
  function item(id, key, slot) {
    const c = H.centerK(key), o = SLOT[slot % SLOT.length], x = c[0] + o[0], z = c[1] + o[1], g = groupAt(x, z, U.hashStr(key + id) % 6);
    if (id === 'watergate') { post(.012, .13, M.wood, -.06, 0, 0, g); post(.012, .13, M.wood, .06, 0, 0, g); box(.15, .016, .02, M.wood, 0, .135, 0, g); box(.1, .07, .012, M.dark, 0, .08, 0, g); }
    else if (id === 'sign') { post(.011, .2, M.wood, 0, 0, 0, g); const b = box(.13, .075, .012, M.board, 0, .225, 0, g); }
    else if (id === 'blind') { for (const px of [-.2, 0, .2]) post(.01, .26, M.wood, px, 0, 0, g); box(.44, .19, .012, M.straw, 0, .25, 0, g); }
    else if (id === 'rest') { const d = add(G.bale, M.straw, 0, .012, 0, g); d.scale.set(.15, .02, .15); for (let i = 0; i < 5; i++) { const a = i / 5 * 6.283; post(.006, .07, M.wood, Math.cos(a) * .17, 0, Math.sin(a) * .17, g); } }
    else if (id === 'nestbox') { post(.012, .3, M.wood, 0, 0, 0, g); box(.08, .1, .08, M.wood, 0, .38, 0, g); const h = add(G.sph, M.dark, 0, .34, .041, g, false); h.scale.set(.017, .017, .006); }
    else if (id === 'pathblock' || id === 'sandfence') { for (const px of [-.18, -.06, .06, .18]) post(.009, .14, M.wood, px, 0, 0, g); box(.42, .012, .012, M.wood, 0, .1, 0, g); box(.42, .012, .012, M.wood, 0, .14, 0, g); }
    else if (id === 'fishway') { for (let i = 0; i < 4; i++) box(.12, .02, .1, M.stone, 0, .02 + i * .022, -.15 + i * .1, g); }
    else if (id === 'bankgrass') { for (let i = 0; i < 9; i++) { const a = i * 2.4, r = .05 + (i % 3) * .05; const p = add(G.blade, M.green, Math.cos(a) * r, 0, Math.sin(a) * r, g, false); p.scale.set(.012, .16 + (i % 4) * .03, .012); p.rotation.z = (i % 3 - 1) * .2; } }
    else if (id === 'channelopen') { box(.3, .012, .05, M.net, 0, .02, 0, g); post(.008, .1, M.wood, -.15, 0, 0, g); post(.008, .1, M.wood, .15, 0, 0, g); }
    else { post(.011, .16, M.wood, 0, 0, 0, g); const s = add(G.sph, M.board, 0, .18, 0, g); s.scale.setScalar(.03); }
  }
  function wall(key, bagOut) {
    const c = H.centerK(key), r = U.rng(U.hashStr(key) + 3);
    for (let e = 0; e < 4; e++) {          // 여섯 변 가운데 네 변에 쌓는다
      const a0 = Math.PI / 180 * (30 + 60 * e), a1 = Math.PI / 180 * (90 + 60 * e), R2 = H.R * .93;
      for (let k = 0; k < 9; k++) for (let l = 0; l < 2; l++) {
        const t = (k + .5 * l) / 9, x = c[0] + (Math.cos(a0) * (1 - t) + Math.cos(a1) * t) * R2, z = c[1] + (Math.sin(a0) * (1 - t) + Math.sin(a1) * t) * R2, s = .024 + r() * .012;
        const o = add(G.rock, M.stone, x + (r() - .5) * .01, ground(x, z) + .016 + l * .034, z + (r() - .5) * .01, W3.OBJ); o.scale.set(s * 1.25, s * .9, s); o.rotation.set(r() * 3, r() * 3, r() * 3);
      }
    }
  }
  function nameTex(text) {
    if (texCache[text]) return texCache[text];
    const k = document.createElement('canvas'); k.width = 256; k.height = 96; const g = k.getContext('2d');
    g.fillStyle = '#f3ead4'; g.fillRect(0, 0, 256, 96); g.strokeStyle = '#8a6a45'; g.lineWidth = 6; g.strokeRect(3, 3, 250, 90);
    g.fillStyle = '#3d3a32'; g.textAlign = 'center'; g.textBaseline = 'middle'; let fs = 44; g.font = '600 ' + fs + 'px "Apple SD Gothic Neo","Noto Sans KR",sans-serif';
    while (g.measureText(text).width > 228 && fs > 18) { fs -= 2; g.font = '600 ' + fs + 'px "Apple SD Gothic Neo","Noto Sans KR",sans-serif'; }
    g.fillText(text, 128, 50);
    const t = new THREE.CanvasTexture(k); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; texCache[text] = t; return t;
  }
  function namePost(key, name) {          // 깃든 자리의 이름 팻말
    const c = H.centerK(key), x = c[0] + H.R * .42, z = c[1] + H.R * .42, g = groupAt(x, z, -.6);
    post(.013, .3, M.wood, -.11, 0, 0, g); post(.013, .3, M.wood, .11, 0, 0, g);
    box(.32, .12, .016, M.wood, 0, .33, 0, g);
    const m = new THREE.MeshStandardMaterial({ map: nameTex(name), roughness: .85 }); own.push(m);
    for (const s of [1, -1]) { const p = new THREE.Mesh(G.plane || (G.plane = new THREE.PlaneGeometry(.3, .1)), m); p.position.set(0, .27, s * .009); if (s < 0) p.rotation.y = Math.PI; g.add(p); }
  }
  function sotdae(zoneId) {               // 구역을 완성하면 서는 솟대
    const Z = GD.S.z[zoneId]; let key = Object.keys(Z.tiles).find(k => Z.tiles[k] === 'house');
    const c = key ? H.centerK(key) : H.center(Z.rings, -Z.rings), x = c[0] - H.R * .5, z = c[1] + H.R * .45, g = groupAt(x, z, .5);
    post(.016, .95, M.wood, 0, 0, 0, g);
    const b = add(G.sph, M.wood, .02, .98, 0, g); b.scale.set(.095, .04, .04);
    const hd = add(G.sph, M.wood, .12, 1.02, 0, g); hd.scale.setScalar(.028);
  }

  /* ---------- 흔적과 폐비닐 ---------- */
  W3.traceObj = []; W3.trashObj = [];
  function trace(t, i, board) {
    const g = groupAt(t.x, t.z, U.hashStr(t.sp + i) % 6); g.userData = { i };
    if (t.what === 'footprint') for (let k = 0; k < 4; k++) { const p = add(G.sph, M.print, (k % 2 ? .02 : -.02), .004, -.09 + k * .06, g, false); p.scale.set(.016, .004, .022); }
    else if (t.what === 'feather') { const p = add(G.sph, M.white, 0, .01, 0, g, false); p.scale.set(.012, .004, .06); p.rotation.y = .5; const q = post(.002, .05, M.white, 0, .008, .03, g); q.rotation.x = Math.PI / 2; }
    else if (t.what === 'dropping') for (let k = 0; k < 3; k++) { const p = add(G.sph, M.white, (k - 1) * .03, .006, (k % 2) * .025, g, false); p.scale.set(.018, .006, .015); }
    else if (t.what === 'tower') for (let k = 0; k < 7; k++) { const a = k * 2.2, r = k < 5 ? .05 : .015; const p = add(G.rock, M.stone, Math.cos(a) * r, .02 + (k >= 5 ? .03 : 0), Math.sin(a) * r, g, false); p.scale.setScalar(.028); }
    else { const p = add(G.sph, M.print, 0, .006, 0, g, false); p.scale.set(.04, .005, .04); }
    // 걷는 화면: 가까이 가면 옅게 반짝인다. 걷는 화면이 없는 구역: 판 위에 옅은 고리로 보인다.
    if (board) { const r = new THREE.Mesh(G.ringGeo, M.ring); r.position.y = .07; r.renderOrder = 5; g.add(r); g.userData.ring = r; }
    else { const h = new THREE.Mesh(G.hintGeo, M.hint.clone()); own.push(h.material); h.position.y = .16; g.add(h); g.userData.hint = h; }
    W3.traceObj[i] = g;
  }
  function trash(t, i) { const g = groupAt(t.x, t.z, i * 1.7); const o = add(G.rock, M.trash, 0, .02, 0, g); o.scale.set(.075, .022, .055); g.userData = { i }; W3.trashObj[i] = g; }

  /* ---------- 다시 놓기 ---------- */
  W3.rebuildObjects = function () {
    if (!M) init();
    for (const o of W3.OBJ.children.slice()) W3.OBJ.remove(o);
    own.forEach(o => o.dispose && o.dispose()); own.length = 0; W3.traceObj = []; W3.trashObj = []; W3.solids.length = 0;
    const zoneId = W3.T.zone, z = GD.zone(zoneId), Z = GD.S.z[zoneId], s = GD.S;
    for (const key in Z.tiles) { const t = Z.tiles[key]; if (t === 'house') house(key); else if (t === 'greenhouse') greenhouse(key); else if (t === 'pavilion') pavilion(key); }
    for (const key in Z.items) { let k = 0; for (const id in Z.items[key]) item(id, key, k++); }
    for (const key in Z.decor) if (Z.decor[key] === 'wall') wall(key);
    for (const sp in s.names) { const nm = s.names[sp]; if (nm.zone === zoneId && Z.tiles[nm.cell] !== undefined) namePost(nm.cell, nm.name); }
    if (Z.done) sotdae(zoneId);
    Z.traces.forEach((t, i) => { if (!t.found) trace(t, i, !z.hasWalk); });
    Z.trash.forEach((t, i) => { if (!t.got) trash(t, i); });
    W3.markType(W3.markId);      // 칸이 바뀌었으니 표시도 다시 두른다
  };
  /* 고른 땅(id)과 같은 종류인 칸들을 표시한다. id 가 없으면 지운다.
     같은 종류가 붙어 있으면 한 무리로 보고, 무리의 바깥 가장자리에만 두 겹 테두리(바깥 먹빛, 안쪽 밝은 빛)를 두른다. */
  W3.markId = null;
  W3.markType = function (id) {
    W3.markId = id || null; if (!M) init();
    const mk = W3.mark; if (!W3.markId) { mk.visible = false; return; }
    const Z = GD.S.z[W3.T.zone], R = H.R, D = Math.sqrt(3) * R, arr = [[], [], []], cs = [], sn = [];
    for (let i = 0; i < 6; i++) { const t = Math.PI / 6 + i * Math.PI / 3; cs.push(Math.cos(t)); sn.push(Math.sin(t)); }
    const put = (o, x, z) => o.push(x, ground(x, z) + .04, z);
    for (const key in Z.tiles) {
      if (Z.tiles[key] !== id) continue;
      const c = H.centerK(key), cx = c[0], cz = c[1];
      for (let i = 0; i < 6; i++) {
        const j = (i + 1) % 6, th = (i + 1) * Math.PI / 3;      // 꼭짓점 i 와 j 를 잇는 변. 그 너머 이웃은 th 쪽에 있다
        put(arr[0], cx, cz); put(arr[0], cx + R * cs[i], cz + R * sn[i]); put(arr[0], cx + R * cs[j], cz + R * sn[j]);
        if (Z.tiles[H.atK(cx + D * Math.cos(th), cz + D * Math.sin(th))] === id) continue;
        for (let b = 0; b < 2; b++) {
          const o = arr[2 - b], s0 = R * (b ? .92 : 1), s1 = R * (b ? .84 : .92);
          const ax = cx + s0 * cs[i], az = cz + s0 * sn[i], bx = cx + s0 * cs[j], bz = cz + s0 * sn[j], ex = cx + s1 * cs[j], ez = cz + s1 * sn[j], dx = cx + s1 * cs[i], dz = cz + s1 * sn[i];
          put(o, ax, az); put(o, bx, bz); put(o, ex, ez); put(o, ax, az); put(o, ex, ez); put(o, dx, dz);
        }
      }
    }
    mk.children.forEach((o, i) => { o.geometry.dispose(); o.geometry = new THREE.BufferGeometry(); o.visible = arr[i].length > 0; if (o.visible) o.geometry.setAttribute('position', new THREE.Float32BufferAttribute(arr[i], 3)); });
    mk.visible = true;
  };
  // 흔적의 반짝임: 가까울수록 또렷하다
  W3.objectsFrame = function (t, px, pz, walking) {
    for (let i = 0; i < W3.traceObj.length; i++) {
      const g = W3.traceObj[i]; if (!g) continue;
      if (g.userData.hint) { const d = Math.hypot(g.position.x - px, g.position.z - pz), h = g.userData.hint; h.visible = walking && d < 3.2; if (h.visible) { h.material.opacity = (1 - d / 3.2) * (.45 + .25 * Math.sin(t * 3 + i)); h.position.y = .16 + Math.sin(t * 1.7 + i) * .015; h.rotation.y = t; } }
      if (g.userData.ring) { g.userData.ring.scale.setScalar(1 + .12 * Math.sin(t * 2.4 + i)); }
    }
  };
  // ok 가 false 이면 바꿀 수 없는 칸(붉은 테두리). tint 는 속에 옅게 칠할 빛깔(고른 땅). 없으면 흰빛으로 아주 옅게.
  W3.showHover = function (key, ok, tint) {
    const hv = W3.hover; if (!hv) return; if (!key) { hv.visible = false; return; }
    const c = H.centerK(key), ch = hv.children;
    hv.position.set(c[0], ground(c[0], c[1]) + .04, c[1]); hv.visible = true;      // 땅 높이에 붙여야 칸과 어긋나 보이지 않는다
    ch[0].material.color.set(ok === false ? 0xf2b8a6 : 0xfffaf0); ch[2].material.color.set(ok === false ? 0x8a2f1c : 0x2c2823);
    ch[1].material.color.set(tint && ok !== false ? tint : 0xffffff); ch[1].material.opacity = tint && ok !== false ? .42 : .14;
  };
  W3.initObjects = init;
  W3.houseGlow = () => M && M.glow;
})();
