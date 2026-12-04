/* 깃들 데모: 봄 냇가 물고기의 지금 쓰는 모형 (12월 2일, 냇가 다시 잡기 첫 토막)
   코드로 만드는 매끈한 몸이다. 비늘은 그리지 않는다. 종마다 몸꼴, 등과 옆과 배의 빛깔, 옆구리의 띠, 지느러미의 띠로 알아보게 한다.

   갈아 끼울 자리: 민영의 GD-28 모형(어름치, 감돌고기 등)이 오면 그 종의 make 를 이 파일에서 바꾸면 된다.
   두루미의 models/crane_meshy_anim.js 처럼, 게임(actors.js)은 아래의 꼴만 본다.
     GD_FISH.has(id)                 이 파일에 그 종의 모형이 있는가
     GD_FISH.make(id, opts)          { group, height, length, width, real, update(dt, t, mode) }
       group: 몸의 가운데가 원점, 앞(머리)이 +Z, 위가 +Y, 1 단위 = 1 m (실제 크기). 게임이 키운다
       real: 실제 몸길이(m). 게임은 이것으로 보여 줄 크기를 정한다
       update: mode 는 idle, move, alert, feed, rest. 몸과 꼬리를 물결치듯 흔든다(점을 매 장면 옮긴다)
       opts.nuptial: 혼인색(번식기 수컷의 빛깔)
   물빛: 물고기는 물(world3d.js 의 '냇가의 물') 다음에 그린다. 물 높이(GD.vis.WL)보다 깊을수록 물빛을 입고,
   비스듬히 볼수록(물에 하늘이 비칠수록) 흐려진다. 갈아 끼우는 모형도 GD_FISH.material(색) 을 쓰면 같은 물빛을 입는다.

   근거 (game/demo/README.md 의 '봄 냇가 다시 잡기'에 출처를 적었다)
   - 어름치: 원통형, 길고 뭉툭한 주둥이. 등은 갈색, 배는 은백색. 옆구리의 작은 검은 점 7~8줄(여기서는 점 대신 옅은 줄 셋으로 줄였다).
     등지느러미와 꼬리지느러미에 검은 줄. 국립생물자원관, 국립생태원(2023)
   - 감돌고기: 가늘고 긴 몸, 뾰족한 주둥이. 흑갈색, 옆구리 가운데의 넓은 흑갈색 줄 하나. 가슴지느러미를 뺀 지느러미마다 검은 띠 둘.
     국립생물자원관(2018), 국립생태원(2023)
   - 피라미: 길고 납작한 방추형, 큰 뒷지느러미. 푸른 빛 등과 은백색 배, 눈 위의 붉은 점.
     번식기 수컷은 머리 아래가 검붉고 가슴, 배, 뒷지느러미의 앞 가장자리가 붉고 꼬리자루가 노랗다. 국립생물자원관, 백현민 외(2006) */
