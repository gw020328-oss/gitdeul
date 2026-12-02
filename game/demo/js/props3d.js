/* 깃들 데모: 블렌더로 만든 물건 읽기
   models/props_<구역>.js 가 window.GD_PROPS[구역] 에 붙여 둔 물건을 three.js 의 모양(BufferGeometry)으로 푼다.
   물건은 tools/blender/build_props.py 가 만든다. 그림 방향은 docs/그림_방향.md.
   - 크기는 미터다. 땅에 놓을 때는 GD.props.MU(1/2.7)를 곱한다(게임의 1 은 약 2.7m).
   - 빛깔은 꼭짓점 빛깔뿐이다. 모든 물건이 무광 재질 하나(GD.props.material())를 함께 쓴다.
   - 발밑 가운데가 원점, 위가 +Y, 앞이 +Z.
   쓰는 법
     const g = GD.props.geo('field', 'bare_tree');                 // 같은 모양은 한 번만 푼다
     const m = new THREE.InstancedMesh(g, GD.props.material(), n);   // 여러 개는 InstancedMesh 로 한 번에 그린다
     GD.props.list('field')                                          // 그 구역의 물건 이름들 */
(function () {
  const GD = window.GD = window.GD || {};
  const PR = GD.props = { MU: 1 / 2.7 };
  const cache = {};
  let MAT = null;
  const dec = (b, T) => { const s = atob(b), u = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) u[i] = s.charCodeAt(i); return new T(u.buffer); };
  const toLin = x => (x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4));

  PR.list = zone => Object.keys((window.GD_PROPS || {})[zone] || {});
  PR.has = (zone, id) => !!((window.GD_PROPS || {})[zone] || {})[id];
  PR.info = (zone, id) => { const d = window.GD_PROPS[zone][id]; return { name: d.name, size: d.size, tris: d.tris }; };

  PR.geo = function (zone, id) {
    const key = zone + '/' + id; if (cache[key]) return cache[key];
    const d = window.GD_PROPS && window.GD_PROPS[zone] && window.GD_PROPS[zone][id];
    if (!d) throw new Error('물건이 없다: ' + key);
    const p = dec(d.p, Int16Array), n = dec(d.n, Int8Array), c = dec(d.c, Uint8Array), idx = dec(d.i, d.i32 ? Uint32Array : Uint16Array);
    const P = new Float32Array(p.length), Nn = new Float32Array(n.length), Cc = new Float32Array(c.length), lut = new Float32Array(256);
    for (let i = 0; i < 256; i++) lut[i] = toLin(i / 255);       // 빛깔은 sRGB 로 적혀 있다. three.js 는 선형 값을 바란다
    for (let i = 0; i < p.length; i++) P[i] = p[i] * d.s;
    for (let i = 0; i < n.length; i++) Nn[i] = n[i] / 127;
    for (let i = 0; i < c.length; i++) Cc[i] = lut[c[i]];
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(P, 3));
    g.setAttribute('normal', new THREE.BufferAttribute(Nn, 3));
    g.setAttribute('color', new THREE.BufferAttribute(Cc, 3));
    g.setIndex(new THREE.BufferAttribute(idx, 1));
    g.computeBoundingSphere(); g.computeBoundingBox();
    g.userData.prop = key;
    return (cache[key] = g);
  };

  // 모든 물건이 함께 쓰는 무광 재질. 게임 안이면 world3d.js 의 재질 틀(하늘 비침, WebGPU 갈래)을 따른다
  PR.material = function () {
    if (MAT) return MAT;
    const W3 = GD.w3;
    if (W3 && W3.mat) MAT = W3.mat(0xffffff, { vertexColors: true, roughness: .92, metalness: 0, envMapIntensity: .45 });
    else MAT = new THREE.MeshStandardMaterial({ color: 0xffffff, vertexColors: true, roughness: .92, metalness: 0 });
    return MAT;
  };

  // 하나만 놓을 때. x, z 는 게임 단위, y 는 땅 높이, ry 는 돌린 각도, k 는 실제 크기에 곱할 배율
  PR.mesh = function (zone, id, x, y, z, ry, k) {
    const m = new THREE.Mesh(PR.geo(zone, id), PR.material()), s = PR.MU * (k || 1);
    m.position.set(x || 0, y || 0, z || 0); m.rotation.y = ry || 0; m.scale.setScalar(s);
    m.castShadow = true; m.receiveShadow = true;
    return m;
  };
})();
