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
  /* 바깥 농막 (12월 2일 다듬음, GD-40 집 1차). 집 안(room.js)과 같은 집으로 보이게 했다.
     아래는 세로 널판, 위는 회벽, 따뜻한 나무 기둥과 도리, 두 장의 지붕과 처마 널, 박공의 회벽, 커튼 너머 불빛이 비치는 창,
     널판 문과 작은 차양, 돌 디딤돌, 뒤 왼쪽(집 안의 난로 자리) 지붕을 뚫고 나온 연통과 연기, 문 옆 장작더미, 왼쪽의 장독대.
     그림(나무결, 회벽, 기와)은 room.js 의 RM.extTex 가 그린다. 모양이 같은 것은 한 번만 만든다(rg). */
  const RG = {};
  const rg = (w, h, d, r) => { const k = [w, h, d, r].join(); return RG[k] || (RG[k] = GD.room.rbox(w * MU, h * MU, d * MU, r * MU, 2)); };
  let X = null;
  function houseMats() {
    if (X) return X;
    const T = GD.room.extTex();
    X = {
      wall: mat(C(1, 1, 1), { map: T.wall, roughness: .92, envMapIntensity: .3 }), door: mat(C(1, 1, 1), { map: T.door, roughness: .8 }),
      roof: mat(C(1, 1, 1), { map: T.roof, roughness: .7, envMapIntensity: .5 }), post: mat(C(.44, .3, .19), { roughness: .8 }), trim: mat(C(.52, .37, .24), { roughness: .78 }),
      plaster: mat(C(.9, .86, .78), { roughness: .95 }), iron: mat(C(.08, .08, .08), { roughness: .5, metalness: .6 }),
      glass: mat(C(.1, .12, .15), { roughness: .12, metalness: .2, envMapIntensity: 1.1, emissive: new THREE.Color(1, 1, 1), emissiveMap: T.glow, emissiveIntensity: 0 }),
      lamp: mat(C(.42, .4, .34), { roughness: .2, emissive: new THREE.Color(1, .62, .3), emissiveIntensity: 0 }),
      jar: mat(C(.27, .16, .1), { roughness: .28, envMapIntensity: 1 }), bark: mat(C(1, 1, 1), { map: T.bark, roughness: 1 }), ring: mat(C(1, 1, 1), { map: T.ring, roughness: .9 }),
      smoke: T.smoke
    };
    return X;
  }
  W3.smoke = [];
  function house(key) {      // 농막: 벽 2.4 x 1.8m, 처마 2.25m, 용마루 3.1m
    const c = H.centerK(key), a = W3.houseRot, g = groupAt(c[0], c[1], a), X = houseMats(), snow = GD.zone(W3.T.zone).cfg.snow;
    const b = (w, h, d, m, x, y, z) => box(w * MU, h * MU, d * MU, m, x * MU, y * MU, z * MU, g);
    const r = (w, h, d, rad, m, x, y, z, rx, rz, ry) => { const o = add(rg(w, h, d, rad), m, x * MU, y * MU, z * MU, g); o.rotation.set(rx || 0, ry || 0, rz || 0); return o; };
    const cy = (rt, rb, h, m, x, y, z, rx, rz) => { const o = add(G.post, m, x * MU, y * MU, z * MU, g); o.scale.set(rt * MU, h * MU, rt * MU); o.rotation.set(rx || 0, 0, rz || 0); return o; };
    // 바닥 돌과 벽
    r(2.66, .18, 2.06, .04, M.stone, 0, .09, 0);
    b(2.4, 2.1, 1.8, X.wall, 0, 1.2, 0);
    // 뼈대: 모서리 기둥, 문 기둥, 도리
    for (const [x, z] of [[-1.2, .9], [1.2, .9], [-1.2, -.9], [1.2, -.9]]) r(.13, 2.12, .13, .02, X.post, x, 1.21, z);
    for (const z of [.9, -.9]) r(2.5, .13, .13, .02, X.post, 0, 2.2, z);
    for (const x of [-1.2, 1.2]) r(.13, .13, 1.9, .02, X.post, x, 2.2, 0);
    // 박공: 회벽 세모와 가운데 기둥
    const tri = new THREE.Shape(); tri.moveTo(-.9 * MU, 0); tri.lineTo(.9 * MU, 0); tri.lineTo(0, .62 * MU); tri.closePath();
    const tg = G.gable || (G.gable = new THREE.ShapeGeometry(tri));
    for (const s of [-1, 1]) { const o = add(tg, X.plaster, s * 1.205 * MU, 2.26 * MU, 0, g); o.rotation.y = s * Math.PI / 2; r(.1, .62, .1, .015, X.post, s * 1.21, 2.56, 0); }
    // 지붕: 두 장. 처마가 앞뒤로 35cm, 옆으로 25cm 나온다
    const run = 1.25, rise = .86, L = Math.hypot(run, rise), sl = Math.atan2(rise, run);
    for (const s of [-1, 1]) {
      r(2.95, .1, L + .04, .02, X.roof, 0, 2.26 + rise / 2 + .05, s * run / 2, s * sl);
      if (snow) r(2.85, .06, L - .12, .03, M.snow, 0, 2.26 + rise / 2 + .13, s * (run / 2 - .02), s * sl);
      r(2.98, .13, .045, .015, X.trim, 0, 2.2, s * (run + .02));                                       // 처마 널
      for (const x of [-1.47, 1.47]) r(.045, .13, L + .06, .015, X.trim, x, 2.24 + rise / 2 + .03, s * run / 2, s * sl);   // 박공 널
    }
    r(3.0, .1, .16, .04, X.trim, 0, 2.26 + rise + .1, 0);                                               // 용마루
    // 창: 앞의 둘(문 양옆)과 뒤의 하나(집 안의 창 자리). 틀, 십자 살, 창턱, 커튼 너머 불빛
    const win = (x, z, f) => {
      b(.6, .52, .04, X.glass, x, 1.2, z + f * .005);
      r(.72, .06, .07, .015, X.trim, x, 1.49, z + f * .03); r(.78, .05, .14, .015, X.trim, x, .92, z + f * .06);
      for (const s of [-1, 1]) r(.06, .6, .07, .015, X.trim, x + s * .33, 1.2, z + f * .03);
      r(.035, .52, .05, .01, X.trim, x, 1.2, z + f * .03); r(.6, .035, .05, .01, X.trim, x, 1.2, z + f * .03);
    };
    win(-.78, .9, 1); win(.78, .9, 1); win(-.15, -.9, -1);
    // 문: 널판 문, 문틀, 작은 차양, 손잡이, 등
    b(.78, 1.78, .05, X.door, 0, 1.06, .91);
    for (const s of [-1, 1]) r(.08, 1.9, .08, .015, X.trim, s * .44, 1.1, .93); r(1.0, .09, .08, .015, X.trim, 0, 2.02, .93);
    r(1.15, .05, .5, .015, X.roof, 0, 2.12, 1.1, .32); for (const s of [-1, 1]) r(.04, .04, .45, .01, X.trim, s * .52, 2.05, 1.08, .32);
    { const k = add(G.sph, M.brass, .28 * MU, 1.05 * MU, .96 * MU, g, false); k.scale.setScalar(.035 * MU); }
    r(.1, .16, .1, .02, X.lamp, .62, 1.78, 1.0); r(.13, .03, .13, .01, X.iron, .62, 1.87, 1.0); r(.02, .02, .1, .005, X.iron, .62, 1.78, .95);
    // 디딤돌
    r(1.0, .1, .42, .04, M.stone, 0, .05, 1.2); r(.7, .07, .3, .03, M.stone, .05, .035, 1.55);
    // 연통과 연기: 집 안의 난로(뒤 왼쪽 구석) 위
    cy(.075, .075, 1.0, X.iron, -.78, 2.78, -.42); { const cap = add(G.roof, X.iron, -.78 * MU, 3.8 * MU, -.42 * MU, g); cap.scale.set(.16 * MU, .1 * MU, .16 * MU); }
    const sb = new THREE.Vector3(-.78 * MU, 3.9 * MU, -.42 * MU); g.updateMatrixWorld(true); g.localToWorld(sb);
    W3.smoke = [];
    for (let i = 0; i < 7; i++) { const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: X.smoke, color: 0xd9dce2, transparent: true, depthWrite: false, opacity: 0 })); sp.userData = { i, base: sb.clone() }; sp.raycast = () => { }; /* 연기는 가림 셈(사진)에 넣지 않는다. Sprite 의 셈은 카메라가 있어야 해서 오류가 난다 */ own.push(sp.material); W3.OBJ.add(sp); W3.smoke.push(sp); }
    // 문 오른쪽의 장작더미: 잘린 면이 앞을 본다
    const lr = U.rng(17);
    [[5, .06], [4, .06], [3, .055]].forEach(([n, rr], row) => { for (let i = 0; i < n; i++) {
      const x = .72 + (i - (n - 1) / 2) * .125 + (row % 2) * .02, y = .2 + rr + row * .105, z = 1.12, l = .3 + lr() * .05, q = rr * (.88 + lr() * .24);
      const o = add(G.bale, X.bark, x * MU, y * MU, z * MU, g); o.scale.set(q * MU, l * MU, q * MU); o.rotation.x = Math.PI / 2;
      const e = add(G.disc || (G.disc = new THREE.CircleGeometry(1, 10)), X.ring, x * MU, y * MU, (z + l / 2 + .002) * MU, g, false); e.scale.set(q * MU, q * MU, 1);
    } });
    r(.75, .04, .36, .01, X.trim, .72, .19, 1.12);
    // 장독대: 왼쪽 앞 모서리의 넓은 돌 위에 장독 셋
    r(.62, .12, .5, .04, M.stone, -1.62, .06, .5);
    const JP = G.jar || (G.jar = new THREE.LatheGeometry([[0, 0], [.1, 0], [.15, .04], [.19, .14], [.2, .2], [.18, .29], [.13, .35], [.1, .37], [.1, .39], [0, .39]].map(p => new THREE.Vector2(p[0], p[1])), 20));
    const LD = G.lid || (G.lid = new THREE.LatheGeometry([[0, .06], [.07, .055], [.12, .03], [.13, 0], [0, 0]].map(p => new THREE.Vector2(p[0], p[1])), 20));
    [[-1.74, .4, 1.15], [-1.5, .58, .9], [-1.7, .66, .75]].forEach(([x, z, k]) => {
      const j = add(JP, X.jar, x * MU, .12 * MU, z * MU, g); j.scale.setScalar(k * MU);
      const l = add(LD, X.jar, x * MU, (.12 + .39 * k) * MU, z * MU, g); l.scale.setScalar(k * MU);
      if (snow) { const sn = add(LD, M.snow, x * MU, (.12 + .39 * k + .012) * MU, z * MU, g, false); sn.scale.set(k * .92 * MU, k * .6 * MU, k * .92 * MU); }
    });
    // 막힘: 벽, 장작더미, 장독대
    const sol = (lx, lz, hw, hd) => { const wx = c[0] + (lx * Math.cos(a) + lz * Math.sin(a)) * MU, wz = c[1] + (-lx * Math.sin(a) + lz * Math.cos(a)) * MU; W3.solids.push({ x: wx, z: wz, hw: hw * MU, hd: hd * MU, a }); };
    W3.solids.push({ x: c[0], z: c[1], hw: 1.25 * MU, hd: .95 * MU, a });
    sol(.72, 1.12, .38, .2); sol(-1.62, .5, .33, .28);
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
    own.forEach(o => o.dispose && o.dispose()); own.length = 0; W3.traceObj = []; W3.trashObj = []; W3.solids.length = 0; W3.smoke = [];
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
    // 연통의 연기: 천천히 오르며 커지고 옅어진다. 바람에 조금 밀린다
    for (const sp of W3.smoke) { const u = (t * .09 + sp.userData.i / W3.smoke.length) % 1, b = sp.userData.base; sp.position.set(b.x + u * .35 + Math.sin(t * .6 + sp.userData.i) * .03 * u, b.y + u * .75, b.z - u * .12); sp.scale.setScalar(.08 + u * .4); sp.material.opacity = .62 * Math.min(1, u * 5) * (1 - u); }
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
  W3.houseGlow = () => X;
})();