(function () {
  const PI = Math.PI;
  const lin = c => { const f = v => v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4); return [f(c[0]), f(c[1]), f(c[2])]; };
  const mix3 = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
  const ss = (a, b, x) => { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
  const band = (x, c, w) => 1 - ss(w * .55, w, Math.abs(x - c));          // c 둘레 너비 w 의 부드러운 띠
  // 몸의 단면: t(머리 0, 꼬리자루 1)에서의 반폭과 반높이(몸길이에 대한 비)
  function prof(P, t) { for (let i = 1; i < P.length; i++) if (t <= P[i][0]) { const a = P[i - 1], b = P[i], f = (t - a[0]) / (b[0] - a[0]), e = f * f * (3 - 2 * f); return [a[1] + (b[1] - a[1]) * e, a[2] + (b[2] - a[2]) * e, (a[3] || 0) + ((b[3] || 0) - (a[3] || 0)) * e]; } const l = P[P.length - 1]; return [l[1], l[2], l[3] || 0]; }

  /* ---------- 종마다 ---------- */
  const SP = {
    eoreumchi: {      // 어름치
      real: .3, metal: .06, rough: .6,
      prof: [[0, .004, .006, -.004], [.035, .034, .036, -.004], [.12, .062, .072], [.3, .08, .094, .004], [.5, .076, .09, .004], [.7, .056, .066], [.88, .033, .042], [1, .022, .03]],
      body(t, a, o) {   // a: 위 0, 옆 PI/2, 아래 PI
        const back = [.3, .23, .13], side = [.72, .58, .32], belly = [.9, .86, .74];
        let c = a < 1.1 ? mix3(back, side, ss(.35, 1.1, a)) : mix3(side, belly, ss(1.7, 2.4, a));
        const ln = Math.max(band(a, .95, .16), band(a, 1.3, .14), band(a, 1.62, .12)) * ss(.16, .28, t) * (1 - ss(.82, .95, t));      // 옆구리의 옅은 줄 셋 (실제는 작은 점 7~8줄)
        c = mix3(c, [.22, .17, .11], ln * .5);
        if (o.nuptial) c = mix3(c, [.2, .18, .16], ss(2.2, 2.8, a) * .8);       // 번식기 수컷은 배 쪽이 검어진다
        return mix3(c, [.5, .42, .3], ss(.06, 0, t) * .4);
      },
      fins: {
        dorsal: { t0: .33, t1: .52, h: .15, col: [.66, .58, .42], bands: [.3, .55, .8], bandCol: [.24, .19, .14] },
        anal: { t0: .72, t1: .83, h: .06, col: [.72, .64, .48] },
        caudal: { l: .21, sp: .12, fork: .35, col: [.64, .56, .4], bands: [.3, .55, .8], bandCol: [.26, .2, .15], across: true },
        pec: { t: .2, l: .09, col: [.62, .52, .34] }, pel: { t: .48, l: .06, col: [.62, .52, .34] }
      },
      eye: { t: .07, a: 1.15, r: .018 }
    },
    gamdol: {         // 감돌고기
      real: .09, metal: .03, rough: .65,
      prof: [[0, .003, .004, -.006], [.05, .026, .03, -.004], [.16, .05, .07], [.38, .06, .088, .004], [.62, .047, .066], [.85, .03, .04], [1, .021, .03]],
      body(t, a) {
        const back = [.25, .21, .16], side = [.47, .4, .3], belly = [.82, .78, .67];
        let c = a < 1.2 ? mix3(back, side, ss(.3, 1.2, a)) : mix3(side, belly, ss(1.95, 2.5, a));
        const st = band(a, PI / 2 + .05, .42) * (1 - ss(.92, 1, t));          // 주둥이부터 꼬리 시작까지 옆구리 가운데의 넓은 흑갈색 줄
        return mix3(c, [.12, .1, .08], st * .9);
      },
      fins: {           // 가슴지느러미를 뺀 지느러미마다 검은 띠 둘
        dorsal: { t0: .36, t1: .52, h: .13, col: [.84, .78, .6], bands: [.35, .72], bandCol: [.1, .09, .08] },
        anal: { t0: .7, t1: .8, h: .08, col: [.84, .78, .6], bands: [.35, .72], bandCol: [.1, .09, .08] },
        caudal: { l: .2, sp: .11, fork: .3, col: [.84, .78, .6], bands: [.38, .75], bandCol: [.1, .09, .08], across: true },
        pec: { t: .2, l: .1, col: [.86, .82, .68] }, pel: { t: .46, l: .08, col: [.84, .78, .6], bands: [.45], bandCol: [.12, .1, .08] }
      },
      eye: { t: .08, a: 1.1, r: .02 }
    },
    pirami: {         // 피라미
      real: .13, metal: .35, rough: .4,
      prof: [[0, .003, .005, -.002], [.05, .026, .04], [.18, .043, .09], [.4, .046, .1, .004], [.62, .036, .076], [.85, .022, .044], [1, .016, .032]],
      body(t, a, o) {
        const back = [.3, .4, .46], side = [.72, .78, .82], belly = [.94, .94, .92];
        let c = a < 1.05 ? mix3(back, side, ss(.3, 1.05, a)) : mix3(side, belly, ss(1.9, 2.4, a));
        c = mix3(c, [.84, .26, .2], band(t, .072, .045) * band(a, .78, .34) * .85);          // 눈 위의 붉은 점
        if (o.nuptial) {   // 번식기 수컷: 푸른빛이 짙고 옆구리에 붉은 기, 머리 아래가 검붉고 꼬리자루가 노랗다
          c = mix3(c, [.32, .52, .56], ss(.2, 1.9, a) * (1 - ss(1.9, 2.4, a)) * .7);
          c = mix3(c, [.86, .5, .42], ss(.9, 1.4, a) * (1 - ss(1.9, 2.3, a)) * ss(.25, .4, t) * (1 - ss(.75, .88, t)) * .55 * (.55 + .45 * Math.cos(t * 26)));
          c = mix3(c, [.42, .14, .12], ss(1.9, 2.6, a) * ss(.2, .1, t) * .85);
          c = mix3(c, [.86, .74, .3], ss(.86, .96, t) * .7);
        }
        return c;
      },
      fins: {
        dorsal: { t0: .42, t1: .54, h: .11, col: [.7, .72, .66] },
        anal: { t0: .63, t1: .82, h: .12, col: [.84, .82, .74], edge: [.86, .3, .22] },
        caudal: { l: .21, sp: .12, fork: .5, col: [.74, .74, .64] },
        pec: { t: .2, l: .1, col: [.86, .84, .76], edge: [.86, .3, .22] }, pel: { t: .48, l: .08, col: [.86, .84, .76], edge: [.86, .3, .22] }
      },
      eye: { t: .08, a: 1.15, r: .022 }
    }
  };

  /* ---------- 몸 만들기 ---------- */
  function build(S, o) {
    const NS = 30, NA = 26, pos = [], col = [], idx = [], push = (x, y, z, c) => { pos.push(x, y, z); const l = lin(c); col.push(l[0], l[1], l[2]); return pos.length / 3 - 1; };
    const L = 1, sec = t => prof(S.prof, t);
    // 몸통: 둥근 고리를 머리에서 꼬리자루까지 잇는다. 머리 끝은 점 하나로 모은다
    const tip = push(0, sec(0)[2], L * .5, S.body(0, 0, o)), rings = [];
    for (let i = 1; i <= NS; i++) {
      const t = Math.pow(i / NS, 1.15), p = sec(t), row = [];
      for (let j = 0; j < NA; j++) { const a = j / NA * 2 * PI, aa = a <= PI ? a : 2 * PI - a, belly = Math.cos(a) < 0 ? .92 : 1; row.push(push(Math.sin(a) * p[0], p[2] + Math.cos(a) * p[1] * belly, L * (.5 - t), S.body(t, aa, o))); }
      rings.push(row);
    }
    for (let j = 0; j < NA; j++) idx.push(tip, rings[0][(j + 1) % NA], rings[0][j]);
    for (let i = 0; i < NS - 1; i++) for (let j = 0; j < NA; j++) { const a = rings[i][j], b = rings[i][(j + 1) % NA], c = rings[i + 1][j], d = rings[i + 1][(j + 1) % NA]; idx.push(a, b, c, b, d, c); }
    const last = rings[NS - 1], endC = push(0, sec(1)[2], L * (.5 - 1), S.body(1, PI / 2, o)); for (let j = 0; j < NA; j++) idx.push(last[j], last[(j + 1) % NA], endC);
    // 지느러미: 바둑판처럼 잘게 나눠 띠의 빛깔을 칠한다
    const finCol = (F, u, v) => {      // u: 몸에서 끝 쪽(0~1), v: 앞에서 뒤(0~1)
      let c = F.col; const x = F.across ? v : u;
      if (F.bands) for (const b of F.bands) c = mix3(c, F.bandCol, band(x, b, .14));
      if (F.edge && o.nuptial) c = mix3(c, F.edge, ss(.35, 0, v) * .9);
      return mix3(c, [1, 1, 1], u * .08);
    };
    const sheet = (nu, nv, at, F) => { const g = []; for (let i = 0; i <= nu; i++) { const r = []; for (let j = 0; j <= nv; j++) { const p = at(i / nu, j / nv); r.push(push(p[0], p[1], p[2], finCol(F, i / nu, j / nv))); } g.push(r); } for (let i = 0; i < nu; i++) for (let j = 0; j < nv; j++) idx.push(g[i][j], g[i + 1][j], g[i][j + 1], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]); };
    const F = S.fins;
    // 등지느러미와 뒷지느러미: 몸에서 위(아래)로 솟고 뒤로 눕는다
    const vert = (D, up) => { const z0 = L * (.5 - D.t0), z1 = L * (.5 - D.t1), h = D.h * L; sheet(5, 6, (u, v) => { const z = z0 + (z1 - z0) * v, p = sec(D.t0 + (D.t1 - D.t0) * v), base = p[2] + (up ? p[1] : -p[1] * .92) * .94, hh = h * (1 - .72 * v) * (1 - .1 * u); return [0, base + (up ? 1 : -1) * hh * u, z - h * .55 * u * (.4 + v * .5)]; }, D); };
    if (F.dorsal) vert(F.dorsal, true); if (F.anal) vert(F.anal, false);
    // 꼬리지느러미: 꼬리자루에서 위아래로 갈라진다
    if (F.caudal) { const D = F.caudal, z0 = L * -.5 + .004, l = D.l * L, sp = D.sp * L; sheet(6, 8, (u, v) => { const w = v * 2 - 1, len = l * (1 - D.fork * (1 - Math.abs(w)) * .9) , ex = .35 + .65 * Math.abs(w); return [0, sec(1)[2] + w * (sec(1)[1] * .8 + sp * u * ex), z0 - len * u]; }, Object.assign({}, D, { across: false, bands: D.bands, x: 0 }));
      // 꼬리의 띠는 꼬리 길이를 가로지른다(u 쪽)
    }
    // 가슴지느러미와 배지느러미: 몸 옆 아래에서 뒤로 비스듬히 편다
    const pair = (D, down) => { if (!D) return; for (const sd of [1, -1]) { const p = sec(D.t), z0 = L * (.5 - D.t), l = D.l * L; sheet(3, 3, (u, v) => [sd * (p[0] * .78 + l * .7 * u + .002), p[2] - p[1] * (down ? .62 : .35) - l * .03 * u, z0 - l * (.15 + .8 * u) * (.6 + .4 * v) + l * .25 * v], D); } };
    pair(F.pec, false); pair(F.pel, true);
    // 눈: 머리 옆의 작은 공. 가운데는 검고 둘레는 금빛
    const E = S.eye, ep = sec(E.t), ez = L * (.5 - E.t), er = E.r * L;
    for (const sd of [1, -1]) {
      const cx = sd * Math.sin(E.a) * ep[0] * .92, cy = ep[2] + Math.cos(E.a) * ep[1] * .92, base = pos.length / 3, nU = 8, nV = 6;
      for (let i = 0; i <= nV; i++) for (let j = 0; j <= nU; j++) { const th = i / nV * PI, ph = j / nU * 2 * PI, nx = Math.cos(th), ny = Math.sin(th) * Math.cos(ph), nz = Math.sin(th) * Math.sin(ph), out = sd * nx; push(cx + nx * er * .6, cy + ny * er, ez + nz * er, out > .55 ? [.04, .04, .05] : out > .2 ? [.72, .6, .32] : [.6, .56, .48]); }
      for (let i = 0; i < nV; i++) for (let j = 0; j < nU; j++) { const a = base + i * (nU + 1) + j, b = a + 1, c = a + nU + 1, d = c + 1; idx.push(a, c, b, b, c, d); }
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3)); g.setIndex(idx); g.computeVertexNormals();
    return g;
  }

  /* ---------- 물빛을 입는 재질 ---------- */
  const WATER = lin([.16, .4, .4]);
  const mats = {};
  function material(id, S) {
    if (mats[id]) return mats[id];
    const GPU = !!(window.GD_GPU && THREE.WebGPURenderer), W3 = window.GD && GD.w3, WL = GD.vis.WL;
    const o = { vertexColors: true, roughness: S.rough, metalness: S.metal, envMap: W3 && W3.env, envMapIntensity: .35, side: THREE.DoubleSide, transparent: true };
    let m;
    if (GPU) {
      const N = THREE.TSL, { float, vec3, mix, clamp, pow, abs, normalize, max, positionWorld, cameraPosition, vertexColor } = N;
      m = new THREE.MeshStandardNodeMaterial(o);
      const dep = float(WL).sub(positionWorld.y), below = clamp(dep.mul(40), 0, 1), V = normalize(cameraPosition.sub(positionWorld)), F = pow(float(1).sub(abs(V.y)), 3);
      m.colorNode = mix(vertexColor(), vec3(WATER[0], WATER[1], WATER[2]), clamp(dep.mul(3.2).add(.15), 0, .65).mul(below));
      m.opacityNode = float(1).sub(F.mul(.8).mul(below));
    } else {
      m = new THREE.MeshStandardMaterial(o);
      m.onBeforeCompile = sh => {
        sh.uniforms.uWL = { value: WL }; sh.uniforms.uWater = { value: new THREE.Vector3(WATER[0], WATER[1], WATER[2]) };
        sh.vertexShader = 'varying vec3 vFwp;\n' + sh.vertexShader.replace('#include <project_vertex>', '#include <project_vertex>\nvFwp = (modelMatrix * vec4(transformed, 1.)).xyz;');
        sh.fragmentShader = 'uniform float uWL; uniform vec3 uWater; varying vec3 vFwp;\n' + sh.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
          float fdep = uWL - vFwp.y; vec3 fV = normalize(cameraPosition - vFwp); float fF = pow(1. - abs(fV.y), 3.);
          diffuseColor.rgb = mix(diffuseColor.rgb, uWater, clamp(fdep * 3.2 + .15 * step(0., fdep), 0., .65)); diffuseColor.a *= 1. - fF * .8 * clamp(fdep * 40., 0., 1.);`);
      };
      m.customProgramCacheKey = () => 'gdfish';
    }
    return (mats[id] = m);
  }

  /* ---------- 몸짓: 몸과 꼬리를 물결치듯 흔든다 ---------- */
  function make(id, opts) {
    const S = SP[id]; opts = opts || {};
    const geo = build(S, opts), rest = geo.attributes.position.array.slice(), P = geo.attributes.position, n = P.count;
    const mesh = new THREE.Mesh(geo, material(id + (opts.nuptial ? 'n' : ''), S));
    mesh.castShadow = true; mesh.receiveShadow = false; mesh.renderOrder = 3; mesh.frustumCulled = false;
    const real = S.real, group = new THREE.Group(); mesh.scale.setScalar(real); group.add(mesh);
    let ph = Math.random() * 6, amp = .5, fq = 4, pit = 0;
    const st = new Float32Array(n); for (let i = 0; i < n; i++) st[i] = .5 - rest[i * 3 + 2];      // 머리 끝 0, 꼬리자루 1, 꼬리 끝은 1을 넘는다
    function update(dt, t, mode) {
      dt = Math.min(dt, .1);
      const tf = mode === 'move' ? 11 : mode === 'alert' ? 2.5 : mode === 'feed' ? 6 : mode === 'rest' ? 2 : 4.5, ta = mode === 'move' ? 1 : mode === 'alert' ? .15 : mode === 'rest' ? .2 : .45;
      fq += (tf - fq) * Math.min(1, dt * 3); amp += (ta - amp) * Math.min(1, dt * 3); ph += fq * dt;
      pit += ((mode === 'feed' ? -.35 : 0) - pit) * Math.min(1, dt * 3); mesh.rotation.x = -pit;
      const A = .06 * amp, a = P.array;
      for (let i = 0; i < n; i++) { const s = st[i], e = .08 + .92 * s * s; a[i * 3] = rest[i * 3] + A * e * Math.sin(s * 5.2 - ph) - A * .08 * Math.sin(-ph); }
      P.needsUpdate = true;
    }
    update(0, 0, 'idle');
    const ys = [], zs = []; for (let i = 0; i < n; i++) { ys.push(rest[i * 3 + 1]); zs.push(rest[i * 3 + 2]); }
    return { group, mesh, real, height: (Math.max.apply(null, ys) - Math.min.apply(null, ys)) * real, length: (Math.max.apply(null, zs) - Math.min.apply(null, zs)) * real, width: S.prof.reduce((m, p) => Math.max(m, p[1]), 0) * 2 * real, update, kind: 'fish' };
  }

  window.GD_FISH = { ids: Object.keys(SP), has: id => !!SP[id], make, material: id => material(id, SP[id]), species: SP };
})();
