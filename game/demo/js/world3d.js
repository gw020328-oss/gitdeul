/* 깃들 데모: 3D 땅
   육각형 칸에서 지형을 만들어 낸다. 걷는 화면과 가꾸는 화면이 같은 땅을 본다.
   - 지형: 육각형 칸을 잘게 나눈 세모 그물. 칸의 경계에서 높이와 색이 섞인다.
   - 칸을 바꾸면 그 칸과 이웃 칸의 풀과 나무만 다시 만든다(예전 맛보기는 전부 다시 지어서 끊겼다).
   - 그래픽 설정(낮음, 보통, 높음)에 따라 화소 수, 그림자, 물 반사, 후처리, 풀의 양이 달라진다. */
(function () {
  const CFG = GD.CFG, U = GD.util, H = GD.hex, V = GD.vis, WL = V.WL;
  const W3 = GD.w3 = {};
  /* 시험: index_gpu.html 로 열면 WebGPURenderer 로 그린다. 셰이더를 글(GLSL)로 고쳐 넣는 길(ShaderMaterial, onBeforeCompile)이
     없어서, 하늘과 바람과 물은 노드(TSL)로 따로 적는다. GPU 가 false 이면 전과 똑같이 WebGLRenderer 로 돈다. */
  const GPU = !!window.GD_GPU && !!THREE.WebGPURenderer, N = GPU ? THREE.TSL : null;
  W3.gpu = GPU;
  const SQ3 = Math.sqrt(3), OUT = 2, BOT = -0.86;
  const FC = CFG.field || {}, FIELD = !!FC.on;       // 넓은 들(판 둘레의 걸을 수 있는 땅). 아래 '넓은 들' 참고
  const FL = W3.field = { on: FIELD, R: 0, hides: [], view: undefined, kind: null };
  /* 색을 적는 세 가지 길 (three.js r152 부터 색 관리가 켜져 있다)
     C(r, g, b)  눈에 보이는 색(sRGB)을 0~1 로 적는다. 계산에 쓰는 선형 값으로 바꿔 준다.
     HX(0x..)    눈에 보이는 색을 16진수로 적는다. three.js 가 선형 값으로 바꿔 준다.
     LIN(0x..)   16진수를 바꾸지 않고 선형 값 그대로 읽는다. r128 때 바꾸지 않고 쓰던 곳의 화면을 지키려고 둔다. */
  const C = (r, g, b) => new THREE.Color(r, g, b).convertSRGBToLinear();
  const HX = h => new THREE.Color(h);
  const LIN = h => new THREE.Color().setHex(h, THREE.LinearSRGBColorSpace);
  const LK = Math.PI;        // 빛의 세기: r155 부터 단위가 바뀌었다. 예전 숫자에 원주율을 곱해야 같은 밝기가 된다.
  let R, S, cam, Q, sun, hemi, dome, ground, comp = null, pipe = null, water = null, waterMat = null, NM = null;
  const uTime = { value: 0 };
  // 하늘이 비치는 세기(envMapIntensity)는 r163 부터 재질에 envMap 을 직접 줘야 먹는다. 그래서 재질마다 W3.env 를 넣는다.
  const Std = GPU ? THREE.MeshStandardNodeMaterial : THREE.MeshStandardMaterial;
  const mat = (c, o) => new Std(Object.assign({ color: c, roughness: .9, envMap: W3.env, envMapIntensity: .55 }, o || {}));
  W3.mat = mat; W3.C = C; W3.HX = HX; W3.LIN = LIN; W3.uTime = uTime; W3.env = null;

  /* ================= 처음 한 번 ================= */
  W3.init = function (canvas, quality) {
    Q = W3.Q = Object.assign({ id: quality }, CFG.quality[quality] || CFG.quality.mid);
    W3.canvas = canvas;
    if (GPU) { R = W3.R = new THREE.WebGPURenderer({ canvas, antialias: Q.aa, powerPreference: 'high-performance', forceWebGL: window.GD_GPU === 'gl2' }); }
    else R = W3.R = new THREE.WebGLRenderer({ canvas, antialias: Q.aa, powerPreference: 'high-performance' });
    R.shadowMap.enabled = Q.shadow > 0; R.shadowMap.type = THREE.PCFShadowMap;      // PCFSoftShadowMap 은 r182 에서 없어졌다. PCFShadowMap 이 부드러운 그림자다.
    R.info.autoReset = false;
    R.toneMapping = THREE.ACESFilmicToneMapping; R.toneMappingExposure = .9; R.outputColorSpace = THREE.SRGBColorSpace;
    S = W3.scene = new THREE.Scene();
    S.fog = new THREE.FogExp2(fogScreen, .007);
    cam = W3.cam = new THREE.PerspectiveCamera(29, 1, .05, 90);
    W3.LAND = new THREE.Group(); W3.OBJ = new THREE.Group(); W3.FAR = new THREE.Group(); W3.ACT = new THREE.Group(); W3.OUTG = new THREE.Group(); W3.FBIG = new THREE.Group();
    S.add(W3.LAND, W3.OBJ, W3.FAR, W3.ACT, W3.OUTG, W3.FBIG);
    const rest = () => {
      buildSky(); buildLights(); buildWaterTex(); buildSnow(); buildGeoms();
      resize(); buildPost();
      window.addEventListener('resize', resize);
    };
    // WebGPURenderer 는 기기를 잡을 때까지 기다려야 그릴 수 있다. 그때는 약속(Promise)을 돌려준다.
    if (GPU) return R.init().then(() => { W3.backend = R.backend.isWebGPUBackend ? 'webgpu' : 'webgl2'; rest(); buildFogNode(); });
    rest();
  };

  function pixelRatio() {
    const w = window.innerWidth || 1, h = window.innerHeight || 1;
    let d = Math.min(window.devicePixelRatio || 1, Q.dpr);
    const max = { low: 1.3e6, mid: 2.4e6, high: 4.2e6 }[Q.id] || 2.4e6;     // 화면에 그리는 화소 수의 위
    if (w * h * d * d > max) d = Math.sqrt(max / (w * h));
    return d;
  }
  function resize() {
    const w = window.innerWidth || 1, h = window.innerHeight || 1, d = pixelRatio();
    W3.dpr = d; R.setPixelRatio(d); R.setSize(w, h, false);
    cam.aspect = w / h; cam.updateProjectionMatrix();
    if (comp) comp.setSize(w * d, h * d);
  }
  W3.resize = resize;

  /* ---------- 하늘 ---------- */
  const sunDir = new THREE.Vector3(-7, 3.4, -1.6).normalize(), skyTint = new THREE.Vector3(1, 1, 1);
  function buildSky() {
    // 물과 깃털에 비치는 하늘
    const sky = new THREE.Scene(), g = new THREE.SphereGeometry(30, 32, 24), col = [], p = g.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const v = new THREE.Vector3(p.getX(i), p.getY(i), p.getZ(i)).normalize(), e = v.y, c = new THREE.Color();
      if (e > 0) c.setRGB(.86, .74, .6).lerp(new THREE.Color(.36, .55, .82), U.sstep(0, .6, e)); else c.setRGB(.62, .54, .44);
      const s = Math.max(0, v.dot(sunDir)); c.r += Math.pow(s, 8) * .5 + Math.pow(s, 90) * 5; c.g += Math.pow(s, 8) * .33 + Math.pow(s, 90) * 3.6; c.b += Math.pow(s, 8) * .15 + Math.pow(s, 90) * 2;
      col.push(c.r, c.g, c.b);
    }
    g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
    sky.add(new THREE.Mesh(g, new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.BackSide, toneMapped: false })));
    const pm = new THREE.PMREMGenerator(R); S.environment = W3.env = pm.fromScene(sky, .03).texture; pm.dispose(); g.dispose();
    // 눈에 보이는 하늘: 낮은 해와 엷은 구름
    const sm = GPU ? skyNodeMaterial() : new THREE.ShaderMaterial({
      side: THREE.BackSide, depthWrite: false, fog: false, uniforms: { uTime, sunDir: { value: sunDir }, uTint: { value: skyTint } },
      vertexShader: 'varying vec3 vDir;void main(){vDir=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
      fragmentShader: `varying vec3 vDir;uniform vec3 sunDir;uniform vec3 uTint;uniform float uTime;
      float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
      float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
      float fbm(vec2 p){return n(p)*.5+n(p*2.03+7.)*.25+n(p*4.1+3.)*.15+n(p*8.3)*.1;}
      void main(){vec3 d=normalize(vDir);float e=d.y;vec3 hor=vec3(.94,.86,.74),zen=vec3(.58,.72,.88),gnd=vec3(.93,.88,.79);
       vec3 c=e>0.?mix(hor,zen,smoothstep(0.,.5,e)):mix(hor,gnd,smoothstep(0.,-.3,e));
       float s=max(dot(d,sunDir),0.);c+=vec3(1.,.72,.42)*(pow(s,8.)*.3+pow(s,400.)*2.)*smoothstep(-.06,.03,e);
       if(e>.015){vec2 p=d.xz/(e+.14)*1.1+vec2(uTime*.004,0.);float cl=smoothstep(.5,.8,fbm(p))*smoothstep(.015,.16,e);vec3 cc=mix(vec3(1.,.95,.88),vec3(1.,.82,.66),pow(s,2.));c=mix(c,cc,cl*.8);}
       c*=uTint;c=pow(min(c,vec3(1.)),vec3(2.2));gl_FragColor=vec4(c,1.);
       #include <colorspace_fragment>
      }`
    });
    dome = new THREE.Mesh(new THREE.SphereGeometry(70, 32, 20), sm); dome.renderOrder = -10; dome.frustumCulled = false; S.add(dome);
  }
  /* WebGPURenderer 는 다 그린 뒤에 화면 전체에 톤 매핑을 건다. WebGL 쪽에서는 하늘과 안개가 톤 매핑을 거치지 않았다.
     같은 색이 나오도록, 하늘과 안개의 색은 톤 매핑(ACES)을 거꾸로 푼 값으로 넣는다. 숫자는 three.js 의 ACESFilmicToneMapping 과 같다. */
  const ACES_IN = new THREE.Matrix3().set(.59719, .35458, .04823, .07600, .90834, .01566, .02840, .13383, .83777);
  const ACES_OUT = new THREE.Matrix3().set(1.60475, -.53108, -.07367, -.10208, 1.10813, -.00605, -.00327, -.07276, 1.07602);
  const ACES_IN_I = ACES_IN.clone().invert(), ACES_OUT_I = ACES_OUT.clone().invert(), _v3 = new THREE.Vector3();
  const unfit = y => { y = Math.min(Math.max(y, 0), .99); const A = 1 - .983729 * y, B = .0245786 - .432951 * y, Cc = -(.000090537 + .238081 * y); return (-B + Math.sqrt(B * B - 4 * A * Cc)) / (2 * A); };
  function untone(col, exposure) {         // col: 화면에 나와야 할 선형 색. 톤 매핑을 지나면 그 색이 되는 값으로 바꾼다.
    _v3.set(col.r, col.g, col.b).applyMatrix3(ACES_OUT_I); _v3.set(unfit(_v3.x), unfit(_v3.y), unfit(_v3.z)).applyMatrix3(ACES_IN_I).multiplyScalar(.6 / exposure);
    return col.setRGB(Math.max(_v3.x, 0), Math.max(_v3.y, 0), Math.max(_v3.z, 0));
  }
  // 위의 하늘 셰이더를 노드로 옮긴 것
  // 여러 재질이 함께 쓰는 값은 renderGroup 에 넣어야 한다. 안 넣으면 먼저 만든 재질에는 바뀐 값이 닿지 않았다(밤에 먼 산이 해 질 녘 안개 색으로 남음).
  const shared = v => N.uniform(v).setGroup(N.renderGroup);
  const tN = GPU ? shared(0) : null, exN = GPU ? shared(.9) : null;
  let toneN = null, untoneN = null;       // 노드에서 쓰는 톤 매핑과 그것을 거꾸로 푸는 셈
  if (GPU) {
    const { Fn, uniform, clamp, max, sqrt, float } = N, mIn = uniform(ACES_IN), mOut = uniform(ACES_OUT), iIn = uniform(ACES_IN_I), iOut = uniform(ACES_OUT_I);
    toneN = Fn(([x]) => { const v = mIn.mul(x.mul(exN.div(.6))), a = v.mul(v.add(.0245786)).sub(.000090537), b = v.mul(v.mul(.983729).add(.432951)).add(.238081); return clamp(mOut.mul(a.div(b)), 0, 1); });
    untoneN = Fn(([c]) => {
      const y = clamp(iOut.mul(c), 0, .99), A = y.mul(-.983729).add(1), B = y.mul(-.432951).add(.0245786), Cc = y.mul(.238081).add(.000090537).negate();
      return max(iIn.mul(B.negate().add(sqrt(B.mul(B).sub(A.mul(Cc).mul(4)))).div(A.mul(2))), 0).mul(float(.6).div(exN));
    });
  }
  function skyNodeMaterial() {
    const { Fn, vec2, vec3, float, positionLocal, normalize, mix, smoothstep, pow, max, min, dot, fract, sin, floor, uniform, select } = N;
    const uSun = uniform(sunDir), uTint = uniform(skyTint);
    const h = Fn(([p]) => fract(sin(dot(p, vec2(127.1, 311.7))).mul(43758.5453)));
    const n = Fn(([p]) => { const i = floor(p), g = fract(p), f = g.mul(g).mul(float(3).sub(g.mul(2))); return mix(mix(h(i), h(i.add(vec2(1, 0))), f.x), mix(h(i.add(vec2(0, 1))), h(i.add(vec2(1, 1))), f.x), f.y); });
    const fbm = Fn(([p]) => n(p).mul(.5).add(n(p.mul(2.03).add(7)).mul(.25)).add(n(p.mul(4.1).add(3)).mul(.15)).add(n(p.mul(8.3)).mul(.1)));
    const col = Fn(() => {
      const d = normalize(positionLocal), e = d.y, hor = vec3(.94, .86, .74), zen = vec3(.58, .72, .88), gnd = vec3(.93, .88, .79);
      const base = select(e.greaterThan(0), mix(hor, zen, smoothstep(0, .5, e)), mix(hor, gnd, smoothstep(0, .3, e.negate())));
      const s = max(dot(d, uSun), 0);
      const lit = base.add(vec3(1, .72, .42).mul(pow(s, 8).mul(.3).add(pow(s, 400).mul(2))).mul(smoothstep(-.06, .03, e)));
      const p = d.xz.div(max(e, 0).add(.14)).mul(1.1).add(vec2(tN.mul(.004), 0));
      const cl = smoothstep(.5, .8, fbm(p)).mul(smoothstep(.015, .16, e));
      const c = mix(lit, mix(vec3(1, .95, .88), vec3(1, .82, .66), pow(s, 2)), cl.mul(.8)).mul(uTint);
      return untoneN(pow(min(c, vec3(1)), vec3(2.2)));
    });
    const m = new THREE.MeshBasicNodeMaterial({ side: THREE.BackSide, depthWrite: false, fog: false }); m.colorNode = col(); return m;
  }
  function buildLights() {
    hemi = new THREE.HemisphereLight(HX(0xc4d6ee), HX(0xe6caa4), .3 * LK); S.add(hemi);
    sun = new THREE.DirectionalLight(C(1, .79, .56), 2.3 * LK); S.add(sun); S.add(sun.target);
    if (Q.shadow) { sun.castShadow = true; sun.shadow.mapSize.set(Q.shadow, Q.shadow); sun.shadow.bias = -.0006; sun.shadow.normalBias = .014; }
    ground = new THREE.Mesh(new THREE.PlaneGeometry(200, 200), Q.shadow ? new THREE.ShadowMaterial({ color: HX(0x5a4634), opacity: GPU ? .3 : .2, fog: false }) : new THREE.MeshBasicMaterial({ visible: false }));
    ground.rotation.x = -Math.PI / 2; ground.position.y = BOT; ground.receiveShadow = true; S.add(ground);
  }

  /* 하루의 빛: t 는 0(새벽 시작)에서 1(밤 끝)까지 */
  const KEYS = [
    { t: 0.00, el: .16, az: -2.5, sun: [1, .62, .46], si: 1.1, hi: .24, tint: [.86, .74, .78], fog: [.80, .72, .72], ex: .66 },
    { t: 0.15, el: .30, az: -2.9, sun: [1, .79, .56], si: 2.2, hi: .30, tint: [1, 1, 1], fog: [.914, .84, .73], ex: .88 },
    { t: 0.40, el: .52, az: -3.5, sun: [1, .86, .70], si: 2.4, hi: .34, tint: [1, 1, 1], fog: [.914, .84, .73], ex: .92 },
    { t: 0.62, el: .30, az: -4.2, sun: [1, .76, .52], si: 2.2, hi: .30, tint: [1, .96, .9], fog: [.92, .82, .70], ex: .88 },
    { t: 0.74, el: .14, az: -4.6, sun: [1, .5, .28], si: 1.5, hi: .22, tint: [1, .78, .62], fog: [.88, .66, .52], ex: .74 },
    { t: 0.82, el: .40, az: -1.2, sun: [.55, .64, .95], si: .55, hi: .17, tint: [.36, .42, .6], fog: [.30, .35, .48], ex: .52 },
    { t: 1.00, el: .55, az: -1.8, sun: [.55, .64, .95], si: .5, hi: .14, tint: [.26, .31, .48], fog: [.22, .26, .38], ex: .44 }
  ];
  const _c = new THREE.Color();
  /* 안개 색: r128 은 안개 색을 바꾸지 않고 다 그린 화면 색에 바로 섞었다. r152 부터는 화면의 색 공간으로 바꾼 뒤에 섞는다.
     같은 색이 나오도록 한 번 더 선형으로 바꾼 값을 준다. */
  const fogScreen = new THREE.Color(), fogGlow = new THREE.Color(), fogD = GPU ? N.uniform(.007).setGroup(N.renderGroup) : null;
  const fadeN = GPU ? N.uniform(0).setGroup(N.renderGroup) : null, fR0N = GPU ? N.uniform(6).setGroup(N.renderGroup) : null, fR1N = GPU ? N.uniform(10).setGroup(N.renderGroup) : null;
  // 현실감(WebGPU 쪽): 해가 있는 쪽의 안개는 햇빛에 물들고, 높은 곳일수록 안개가 옅다. 먼 산의 능선이 겹겹이 보인다.
  function buildFogNode() {
    const { Fn, vec4, float, output, positionView, positionWorld, cameraPosition, normalize, dot, max, pow, exp, mix, uniform } = N;
    const uFog = shared(S.fog.color), uGlow = shared(fogGlow), uSun = shared(sunDir);
    S.fogNode = Fn(() => {
      const dep = positionView.z.negate(), thin = mix(float(.55), float(1), exp(max(positionWorld.y.sub(.25), 0).mul(-.4)));
      const f = float(1).sub(exp(fogD.mul(fogD).mul(dep).mul(dep).negate())).mul(thin);
      const dv = normalize(positionWorld.sub(cameraPosition)), s = pow(max(dot(dv, uSun), 0), 5);
      const fogged = mix(output.rgb, mix(uFog, uGlow, s.mul(.75)), f);
      // 가꾸는 화면: 판에서 멀어질수록 하늘 공 아래쪽의 바탕빛으로 사라진다(WebGL 쪽 fadeShader 와 같은 셈)
      const bg = untoneN(pow(N.min(mix(N.vec3(.94, .86, .74), N.vec3(.93, .88, .79), N.smoothstep(0, .3, dv.y.negate())).mul(shared(skyTint)), N.vec3(1)), N.vec3(2.2)));
      return vec4(mix(fogged, bg, fadeN.mul(N.smoothstep(fR0N, fR1N, N.length(positionWorld.xz)))), output.a);
    })();
  }
  W3.exposureMul = 1;
  W3.setTime = function (t) {
    let i = 0; while (i < KEYS.length - 2 && t > KEYS[i + 1].t) i++;
    const a = KEYS[i], b = KEYS[i + 1], f = U.sstep(a.t, b.t, t), L = (x, y) => x + (y - x) * f, L3 = (x, y) => [L(x[0], y[0]), L(x[1], y[1]), L(x[2], y[2])];
    // 해 질 녘에서 밤으로 넘어갈 때는 해가 지고 달이 뜬다: 방향을 섞지 않고 바꾼다
    const jump = Math.abs(a.az - b.az) > 2, el = jump ? (f < .5 ? a.el * (1 - f * 2) : b.el * (f * 2 - 1)) : L(a.el, b.el), az = jump ? (f < .5 ? a.az : b.az) : L(a.az, b.az);
    sunDir.set(Math.cos(az) * Math.cos(el), Math.sin(el) + .02, Math.sin(az) * Math.cos(el)).normalize();
    const sc = L3(a.sun, b.sun), si = L(a.si, b.si) * (jump ? Math.abs(f * 2 - 1) * .8 + .2 : 1);
    sun.color.copy(C(sc[0], sc[1], sc[2])); sun.intensity = si * LK;
    hemi.intensity = L(a.hi, b.hi) * LK;
    const tn = L3(a.tint, b.tint); skyTint.set(tn[0], tn[1], tn[2]);
    const fg = L3(a.fog, b.fog); fogScreen.copy(C(fg[0], fg[1], fg[2])).convertSRGBToLinear();
    R.toneMappingExposure = L(a.ex, b.ex) * W3.exposureMul;
    if (GPU) {
      exN.value = R.toneMappingExposure;
      fogGlow.copy(C(Math.min(1, fg[0] * .55 + sc[0] * .6), Math.min(1, fg[1] * .55 + sc[1] * .6), Math.min(1, fg[2] * .55 + sc[2] * .6))).convertSRGBToLinear();
      untone(fogGlow, R.toneMappingExposure); untone(fogScreen, R.toneMappingExposure);
    }
    S.fog.color.copy(fogScreen);
    // 그림자: 가꾸는 화면에서는 판을 덮는다. 걷는 화면에서는 걷는 사람 둘레를 덮어서 둘레의 볏짚 더미, 전봇대, 탐조대도 그림자를 드리운다.
    // 그림자 판의 한 칸 단위로 자리를 맞춰서 걸을 때 그림자 가장자리가 떨리지 않게 한다.
    const walkSh = FIELD && W3.mode === 'walk' && W3.shadowAt, e = walkSh ? Math.max(W3.extent || 5, 6.5) : (W3.extent || 5), tx = (Q.shadow ? 2 * e / Q.shadow : .05);
    const cx = walkSh ? Math.round(W3.shadowAt.x / tx) * tx : 0, cz = walkSh ? Math.round(W3.shadowAt.z / tx) * tx : 0;
    sun.target.position.set(cx, 0, cz); sun.position.copy(sunDir).multiplyScalar(e * 3); sun.position.x += cx; sun.position.z += cz;
    if (Q.shadow) { const c = sun.shadow.camera; if (c.right !== e) { c.left = -e; c.right = e; c.top = e; c.bottom = -e; c.near = .5; c.far = e * 6; c.updateProjectionMatrix(); } }
  };

  /* ---------- 물 ---------- */
  function buildWaterTex() {
    const k = document.createElement('canvas'); k.width = k.height = 128; const g = k.getContext('2d'), im = g.createImageData(128, 128);
    const hgt = (x, y) => U.fbm(x / 13, y / 5.5) + .4 * U.fbm(x / 4.5, y / 2.5);
    for (let y = 0; y < 128; y++) for (let x = 0; x < 128; x++) { const dx = hgt(x + 1, y) - hgt(x - 1, y), dy = hgt(x, y + 1) - hgt(x, y - 1), q = (y * 128 + x) * 4; im.data[q] = 128 + dx * 420; im.data[q + 1] = 128 + dy * 420; im.data[q + 2] = 255; im.data[q + 3] = 255; }
    g.putImageData(im, 0, 0); NM = new THREE.CanvasTexture(k); NM.wrapS = NM.wrapT = THREE.MirroredRepeatWrapping; NM.repeat.set(1, 1);
    W3.NM2 = NM.clone(); W3.NM2.needsUpdate = true;
    waterMat = new Std({ color: C(.3, .46, .54), roughness: .12, metalness: .55, envMap: W3.env, envMapIntensity: 1.25, transparent: true, opacity: .86, normalMap: GPU ? null : NM, normalScale: new THREE.Vector2(.35, .35) });
    if (GPU) { W3.nmOff = shared(NM.offset); waterMat.normalNode = N.normalMap(N.texture(NM, N.positionLocal.xz.mul(.95).add(W3.nmOff)), N.vec2(.35, .35)); }      // 물결 무늬가 땅의 자리에 붙어 있도록 한다
    if (!GPU) waterMat.onBeforeCompile = sh => {     // 물결 무늬가 땅의 자리에 붙어 있도록 한다 (r152 부터 텍스처마다 좌표와 변환이 따로 있다)
      sh.vertexShader = sh.vertexShader.replace('#include <uv_vertex>', '#include <uv_vertex>\n#ifdef USE_NORMALMAP\nvNormalMapUv=(normalMapTransform*vec3(position.x*.95,position.z*.95,1.)).xy;\n#endif');
    };
  }
  // 높음 설정의 물 반사를 노드로 옮긴 것. WebGL 쪽과 같은 차례로 섞는다(톤 매핑하고 화면 색으로 바꾼 그림을 물빛과 섞음).
  function mirrorNodeMaterial() {
    const { vec2, float, texture, positionWorld, cameraPosition, normalize, max, pow, mix, clamp, uniform, sRGBTransferOETF } = N;
    const refl = N.reflector({ resolutionScale: .5 }); refl.target.rotateX(-Math.PI / 2); refl.target.position.y = WL; S.add(refl.target);
    const q = positionWorld.xz.mul(.95);
    const a = texture(NM, q.add(vec2(tN.mul(.006), tN.mul(.004)))).xyz.mul(2).sub(1), b = texture(NM, q.mul(1.9).sub(vec2(tN.mul(.005), 0))).xyz.mul(2).sub(1);
    refl.uvNode = refl.uvNode.add(a.xy.add(b.xy).mul(.5 * .017));
    const V = normalize(cameraPosition.sub(positionWorld)), F = pow(float(1).sub(max(V.y, 0)), 4).mul(.97).add(.03);
    const m = new THREE.MeshBasicNodeMaterial({ transparent: true, fog: false });
    m.colorNode = untoneN(mix(uniform(C(.3, .46, .54)), sRGBTransferOETF(toneN(refl.rgb)), clamp(F.mul(1.1).add(.22), 0, 1)));
    m.opacityNode = mix(float(.6), float(.97), F);
    return m;
  }
  function buildWater(tris) {
    if (water) { W3.LAND.remove(water); water.geometry.dispose(); water = null; }
    if (!tris.length) return;
    const g = new THREE.BufferGeometry();
    if (Q.mirror && THREE.Reflector) {
      // 높음: 장면을 한 번 더 그려서 비춘다. 세모들을 눕혀 놓은 평면으로 준다.
      const p = new Float32Array(tris.length); for (let i = 0, j = 0; i < tris.length; i += 3, j += 3) { p[j] = tris[i]; p[j + 1] = -tris[i + 2]; p[j + 2] = 0; }
      g.setAttribute('position', new THREE.BufferAttribute(p, 3));
      const w = window.innerWidth * W3.dpr * .5, h = window.innerHeight * W3.dpr * .5;
      water = new THREE.Reflector(g, {
        multisample: 0, clipBias: .002, textureWidth: Math.max(256, Math.min(1024, Math.round(w))), textureHeight: Math.max(256, Math.min(1024, Math.round(h))), color: 0x000000, shader: {
          uniforms: { color: { value: null }, tDiffuse: { value: null }, textureMatrix: { value: null }, tNormal: { value: null }, uTime: { value: 0 } },
          vertexShader: 'uniform mat4 textureMatrix;varying vec4 vUv;varying vec3 vW;void main(){vUv=textureMatrix*vec4(position,1.);vec4 w=modelMatrix*vec4(position,1.);vW=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;}',
          fragmentShader: `uniform vec3 color;uniform sampler2D tDiffuse;uniform sampler2D tNormal;uniform float uTime;varying vec4 vUv;varying vec3 vW;
          void main(){vec2 q=vW.xz*.95;vec3 a=texture2D(tNormal,q+vec2(uTime*.006,uTime*.004)).xyz*2.-1.;vec3 b=texture2D(tNormal,q*1.9-vec2(uTime*.005,0.)).xyz*2.-1.;vec2 d=(a.xy+b.xy)*.5;
           vec3 V=normalize(cameraPosition-vW);float F=.03+.97*pow(1.-max(V.y,0.),4.);
           vec4 uv=vUv;uv.xy+=d*.017*uv.w;vec3 refl=texture2DProj(tDiffuse,uv).rgb;
           vec3 col=mix(color,refl,clamp(F*1.1+.22,0.,1.));gl_FragColor=vec4(col,mix(.6,.97,F));
           #include <colorspace_fragment>
          }`}
      });
      water.material.uniforms.color.value = C(.3, .46, .54); water.material.uniforms.tNormal.value = NM; water.material.uniforms.uTime = uTime; water.material.transparent = true;
      legacyTarget(water.getRenderTarget());      // r128 의 Reflector 는 비친 그림도 화면과 같은 색 공간으로 그렸다
      water.rotation.x = -Math.PI / 2; water.position.y = WL;
    } else {
      // 낮음, 보통: 하늘만 비추는 가벼운 물
      const p = new Float32Array(tris.length), nr = new Float32Array(tris.length), uv = new Float32Array(tris.length / 3 * 2);
      for (let i = 0, j = 0; i < tris.length; i += 3, j += 2) { p[i] = tris[i]; p[i + 1] = WL; p[i + 2] = tris[i + 2]; nr[i + 1] = 1; uv[j] = tris[i]; uv[j + 1] = tris[i + 2]; }
      g.setAttribute('position', new THREE.BufferAttribute(p, 3)); g.setAttribute('normal', new THREE.BufferAttribute(nr, 3)); g.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
      water = new THREE.Mesh(g, GPU && Q.mirror ? (W3.mirrorMat || (W3.mirrorMat = mirrorNodeMaterial())) : waterMat); water.receiveShadow = true;
    }
    water.renderOrder = 2; W3.LAND.add(water);
  }

  /* ---------- 눈발 ---------- */
  const SNOW = { box: [9, 5, 9] };
  function buildSnow() {
    SNOW.n = Q.snow; const g = new THREE.BufferGeometry(), a = new Float32Array(SNOW.n * 3), r = U.rng(321); SNOW.seed = new Float32Array(SNOW.n * 3);
    for (let i = 0; i < SNOW.n * 3; i++) SNOW.seed[i] = r();
    g.setAttribute('position', new THREE.BufferAttribute(a, 3)); SNOW.g = g;
    const k = document.createElement('canvas'); k.width = k.height = 32; const c = k.getContext('2d'), gr = c.createRadialGradient(16, 16, 0, 16, 16, 16); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); c.fillStyle = gr; c.fillRect(0, 0, 32, 32);
    const par = { size: .023, map: new THREE.CanvasTexture(k), transparent: true, opacity: .85, depthWrite: false, sizeAttenuation: true };
    if (GPU) {       // WebGPU 의 점은 늘 1화소라서, 작은 판(Sprite)을 눈송이 수만큼 한 번에 그린다
      const at = new THREE.InstancedBufferAttribute(a, 3); at.setUsage(THREE.DynamicDrawUsage); SNOW.g = { attributes: { position: at } };
      const m = new THREE.PointsNodeMaterial(par); m.positionNode = N.instancedDynamicBufferAttribute(at);
      SNOW.pts = new THREE.Sprite(m); SNOW.pts.count = SNOW.n;
    } else SNOW.pts = new THREE.Points(g, new THREE.PointsMaterial(par));
    SNOW.pts.frustumCulled = false; S.add(SNOW.pts);
  }
  function snowFrame(t, cx, cy, cz) {
    const p = SNOW.g.attributes.position.array, bx = SNOW.box[0], by = SNOW.box[1], bz = SNOW.box[2], m = (v, b) => ((v % b) + b) % b - b / 2;
    for (let i = 0; i < SNOW.n; i++) { const sx = SNOW.seed[i * 3], sy = SNOW.seed[i * 3 + 1], sz = SNOW.seed[i * 3 + 2]; p[i * 3] = cx + m(sx * bx + t * .12 + Math.sin(t * .6 + sy * 20) * .08 - cx, bx); p[i * 3 + 1] = cy + m(sy * by - t * (.22 + sx * .12) - cy, by); p[i * 3 + 2] = cz + m(sz * bz + Math.cos(t * .5 + sx * 20) * .08 - cz, bz); }
    SNOW.g.attributes.position.needsUpdate = true;
  }

  /* ---------- 후처리 (높음에서만) ---------- */
  /* r128 은 그림을 텍스처에 그릴 때도 톤 매핑과 색 공간 변환을 재질에서 했다. r155 부터는 화면에 바로 그릴 때만 한다.
     높음 설정의 번짐과 색 보정, 물 반사는 '이미 톤 매핑된 그림' 위에서 맞춘 것이라, 같은 화면을 지키려고 예전 차례를 그대로 둔다.
     three.js 가 XR 용 그림판에만 켜 주는 길(isXRRenderTarget)을 빌린다. 공식으로 열어 둔 설정이 아니므로 판을 올릴 때 다시 확인한다. */
  function legacyTarget(rt) { rt.isXRRenderTarget = true; rt.texture.colorSpace = THREE.SRGBColorSpace; }
  // 높음 설정의 후처리를 노드로 옮긴 것. 차례는 WebGL 쪽과 같다: 톤 매핑한 그림 위에 번짐을 더하고 색을 보정한다.
  function buildPostNode() { pipe = makePipe(S); }
  function makePipe(scene) {      // 집 안(room.js)처럼 다른 장면도 같은 후처리로 그린다
    const { pass, renderOutput, Fn, vec2, vec3, vec4, float, min, mix, dot, distance, smoothstep, screenUV } = N;
    const p = new THREE.RenderPipeline(R); p.outputColorTransform = false;
    const seen = renderOutput(pass(scene, cam)), glow = THREE.bloom(seen, .0768, .7, .9);      // 번짐의 세기는 r128 의 .16 x .48 과 같다
    p.outputNode = Fn(() => {
      const c = min(seen.rgb.add(glow.rgb), vec3(1)).mul(vec3(1.035, 1, .95)).mul(.95).add(.035), l = dot(c, vec3(.3, .59, .11));
      return vec4(mix(vec3(l), c, 1.08).mul(mix(float(1), float(.87), smoothstep(.4, .9, distance(screenUV, vec2(.5, .48))))), 1);
    })();
    return p;
  }
  function buildPost() {
    if (GPU) { if (Q.post) buildPostNode(); return; }
    if (!Q.post || !THREE.EffectComposer || !THREE.UnrealBloomPass) return;
    const w = window.innerWidth * W3.dpr, h = window.innerHeight * W3.dpr;
    comp = new THREE.EffectComposer(R, new THREE.WebGLRenderTarget(w, h, { type: THREE.HalfFloatType }));
    legacyTarget(comp.renderTarget1); legacyTarget(comp.renderTarget2);
    comp.addPass(W3.rpass = new THREE.RenderPass(S, cam));
    // 번짐의 세기: r128 의 .16 과 같은 밝기가 r187 에서는 .0256 이다. 예전에는 세기가 두 번 곱해졌고(.16 x .48), 지금은 한 번 곱하고 3 을 더 곱한다.
    comp.addPass(new THREE.UnrealBloomPass(new THREE.Vector2(w / 2, h / 2), .0256, .7, .9));
    // 색 보정. r128 의 그림판은 8비트라 1 을 넘는 밝기가 잘렸다. 지금 그림판은 넘는 값도 담으므로 여기서 잘라 준다.
    comp.addPass(new THREE.ShaderPass({
      uniforms: { tDiffuse: { value: null } },
      vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
      fragmentShader: 'uniform sampler2D tDiffuse;varying vec2 vUv;void main(){vec3 c=min(texture2D(tDiffuse,vUv).rgb,vec3(1.));c*=vec3(1.035,1.0,.95);c=c*.95+.035;float l=dot(c,vec3(.3,.59,.11));c=mix(vec3(l),c,1.08);float d=distance(vUv,vec2(.5,.52));c*=mix(1.,.87,smoothstep(.4,.9,d));gl_FragColor=vec4(c,1.);}'
    }));
  }

  /* ================= 지형 ================= */
  const T = W3.T = {};      // 지금 구역의 지형 자료
  let terrMat, skirtMat, fieldMat = null, skirt = null, inner = null, outer = null, outerFar = null, fwater = null, rimLine = null;
  const DIR6 = [0, 1, 2, 3, 4, 5].map(i => { const a = Math.PI / 180 * (30 + 60 * i); return [Math.cos(a), Math.sin(a)]; });

  function visOf(Z, key) {           // 칸의 생김새. 물꼬가 놓인 논은 물 댄 논이 된다.
    const t = Z.tiles[key]; if (t === undefined) return OUTV;
    if (t === 'paddy' && Z.items[key] && Z.items[key].watergate) return V.tile('paddy+watergate');
    return V.tile(t);
  }
  const OUTV = { h: V.OUT_H, c: [.74, .68, .46], snow: .04, veg: null, out: true };
  // 바닷가: 서쪽이 바다다. 0 이면 뭍, 1 이면 바다.
  const seaK = x => T.sea ? U.sstep(-W3.zoneR * .45, -W3.zoneR - .4, x) : 0;

  function buildTopology(zoneId) {
    // 넓은 들이 켜져 있으면 같은 세모 그물을 둘레의 들 끝까지 늘린다. 판과 들이 한 그물이라 이음매가 없다. 들은 둥글게 자른다.
    const Z = GD.S.z[zoneId], rings = Z.rings, out = FIELD ? Math.max(OUT, Math.ceil((FL.R + 2.1) / (1.5 * H.R)) - rings) : OUT, clip2 = Math.pow(FL.R + 2.0, 2);
    const k = Q.sub, s = H.R / k, M = k * (2 * (rings + out) + 2), size = 2 * M + 1;
    T.zone = zoneId; T.rings = rings; T.k = k; T.s = s; T.M = M; T.size = size; T.landOk = false;
    T.HS = new Float32Array(size * size).fill(V.OUT_H); T.SN = new Float32Array(size * size);
    T.cells = H.disk(rings + out); T.ci = {}; T.cells.forEach((key, i) => { T.ci[key] = i; });
    T.inZone = T.cells.map(key => H.distK(key) <= rings);
    const vid = new Int32Array(size * size).fill(-1), va = [], vb = [], vcells = [], inIdx = [], outIdx = [], triCell = [];
    const vert = (a, b) => {
      const q = (b + M) * size + (a + M); if (vid[q] >= 0) return vid[q];
      const x = a * s * SQ3 / 2, z = s * (a / 2 + b), set = [];
      for (const d of DIR6) { const ck = H.atK(x + d[0] * s * .2, z + d[1] * s * .2), ci = T.ci[ck] === undefined ? -1 : T.ci[ck]; if (set.indexOf(ci) < 0) set.push(ci); }
      vid[q] = va.length; va.push(a); vb.push(b); vcells.push(set); return vid[q];
    };
    for (let b = -M; b < M; b++) for (let a = -M; a < M; a++) {
      for (let h = 0; h < 2; h++) {
        const ca = a + (h ? 2 / 3 : 1 / 3), cb = b + (h ? 2 / 3 : 1 / 3), cx = ca * s * SQ3 / 2, cz = s * (ca / 2 + cb), ci = T.ci[H.atK(cx, cz)];
        if (ci === undefined || (FIELD && !T.inZone[ci] && cx * cx + cz * cz > clip2)) continue;
        const v = h ? [vert(a + 1, b), vert(a, b + 1), vert(a + 1, b + 1)] : [vert(a, b), vert(a, b + 1), vert(a + 1, b)];
        (T.inZone[ci] ? inIdx : outIdx).push(v[0], v[1], v[2]);
        if (T.inZone[ci]) triCell.push(ci);
      }
    }
    const n = va.length;
    T.n = n; T.va = va; T.vb = vb; T.vcells = vcells; T.inIdx = inIdx; T.outIdx = outIdx;
    T.pos = new THREE.BufferAttribute(new Float32Array(n * 3), 3); T.col = new THREE.BufferAttribute(new Float32Array(n * 3), 3); T.nor = new THREE.BufferAttribute(new Float32Array(n * 3), 3);
    const uv = new Float32Array(n * 2);
    for (let i = 0; i < n; i++) { const x = va[i] * s * SQ3 / 2, z = s * (va[i] / 2 + vb[i]); T.pos.array[i * 3] = x; T.pos.array[i * 3 + 2] = z; uv[i * 2] = x * 1.9; uv[i * 2 + 1] = z * 1.9; }
    T.uv = new THREE.BufferAttribute(uv, 2);
    // 구역의 가장자리 변: 흙 단면을 세울 자리
    const edge = {}; const E = (p, q) => { const key = p < q ? p + '_' + q : q + '_' + p; edge[key] = edge[key] ? 0 : [p, q]; };
    for (let i = 0; i < inIdx.length; i += 3) { E(inIdx[i], inIdx[i + 1]); E(inIdx[i + 1], inIdx[i + 2]); E(inIdx[i + 2], inIdx[i]); }
    T.rim = Object.keys(edge).filter(k2 => edge[k2]).map(k2 => edge[k2]);
    /* 칸을 바꿀 때 다시 셈할 곳. 둘레의 들은 바뀌지 않으므로 처음 한 번만 셈한다.
       dyn: 판의 칸에 닿은 점. nv: 법선을 다시 셀 점(dyn 과 그 이웃). nt: 그 점에 닿은 세모. */
    const dyn = new Uint8Array(n); for (let i = 0; i < n; i++) for (const ci of vcells[i]) if (ci >= 0 && T.inZone[ci]) { dyn[i] = 1; break; }
    const nv = dyn.slice();
    for (let i = 0; i < outIdx.length; i += 3) { const a = outIdx[i], b = outIdx[i + 1], c = outIdx[i + 2]; if (dyn[a] || dyn[b] || dyn[c]) nv[a] = nv[b] = nv[c] = 1; }
    const nt = []; for (let i = 0; i < outIdx.length; i += 3) if (nv[outIdx[i]] || nv[outIdx[i + 1]] || nv[outIdx[i + 2]]) nt.push(i);
    T.dyn = dyn; T.nv = nv; T.nt = nt;
    if (!terrMat) { terrMat = new Std({ vertexColors: true, roughness: .96, envMap: W3.env, envMapIntensity: .35, normalMap: W3.NM2, normalScale: new THREE.Vector2(.4, .4) }); skirtMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1, side: THREE.DoubleSide, envMap: W3.env, envMapIntensity: .2 }); }
    if (GPU && !terrMat.colorNode) {       // 현실감: 흙의 얼룩(크고 작은 잡음 셋)과 물 높이 가까이의 젖은 흙(어둡고 매끈함)
      const { vec3, float, positionWorld, mx_noise_float, smoothstep, mix } = N, pw = positionWorld;
      const blot = mx_noise_float(pw.mul(1.7)).mul(.1).add(mx_noise_float(pw.mul(7)).mul(.06)).add(mx_noise_float(pw.mul(31)).mul(.035)).add(1);
      const wet = float(1).sub(smoothstep(WL - .005, WL + .07, pw.y));
      terrMat.colorNode = vec3(blot.mul(mix(float(1), float(.58), wet)));
      terrMat.roughnessNode = mix(float(.96), float(.35), wet.mul(.85));
    }
    if (!fieldMat) {     // 둘레의 들은 판과 같은 셰이더와 잡음을 쓴다. WebGL 쪽에는 가꾸는 화면에서 멀수록 바탕빛으로 사라지는 셈만 더한다
      fieldMat = terrMat.clone();
      if (GPU) { fieldMat.colorNode = terrMat.colorNode; fieldMat.roughnessNode = terrMat.roughnessNode; } else fadeShader(fieldMat);
    }
    for (const m of [inner, outer, outerFar]) if (m) { W3.LAND.remove(m); m.geometry.dispose(); } outerFar = null;
    const mk = idx => { const g = new THREE.BufferGeometry(); g.setAttribute('position', T.pos); g.setAttribute('color', T.col); g.setAttribute('normal', T.nor); g.setAttribute('uv', T.uv); g.setIndex(idx); const m = new THREE.Mesh(g, idx !== inIdx && FIELD ? fieldMat : terrMat); m.receiveShadow = true; m.castShadow = Q.id === 'high' && (idx === inIdx || !FIELD); m.frustumCulled = false; W3.LAND.add(m); return m; };
    inner = mk(inIdx);
    if (FIELD) {        // 둘레를 가까운 것과 먼 것으로 나눈다. 가꾸는 화면은 가까운 것만 그린다(먼 것은 어차피 바탕빛으로 사라져 있다)
      const P = T.pos.array, near = [], far = [], lim = Math.pow(FL.fade1 + .25, 2);
      for (let i = 0; i < outIdx.length; i += 3) { const a = outIdx[i] * 3, b = outIdx[i + 1] * 3, c = outIdx[i + 2] * 3, x = (P[a] + P[b] + P[c]) / 3, z = (P[a + 2] + P[b + 2] + P[c + 2]) / 3; (x * x + z * z < lim ? near : far).push(outIdx[i], outIdx[i + 1], outIdx[i + 2]); }
      outer = mk(near); outerFar = mk(far);
    } else outer = mk(outIdx);
    W3.extent = H.extent(rings) + .6;
    W3.zoneR = SQ3 * H.R * (rings + .5);
  }

  const BUND_H = .062, BUND_C = [.64, .59, .38], SNOWC = [.86, .875, .91];
  function cellHeight(v, x, z) {
    let h = v.h;
    if (v.rough) h += (U.fbm(x * 3, z * 3) - .5) * v.rough;
    if (v.out) { h += (U.fbm(x * .8 + 2, z * .8) - .5) * .03; const k = seaK(x); if (k) h = h * (1 - k) - .3 * k; }
    return h;
  }
  function computeLand() {
    const Z = GD.S.z[T.zone], z = GD.zone(T.zone), snowy = !!z.cfg.snow, n = T.n, P = T.pos.array, Cc = T.col.array, s = T.s, M = T.M, size = T.size;
    const cv = T.cells.map(key => visOf(Z, key)); T.cv = cv;
    const padd = T.cells.map(key => Z.tiles[key] === 'paddy' || Z.tiles[key] === 'farmland');
    // 둘레의 들(칸이 아닌 땅)은 처음 한 번만 셈하고, 칸을 바꿀 때는 판에 닿은 점만 다시 셈한다
    const first = !T.landOk, dyn = T.dyn, inZ = T.inZone;
    for (let i = 0; i < n; i++) {
      if (!first && !dyn[i]) continue;
      const x = P[i * 3], zz = P[i * 3 + 2], cs = T.vcells[i]; let h = 0, r = 0, g = 0, b = 0, sb = 0, bund = false, k = 0, fo = null;
      for (const ci of cs) {
        const isIn = ci >= 0 && inZ[ci];
        if (FIELD && !isIn) {
          if (!fo) fo = fieldAt(x, zz, FO);
          h += fo.h; r += fo.c[0]; g += fo.c[1]; b += fo.c[2]; sb += fo.snow; k++; continue;
        }
        const v = ci < 0 ? OUTV : cv[ci]; h += cellHeight(v, x, zz); r += v.c[0]; g += v.c[1]; b += v.c[2]; sb += v.snow === undefined ? -1 : v.snow; if (ci >= 0 && padd[ci]) bund = true; k++;
      }
      h /= k; r /= k; g /= k; b /= k; sb /= k;
      if (bund && k > 1) { h = Math.max(h, BUND_H); r = BUND_C[0]; g = BUND_C[1]; b = BUND_C[2]; sb = -.05; }
      let sn = snowy ? U.sstep(.5, .6, U.fbm(x * .9 + 3, zz * .9 + 7) + sb) : 0; if (h < WL + .014) sn = 0;
      const m = .9 + .2 * U.vnoise(x * 9, zz * 9);
      r = r * m * (1 - sn) + SNOWC[0] * sn; g = g * m * (1 - sn) + SNOWC[1] * sn; b = b * m * (1 - sn) + SNOWC[2] * sn; h += sn * .014;
      P[i * 3 + 1] = h; _c.setRGB(r, g, b).convertSRGBToLinear(); Cc[i * 3] = _c.r; Cc[i * 3 + 1] = _c.g; Cc[i * 3 + 2] = _c.b;
      const q = (T.vb[i] + M) * size + (T.va[i] + M); T.HS[q] = h; T.SN[q] = sn;
    }
    // 법선: 안쪽과 바깥쪽 그물이 이어지도록 한꺼번에 셈한다. 다시 셀 때는 판에 닿은 점과 그 이웃만.
    const N = T.nor.array, nv = T.nv, acc = (idx, i) => {
      const a = idx[i] * 3, b2 = idx[i + 1] * 3, c = idx[i + 2] * 3, ux = P[b2] - P[a], uy = P[b2 + 1] - P[a + 1], uz = P[b2 + 2] - P[a + 2], vx = P[c] - P[a], vy = P[c + 1] - P[a + 1], vz = P[c + 2] - P[a + 2];
      const nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      N[a] += nx; N[a + 1] += ny; N[a + 2] += nz; N[b2] += nx; N[b2 + 1] += ny; N[b2 + 2] += nz; N[c] += nx; N[c + 1] += ny; N[c + 2] += nz;
    };
    if (first) { N.fill(0); for (const idx of [T.inIdx, T.outIdx]) for (let i = 0; i < idx.length; i += 3) acc(idx, i); }
    else { for (let i = 0; i < n; i++) if (nv[i]) N[i * 3] = N[i * 3 + 1] = N[i * 3 + 2] = 0; for (let i = 0; i < T.inIdx.length; i += 3) acc(T.inIdx, i); for (const i of T.nt) acc(T.outIdx, i); }
    for (let i = 0; i < n; i++) { if (!first && !nv[i]) continue; const l = Math.hypot(N[i * 3], N[i * 3 + 1], N[i * 3 + 2]) || 1; N[i * 3] /= l; N[i * 3 + 1] /= l; N[i * 3 + 2] /= l; }
    T.pos.needsUpdate = true; T.col.needsUpdate = true; T.nor.needsUpdate = true;
    T.landOk = true;
    // 물: 물 높이보다 낮은 곳이 있는 세모만
    const wt = [];
    for (let i = 0; i < T.inIdx.length; i += 3) { const a = T.inIdx[i] * 3, b2 = T.inIdx[i + 1] * 3, c = T.inIdx[i + 2] * 3; if (Math.min(P[a + 1], P[b2 + 1], P[c + 1]) < WL + .004) wt.push(P[a], 0, P[a + 2], P[b2], 0, P[b2 + 2], P[c], 0, P[c + 2]); }
    buildWater(wt);
    if (first && FIELD) buildFieldWater();
    if (!FIELD || rimMode() === 'island') buildSkirt(); else if (skirt) { W3.LAND.remove(skirt); skirt.geometry.dispose(); skirt = null; }
    if (FIELD) buildRimLine();
  }
  function buildSkirt() {       // 흙 단면: 가꾸는 화면에서 구역이 큰 육각형 덩어리로 보인다
    if (skirt) { W3.LAND.remove(skirt); skirt.geometry.dispose(); }
    const P = T.pos.array, pos = [], col = [], idx = [];
    T.rim.forEach((e, k) => {
      const base = pos.length / 3;
      for (const vi of e) {
        const x = P[vi * 3], h = P[vi * 3 + 1], z = P[vi * 3 + 2], wet = h < WL, n = .86 + .28 * U.vnoise(x * 2.3 + z * 1.7, 3.1);
        const ys = [Math.max(h, WL), h, h - .07, h - .2, -.5, BOT];
        const cs = [wet ? [.62, .78, .8] : [.3, .22, .15], wet ? [.3, .44, .47] : [.3, .22, .15], [.31, .23, .16], [.45, .33, .22], [.56, .42, .29], [.64, .5, .36]];
        ys.forEach((y, r) => { pos.push(x, y, z); const nn = r < 2 ? 1 : n * (.93 + .14 * U.vnoise(x * 5 + z * 3, r * 3.3)); _c.setRGB(cs[r][0] * nn, cs[r][1] * nn, cs[r][2] * nn).convertSRGBToLinear(); col.push(_c.r, _c.g, _c.b); });
      }
      for (let r = 0; r < 5; r++) { const a = base + r, b = a + 1, c = base + 6 + r, d = c + 1; idx.push(a, b, c, b, d, c); }
    });
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3)); g.setIndex(idx); g.computeVertexNormals();
    skirt = new THREE.Mesh(g, skirtMat); skirt.castShadow = !!Q.shadow; skirt.receiveShadow = true; skirt.visible = W3.mode !== 'walk'; W3.LAND.add(skirt);
  }

  // 땅의 높이
  W3.sample = function (x, z) {
    const s = T.s, M = T.M, size = T.size, af = x / (s * SQ3 / 2), bf = z / s - af / 2;
    let i = Math.floor(af), j = Math.floor(bf);
    if (i < -M || j < -M || i >= M || j >= M) return V.OUT_H;
    const fa = af - i, fb = bf - j, q = (j + M) * size + (i + M), HS = T.HS;
    if (fa + fb <= 1) return HS[q] * (1 - fa - fb) + HS[q + 1] * fa + HS[q + size] * fb;
    return HS[q + size + 1] * (fa + fb - 1) + HS[q + 1] * (1 - fb) + HS[q + size] * (1 - fa);
  };
  W3.snowAt = function (x, z) { const s = T.s, M = T.M, af = x / (s * SQ3 / 2), i = Math.round(af), j = Math.round(z / s - af / 2); if (i < -M || j < -M || i > M || j > M) return 0; return T.SN[(j + M) * T.size + (i + M)]; };
  W3.tileAt = function (x, z) { const Z = GD.S.z[T.zone]; return Z.tiles[H.atK(x, z)] || null; };
  W3.inZone = function (x, z) { const p = H.at(x, z); return H.dist(p[0], p[1]) <= T.rings; };
  // 걸을 수 있는 곳: 넓은 들이 켜져 있으면 둘레의 들까지, 아니면 판 위만
  W3.walkable = function (x, z) { return FIELD ? x * x + z * z < FL.R * FL.R : W3.inZone(x, z); };
  // 길 위인가: 판의 길 칸, 둘레의 둑길, 강둑, 오솔길. 이웃이 덜 놀란다(CFG.walk.pathWary)
  W3.onPath = function (x, z) { if (W3.tileAt(x, z) === 'path') return true; return FIELD && !W3.inZone(x, z) && fieldAt(x, z, FQ).path > .5; };
  // 둘레의 들에서 걷는 빠르기. 갯벌은 느리고, 들의 끝에 가까울수록 느려지다가 멈춘다(벽 없이 끝이 열려 보이게).
  W3.fieldPace = function (x, z) { if (!FIELD || W3.inZone(x, z)) return 1; const f = fieldAt(x, z, FQ); return (f.kind === 'flat' || f.kind === 'creek' ? .72 : 1) * (1 - .8 * U.sstep(FL.R - 1.4, FL.R, Math.hypot(x, z))); };
  // 서 있는 곳이 탐조대 안인가: 판의 정자, 둘레에 미리 놓인 탐조대
  W3.hideAt = function (x, z) {
    const r = CFG.walk.hideR || .3;
    if (W3.tileAt(x, z) === 'pavilion') { const c = H.centerK(H.atK(x, z)); if (Math.hypot(x - c[0], z - c[1]) < r) return 'pavilion'; }
    for (const h of FL.hides) if (Math.hypot(x - h.x, z - h.z) < r * .85) return 'hide';
    return null;
  };

  /* ================= 풀과 나무 (한 번에 그리는 묶음) ================= */
  const _m = new THREE.Matrix4(), _q = new THREE.Quaternion(), _e = new THREE.Euler(), _p = new THREE.Vector3(), _s = new THREE.Vector3();
  const G = {}, LAYER = {};
  function sway(m, amp, useY) {
    if (GPU) {       // 같은 흔들림을 노드로 적는다. positionLocal 은 풀 한 포기를 제자리에 놓은 뒤의 자리다.
      const { Fn, vec3, float, positionLocal, positionGeometry, sin, cos } = N;
      m.positionNode = Fn(() => {
        const p = positionLocal, ph = p.x.mul(2.6).add(p.z.mul(1.9)), kk = useY ? positionGeometry.y : float(1);
        const dx = sin(tN.mul(1.1).add(ph)).add(sin(tN.mul(2.3).add(ph.mul(1.7))).mul(.3)).mul(amp).mul(kk), dz = cos(tN.mul(.9).add(ph)).mul(amp * .5).mul(kk);
        return p.add(vec3(dx, 0, dz));
      })();
      // 현실감: 밑동은 어둡고 끝은 밝게. 포기 사이에 빛이 덜 드는 것을 흉내 낸다.
      if (useY) m.colorNode = vec3(N.mix(float(.42), float(1.15), N.smoothstep(0, .85, positionGeometry.y)));
      return m;
    }
    m.onBeforeCompile = sh => {
      sh.uniforms.uTime = uTime; sh.vertexShader = 'uniform float uTime;\n' + sh.vertexShader.replace('#include <project_vertex>',
        'vec4 mvPosition=vec4(transformed,1.0);\n#ifdef USE_INSTANCING\nmvPosition=instanceMatrix*mvPosition;float ph=instanceMatrix[3].x*2.6+instanceMatrix[3].z*1.9;float kk=' + (useY ? 'position.y' : '1.0') + ';mvPosition.x+=(sin(uTime*1.1+ph)+.3*sin(uTime*2.3+ph*1.7))*' + amp.toFixed(4) + '*kk;mvPosition.z+=cos(uTime*.9+ph)*' + (amp * .5).toFixed(4) + '*kk;\n#endif\nmvPosition=modelViewMatrix*mvPosition;gl_Position=projectionMatrix*mvPosition;');
    }; return m;
  }
  function buildGeoms() {
    G.blade = new THREE.ConeGeometry(1, 1, 4, 1, true); G.blade.translate(0, .5, 0);
    G.stem = new THREE.CylinderGeometry(.55, 1, 1, 5, 1, true); G.stem.translate(0, .5, 0);
    G.plume = new THREE.LatheGeometry([[0, 0], [.8, .14], [1, .4], [.7, .72], [.25, .92], [0, 1]].map(p => new THREE.Vector2(p[0], p[1])), 5);
    G.cone = new THREE.ConeGeometry(1, 1, 9); G.cone.translate(0, .5, 0);
    G.cyl = new THREE.CylinderGeometry(.75, 1, 1, 7); G.cyl.translate(0, .5, 0);
    G.branch = new THREE.ConeGeometry(1, 1, 5); G.branch.translate(0, .5, 0); G.branch.rotateZ(-Math.PI / 2);
    G.ico = new THREE.IcosahedronGeometry(1, 1);
    G.rock = new THREE.DodecahedronGeometry(1, 0);
    G.bale = new THREE.CylinderGeometry(1, 1, 1, 8);
    G.box = new THREE.BoxGeometry(1, 1, 1); G.box.translate(0, .5, 0);
    G.roof = new THREE.ConeGeometry(1, 1, 4); G.roof.translate(0, .5, 0); G.roof.rotateY(Math.PI / 4);
    G.sph = new THREE.SphereGeometry(1, 12, 8);
    const white = o => mat(0xffffff, Object.assign({ roughness: 1 }, o || {}));
    const hi = Q.id === 'high', sh = !!Q.shadow;
    const def = (name, geo, m, shadow) => { LAYER[name] = { geo, mat: m, shadow: sh && shadow, near: null, far: null }; };
    def('stubble', G.blade, white(), hi);
    def('grass', G.blade, sway(white(), .006, true), false);
    def('stem', G.stem, sway(white(), .022, true), hi);
    def('leaf', G.blade, sway(white({ side: THREE.DoubleSide }), .012, false), false);
    def('plume', G.plume, sway(white({ emissive: C(.5, .38, .2), emissiveIntensity: .2 }), .024, false), hi);
    def('trunk', G.cyl, mat(C(.36, .27, .2), { roughness: 1 }), true);
    def('branch', G.branch, white({ roughness: .95 }), true);
    def('bsnow', G.branch, mat(C(.87, .885, .92), { roughness: .85, envMapIntensity: .3 }), false);
    def('tip', G.cone, white({ roughness: .95 }), true);
    def('crown', G.ico, white({ roughness: .95, flatShading: true }), true);
    def('rock', G.rock, white({ flatShading: true }), true);
    def('bale', G.bale, mat(C(.85, .75, .42), { roughness: 1 }), true);
    def('pole', G.cyl, white({ roughness: .9 }), true);       // 둘레의 들: 전봇대와 잎 진 나무(색은 하나씩 준다)
    def('wrap', G.bale, mat(C(.93, .93, .91), { roughness: .42 }), true);       // 둘레의 들: 하얗게 싼 볏짚 뭉치
    // 둘레의 들: 큰 것 밑의 옅은 그늘 원. 그림자가 없는 낮음 설정에서도 물건이 땅에 붙어 보이게 한다
    G.blob = new THREE.CircleGeometry(1, 20); G.blob.rotateX(-Math.PI / 2);
    const bk = document.createElement('canvas'); bk.width = bk.height = 64; const bg = bk.getContext('2d'), gr = bg.createRadialGradient(32, 32, 0, 32, 32, 32); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(.55, 'rgba(255,255,255,.55)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); bg.fillStyle = gr; bg.fillRect(0, 0, 64, 64);
    const BM = GPU ? THREE.MeshBasicNodeMaterial : THREE.MeshBasicMaterial;
    def('blob', G.blob, new BM({ color: C(.16, .12, .08), alphaMap: new THREE.CanvasTexture(bk), transparent: true, opacity: .42, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }), false);
    def('box', G.box, white({ roughness: .9 }), true);
    def('roof', G.roof, white({ roughness: .8, flatShading: true }), true);
    W3.G = G;
  }
  // 한 묶음에 넣을 것들을 모으는 그릇
  function bag() { const o = {}; for (const k in LAYER) o[k] = { m: [], c: [] }; return o; }
  function put(b, layer, col) { const L = b[layer]; _m.toArray(L.m, L.m.length); if (col) L.c.push(col.r, col.g, col.b); else L.c.push(1, 1, 1); }
  function mk(x, y, z, rx, ry, rz, sx, sy, sz) { _e.set(rx, ry, rz, 'XYZ'); _q.setFromEuler(_e); _p.set(x, y, z); _s.set(sx, sy, sz); return _m.compose(_p, _q, _s); }
  function mk2(x, y, z, tilt, az, sx, sy, sz) { _e.set(tilt, az, 0, 'YXZ'); _q.setFromEuler(_e); _p.set(x, y, z); _s.set(sx, sy, sz); return _m.compose(_p, _q, _s); }
  function mkb(x, y, z, az, tilt, l, th, w) { _e.set(0, az, tilt, 'YZX'); _q.setFromEuler(_e); _p.set(x, y, z); _s.set(l, th, w); return _m.compose(_p, _q, _s); }
  const _top = new THREE.Vector3();

  function pine(b, x, z, s, r, y, far, snowy) {
    const by = (y !== undefined ? y : W3.sample(x, z)) - .01, rot = r() * 6, tiers = far ? 5 : (Q.id === 'low' ? 6 : 9), Hh = .8 * s, tone = .85 + r() * .3;
    mk(x, by, z, 0, 0, 0, .02 * s, Hh * .92, .02 * s); put(b, 'trunk');
    for (let k = 0; k < tiers; k++) {
      const f = k / (tiers - 1), yk = by + Hh * (.2 + .7 * f), len = s * (.24 * (1 - f) + .04), n = far ? 6 : Math.round(9 - 4 * f), tilt = -.42 + .3 * f;
      for (let j = 0; j < n; j++) {
        const az = rot + k * .8 + j / n * 6.283 + (r() - .5) * .3, l = len * (.8 + r() * .4), w = l * (far ? .56 : .38), th = l * .15, tl = tilt + (r() - .5) * .12;
        mkb(x, yk, z, az, tl, l, th, w); put(b, 'branch', C(.13 * tone + r() * .03, .27 * tone + r() * .04, .17 * tone + r() * .03));
        if (snowy && r() < .78) { mkb(x, yk + th * .6, z, az, tl, l * .78, th * .5, w * .78); put(b, 'bsnow'); }
      }
    }
    mk(x, by + Hh * .88, z, 0, rot, 0, .028 * s, .15 * s, .028 * s); put(b, 'tip', C(.15 * tone, .3 * tone, .19 * tone));
  }
  function reed(b, px, pz, hh, r) {
    const h = W3.sample(px, pz); if (h < WL - .03) return;
    const rx = (r() - .5) * .22 + .04, rz = (r() - .5) * .22, ry = r() * 6, base = Math.max(h, WL) - .01, sc = C(.74 + r() * .1, .6 + r() * .08, .34 + r() * .05);
    mk(px, base, pz, rx, ry, rz, .0033, hh, .0033); put(b, 'stem', sc);
    _e.set(rx, ry, rz, 'XYZ'); _top.set(0, hh, 0).applyEuler(_e);
    const tx = _top.x, ty = _top.y, tz = _top.z;
    for (let k = 0; k < 2; k++) { const f = .3 + r() * .4; mk2(px + tx * f, base + ty * f, pz + tz * f, .7 + r() * .6, r() * 6.28, .0048, .09 + r() * .1, .0012); put(b, 'leaf', sc); }
    const pc = C(.9 + r() * .06, .82 + r() * .06, .62 + r() * .1);
    for (let k = 0; k < 3; k++) { mk2(px + tx, base + ty - .003, pz + tz, .22 + k * .2 + r() * .14, 1.57 + (r() - .5) * .9, .0034 + r() * .001, .06 + r() * .035, .0034 + r() * .001); put(b, 'plume', pc); }
  }
  // 칸 안의 아무 곳
  function rndIn(key, r, margin) {
    const c = H.centerK(key), k = 1 - (margin || .06);
    for (let i = 0; i < 12; i++) { const dx = (r() * 2 - 1) * H.R * .866, dz = (r() * 2 - 1) * H.R; if (H.atK(c[0] + dx / k, c[1] + dz / k) === key) return [c[0] + dx, c[1] + dz]; }
    return c;
  }
  /* 걸어서 못 지나가는 것. 나무 줄기는 TREES, 바위와 마을 집은 COLL(칸마다 [x, z, 반지름]), 집과 비닐하우스는 W3.solids(네모).
     W3.pushOut 은 그 안으로 들어간 자리를 가장 가까운 바깥으로 밀어낸다. 걷는 쪽에서는 벽을 타고 미끄러지는 것처럼 된다. */
  const COLL = {}; W3.solids = [];
  W3.pushOut = function (x, z, pr) {
    for (let pass = 0; pass < 2; pass++) {
      const key = H.atK(x, z), ks = [key].concat(H.neighbors(key));
      for (const k of ks) {
        for (const t of TREES[k] || []) { const r = .075 + pr, dx = x - (t[0]), dz = z - (t[1]), d = Math.hypot(dx, dz); if (d < r) { const q = d > 1e-5 ? r / d : 1; x = t[0] + (d > 1e-5 ? dx * q : r); z = t[1] + dz * q; } }
        for (const t of COLL[k] || []) { const r = t[2] + pr, dx = x - t[0], dz = z - t[1], d = Math.hypot(dx, dz); if (d < r) { const q = d > 1e-5 ? r / d : 1; x = t[0] + (d > 1e-5 ? dx * q : r); z = t[1] + dz * q; } }
      }
      for (const b of W3.solids) {
        const dx = x - b.x, dz = z - b.z, ca = Math.cos(b.a), sa = Math.sin(b.a); let lx = dx * ca - dz * sa, lz = dx * sa + dz * ca; const ex = b.hw + pr - Math.abs(lx), ez = b.hd + pr - Math.abs(lz);
        if (ex > 0 && ez > 0) { if (ex < ez) lx = (lx < 0 ? -1 : 1) * (b.hw + pr); else lz = (lz < 0 ? -1 : 1) * (b.hd + pr); x = b.x + lx * ca + lz * sa; z = b.z - lx * sa + lz * ca; }
      }
    }
    return [x, z];
  };
  const TREES = {};          // 칸마다 나무가 선 자리와 높이. 나무 위에 앉는 이웃이 쓴다.
  W3.trees = key => TREES[key] || [];
  function genCell(key, outVeg) {
    const Z = GD.S.z[T.zone], z = GD.zone(T.zone), b = bag(), tile = Z.tiles[key], v = visOf(Z, key), veg = outVeg || v.veg, snowy = !!z.cfg.snow;
    const trees = []; if (!outVeg) { TREES[key] = trees; COLL[key] = []; }
    const r = U.rng(U.hashStr(key) * 31 + 5), d = Q.veg, bl = d >= 1 ? 5 : d >= .6 ? 4 : 3, c = H.centerK(key);
    const clump = (px, pz, col, tiltMax, hMin, hVar, layer) => { const h = W3.sample(px, pz); if (h < WL + .012) return; for (let k = 0; k < bl; k++) { mk2(px + (r() - .5) * .02, h - .004, pz + (r() - .5) * .02, .1 + r() * tiltMax, r() * 6.28, .0034, hMin + r() * hVar, .0034); put(b, layer, col); } };
    if (veg === 'stubble' || veg === 'crop') {
      const green = veg === 'crop';
      for (let a = -6; a <= 6; a++) for (let q = -6; q <= 6; q++) {
        const px = c[0] + a * .09 + (r() - .5) * .02, pz = c[1] + q * .085 + (r() - .5) * .02, keep = r() < d;
        if (!keep || H.atK(c[0] + (px - c[0]) * 1.16, c[1] + (pz - c[1]) * 1.16) !== key) continue;
        const h = W3.sample(px, pz), col = green ? C(.38 + r() * .1, .58 + r() * .1, .25) : C(.8 + r() * .08, .67 + r() * .06, .38 + r() * .05);
        for (let k = 0; k < bl; k++) { mk2(px + (r() - .5) * .012, h - .005, pz + (r() - .5) * .012, r() * .42, r() * 6.28, .0032, (green ? .05 : .03) + r() * .038, .0032); put(b, 'stubble', col); }
      }
      if (z.smallOn.indexOf(tile) >= 0 && !Z.sold[key]) for (let a = 0; a < 4; a++) { const p = rndIn(key, r, .3); mk(p[0], Math.max(W3.sample(p[0], p[1]), WL) + .03, p[1], Math.PI / 2, 0, r() * 3.1, .035, .1, .035); put(b, 'bale'); }
    } else if (veg === 'grass' || veg === 'yard' || veg === 'marsh' || veg === 'stump') {
      const n = Math.round((veg === 'grass' ? 210 : veg === 'marsh' ? 90 : 70) * d), summer = !snowy;
      for (let a = 0; a < n; a++) { const p = rndIn(key, r); const col = veg === 'marsh' ? C(.5 + r() * .1, .52 + r() * .08, .28) : summer ? C(.4 + r() * .14, .58 + r() * .1, .26 + r() * .06) : C(.74 + r() * .1, .66 + r() * .08, .38 + r() * .06); clump(p[0], p[1], col, .6, .045, .075, 'grass'); }
      if (veg === 'marsh') for (let a = 0; a < Math.round(80 * d); a++) { const p = rndIn(key, r); reed(b, p[0], p[1], .2 + r() * .18, r); }
      if (veg === 'stump') for (let a = 0; a < 5; a++) { const p = rndIn(key, r, .25); mk(p[0], W3.sample(p[0], p[1]) - .01, p[1], 0, r() * 6, 0, .03 + r() * .015, .05 + r() * .03, .03 + r() * .015); put(b, 'trunk'); }
    } else if (veg === 'reed') {
      for (let a = 0; a < Math.round(300 * d); a++) { const p = rndIn(key, r, .03); reed(b, p[0], p[1], .3 + r() * .28, r); }
    } else if (veg === 'pine') {
      for (let a = 0; a < 5; a++) { const p = rndIn(key, r, .22), s = .9 + r() * .4; trees.push([p[0], p[1], W3.sample(p[0], p[1]) + .8 * s * .42, .1 * s, 0]); pine(b, p[0], p[1], s, r, undefined, false, snowy); }
      for (let a = 0; a < Math.round(40 * d); a++) { const p = rndIn(key, r); clump(p[0], p[1], C(.6 + r() * .1, .56 + r() * .08, .34), .6, .04, .06, 'grass'); }
    } else if (veg === 'tree') {
      // 넓은잎나무: 걸을 때 올려다보이도록 사람 키의 두세 배로 세운다. 줄기 옆으로 낮은 가지 하나를 내어 부엉이가 앉을 자리로 쓴다.
      for (let a = 0; a < 4; a++) {
        const p = rndIn(key, r, .28), s = 1.7 + r() * .8, by = W3.sample(p[0], p[1]) - .01, tone = .85 + r() * .3, ba = r() * 6.283;
        if (W3.sample(p[0], p[1]) < WL) continue;
        mk(p[0], by, p[1], 0, r() * 6, 0, .026 * s, .5 * s, .026 * s); put(b, 'trunk');
        mk(p[0], by + .3 * s, p[1], 0, -ba, -Math.PI / 2 + .3, .008 * s, .13 * s, .008 * s); put(b, 'trunk');
        trees.push([p[0], p[1], by + .3 * s + .034 * s, Math.cos(ba) * .1 * s, Math.sin(ba) * .1 * s]);
        for (let k = 0; k < 3; k++) { mk(p[0] + (r() - .5) * .14 * s, by + (.52 + k * .1 + r() * .05) * s, p[1] + (r() - .5) * .14 * s, r() * 3, r() * 3, 0, (.17 - k * .03) * s, (.14 - k * .02) * s, (.17 - k * .03) * s); put(b, 'crown', C(.24 * tone + r() * .05, .46 * tone + r() * .08, .2 * tone)); }
      }
      for (let a = 0; a < Math.round(50 * d); a++) { const p = rndIn(key, r); clump(p[0], p[1], C(.36 + r() * .1, .55 + r() * .1, .24), .6, .04, .06, 'grass'); }
    } else if (veg === 'pebble' || veg === 'boulder') {
      const big = veg === 'boulder', n = big ? 5 : Math.round(12 * d);
      for (let a = 0; a < n; a++) { const p = rndIn(key, r, big ? .25 : .08), s = big ? .12 + r() * .14 : .02 + r() * .035, h = W3.sample(p[0], p[1]); mk(p[0], h + s * .25, p[1], r() * 3, r() * 3, r() * 3, s * 1.3, s * (big ? 1.1 : .7), s); if (big && !outVeg) COLL[key].push([p[0], p[1], s * 1.05]); const t = .46 + r() * .16; put(b, 'rock', C(t, t * .97, t * .92)); }
    } else if (veg === 'hut') {      // 마을: 한 칸에 작은 집 둘. 벽 2.0 x 1.5m, 처마 2.0m, 지붕 끝 2.9m
      const ax = r() * 3.14;
      for (const sg of [-1, 1]) { const px = c[0] + Math.cos(ax) * sg * .27, pz = c[1] + Math.sin(ax) * sg * .27, h = W3.sample(px, pz) - .01, ry = ax + (r() - .5) * .5, s = .92 + r() * .16; mk(px, h, pz, 0, ry, 0, .74 * s, .74 * s, .56 * s); put(b, 'box', C(.92, .88, .8)); mk(px, h + .74 * s, pz, 0, ry, 0, .7 * s, .33 * s, .56 * s); put(b, 'roof', C(.5 + r() * .2, .32, .26)); if (!outVeg) COLL[key].push([px, pz, .36 * s]); }
    } else if (veg === 'weir') {
      for (let a = -3; a <= 3; a++) { mk(c[0] + a * .14, Math.min(W3.sample(c[0] + a * .14, c[1]), WL) - .04, c[1], 0, 0, 0, .13, .12, .1); put(b, 'box', C(.62, .62, .6)); }
    }
    if (tile === 'path') for (let a = 0; a < 10; a++) { const p = rndIn(key, r, .1), s = .012 + r() * .014; mk(p[0], W3.sample(p[0], p[1]) + s * .2, p[1], r() * 3, r() * 3, r() * 3, s * 1.3, s * .6, s); const t = .5 + r() * .14; put(b, 'rock', C(t, t * .96, t * .9)); }
    return b;
  }
  const VEG = {};
  function fill(which, bags, parent, only) {
    for (const name in LAYER) {
      if (only && !only(name)) continue;
      const L = LAYER[name]; let n = 0; for (const b of bags) n += b[name].m.length / 16;
      let mesh = L[which];
      if (mesh && (n > mesh.userData.cap || !n)) { parent.remove(mesh); mesh.dispose(); mesh = L[which] = null; }
      if (!n) continue;
      if (!mesh) {
        const cap = Math.ceil(n * 1.25) + 16; mesh = L[which] = new THREE.InstancedMesh(L.geo, L.mat, cap); mesh.userData.cap = cap;
        mesh.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(cap * 3), 3);
        mesh.castShadow = L.shadow && which !== 'far' && !(which === 'fbig' && TREEL[name]); mesh.receiveShadow = which !== 'far'; mesh.frustumCulled = false; parent.add(mesh);
      }
      const ma = mesh.instanceMatrix.array, ca = mesh.instanceColor.array; let o = 0;
      for (const b of bags) { const src = b[name]; if (!src.m.length) continue; ma.set(src.m, o * 16); ca.set(src.c, o * 3); o += src.m.length / 16; }
      mesh.count = n; mesh.instanceMatrix.needsUpdate = true; mesh.instanceColor.needsUpdate = true;
    }
  }
  function refreshVeg(keys) {
    const Z = GD.S.z[T.zone];
    if (!keys) {
      for (const k in VEG) delete VEG[k]; for (const k in TREES) delete TREES[k]; for (const k in COLL) delete COLL[k]; keys = Object.keys(Z.tiles);
      // 구역 바깥 두 겹: 걸을 때 구역이 풍경과 이어져 보이도록 풀이나 나무를 세운다
      const ov = GD.zone(T.zone).cfg.outVeg, bags = [];
      if (FIELD) {          // 넓은 들: 작은 것(풀, 갈대)은 OUTG, 큰 것(나무, 전봇대, 탐조대)은 FBIG. 둘 다 걸을 때만 보인다
        const b = bag(); T.cells.forEach((k, i) => { if (!T.inZone[i]) genFieldCell(k, b); }); genFieldExtras(b); bags.push(b);
        fill('out', bags, W3.OUTG, nm => SMALL[nm]); fill('fbig', bags, W3.FBIG, nm => !SMALL[nm]);
      } else {
        if (ov) T.cells.forEach((k, i) => { if (!T.inZone[i]) bags.push(genCell(k, ov)); });
        fill('out', bags, W3.OUTG);
      }
    }
    keys.forEach(k => { if (Z.tiles[k] !== undefined) { const b = genCell(k); for (const n in b) { b[n].m = new Float32Array(b[n].m); b[n].c = new Float32Array(b[n].c); } VEG[k] = b; } });
    fill('near', Object.keys(VEG).map(k => VEG[k]), W3.LAND);
  }

  /* ---------- 구역 너머의 풍경 (걸을 때만 보인다) ---------- */
  let farBuilt = null; const farMats = [];
  function buildFar() {
    const z = GD.zone(T.zone), snowy = !!z.cfg.snow, rIn = FIELD ? FL.rIn : W3.zoneR + .8, sig = T.zone + rIn.toFixed(2) + rimMode(), sea = !!z.cfg.sea;
    if (farBuilt === sig) return; farBuilt = sig;
    for (const o of W3.FAR.children.slice()) { W3.FAR.remove(o); if (o.geometry && !o.isInstancedMesh) o.geometry.dispose(); }
    for (const n in LAYER) LAYER[n].far = null;
    // 멀리 보이는 것의 재질은 구역마다 새로 만든다. 가꾸는 화면의 옅은 바램 목록에서 예전 것을 빼고 새것을 넣는다.
    for (const m of farMats) m.dispose(); farMats.length = 0;
    // 너른 들: 가운데가 뚫린 둥근 띠
    const SEG = 56, RING = 22, pos = [], col = [], idx = [];
    for (let j = 0; j <= RING; j++) {
      const f = j / RING, d = rIn + (72 - rIn) * f * f;
      for (let i = 0; i <= SEG; i++) {
        const a = i / SEG * 6.2832, x = Math.cos(a) * d, zz = Math.sin(a) * d, sk = sea ? U.sstep(-rIn * .35, -rIn - .5, x) : 0, y = FIELD ? farY(x, zz, d) : (-.02 + (U.fbm(x * .15 + 2, zz * .15) - .5) * .3 * U.sstep(rIn + 1, rIn + 8, d)) * (1 - sk) - .7 * sk;
        pos.push(x, y, zz);
        const sn = snowy ? U.sstep(.44, .6, U.fbm(x * .21 + 3, zz * .21 + 7)) : 0, k = .9 + .2 * U.vnoise(x * .7, zz * .7), g0 = z.cfg.farColor || (snowy ? [.74, .66, .46] : [.5, .6, .34]);
        _c.setRGB(g0[0] * k * (1 - sn) + .86 * sn, g0[1] * k * (1 - sn) + .875 * sn, g0[2] * k * (1 - sn) + .91 * sn).convertSRGBToLinear(); col.push(_c.r, _c.g, _c.b);
      }
    }
    for (let j = 0; j < RING; j++) for (let i = 0; i < SEG; i++) { const a = j * (SEG + 1) + i, b = a + 1, c = a + SEG + 1, d2 = c + 1; idx.push(a, c, b, b, c, d2); }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3)); g.setIndex(idx); g.computeVertexNormals();
    const fm = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1, envMap: W3.env, envMapIntensity: .3 }), m = new THREE.Mesh(g, fm); m.receiveShadow = true; W3.FAR.add(m); farMats.push(fm);
    const r = U.rng(123), mh1 = mat(snowy ? C(.52, .53, .5) : C(.36, .46, .34), { roughness: 1, envMapIntensity: .2 }), mh2 = mat(snowy ? C(.58, .64, .72) : C(.46, .56, .6), { roughness: 1, envMapIntensity: .2 });
    farMats.push(mh1, mh2);
    if (GPU || FIELD) {       // 현실감: 둥근 덩어리 대신 능선이 있는 산을 세 겹 두른다. 넓은 들이 켜져 있으면 WebGL 쪽도 같다(먼 겹일수록 안개에 묻혀 공기 원근이 생긴다)
      const ridge = (r0, r1, hMax, seed, lo, hi) => {
        const SEG = 200, ROW = 8, pos = [], col = [], idx = [], ph = seed * 13.7;
        for (let j = 0; j <= ROW; j++) for (let i = 0; i <= SEG; i++) {
          const t = j / ROW, a = i / SEG * 6.2832, ca = Math.cos(a), sa = Math.sin(a), nx = ca * 2.4 + ph, nz = sa * 2.4 + ph;
          const Hh = hMax * (.2 + .8 * U.fbm(nx, nz)) * (.7 + .6 * U.fbm(nx * 3.3 + 9, nz * 3.3)), k = sea ? U.sstep(.05, .4, ca) : 1, rad = r0 + (r1 - r0) * t;
          pos.push(ca * rad, (Hh * Math.pow(Math.sin(t * Math.PI / 2), 1.5) + (U.fbm(ca * rad * .4 + 3, sa * rad * .4) - .5) * hMax * .22 * t) * k - .45, sa * rad);
          const m = U.sstep(.35, .95, t * (.8 + .4 * U.fbm(nx * 5, nz * 5))), q = .88 + .24 * U.vnoise(a * 60, j * 3.1);
          _c.setRGB((lo[0] + (hi[0] - lo[0]) * m) * q, (lo[1] + (hi[1] - lo[1]) * m) * q, (lo[2] + (hi[2] - lo[2]) * m) * q).convertSRGBToLinear(); col.push(_c.r, _c.g, _c.b);
        }
        for (let j = 0; j < ROW; j++) for (let i = 0; i < SEG; i++) { const a = j * (SEG + 1) + i, b = a + 1, c = a + SEG + 1; idx.push(a, b, c, b, c + 1, c); }
        const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3)); g.setIndex(idx); g.computeVertexNormals();
        const nr = g.attributes.normal; let up = 0; for (let i = 0; i < nr.count; i += 37) up += nr.getY(i); if (up < 0) for (let i = 0; i < nr.count; i++) nr.setXYZ(i, -nr.getX(i), -nr.getY(i), -nr.getZ(i));      // 법선이 하늘 쪽을 보게 한다
        const rm = mat(0xffffff, { vertexColors: true, roughness: 1, envMapIntensity: 0, side: THREE.DoubleSide }); W3.FAR.add(new THREE.Mesh(g, rm)); farMats.push(rm);      // 하늘 비침은 낮의 하늘로 굳어 있어서 밤에 산이 붉게 떴다. 해와 하늘빛만 받게 한다.
      };
      const o = FIELD ? FL.rIn - 10 : 0;        // 넓은 들이 켜져 있으면 능선을 들 바깥으로 민다
      ridge(12.5 + o, 21 + o, 1.5, 3, snowy ? [.62, .58, .44] : (z.cfg.farColor || [.44, .54, .32]), snowy ? [.8, .8, .78] : [.4, .5, .36]);
      ridge(21 + o, 33 + o, 3.6, 1, snowy ? [.5, .5, .46] : [.34, .44, .31], snowy ? [.84, .86, .9] : [.5, .56, .44]);
      ridge(37 + o, 54 + o, 8.5, 2, snowy ? [.56, .6, .66] : [.42, .52, .52], snowy ? [.88, .9, .94] : [.58, .64, .66]);
    } else {
    for (let i = 0; i < 16; i++) { const a = i / 16 * 6.283 + r() * .3, d = 26 + r() * 6, h = new THREE.Mesh(G.sph, mh1); if (sea && Math.cos(a) < .15) continue; h.position.set(Math.cos(a) * d, -.4, Math.sin(a) * d); h.scale.set(7 + r() * 6, 1.2 + r() * 1.5, 5 + r() * 4); h.rotation.y = r() * 3; W3.FAR.add(h); }
    for (let i = 0; i < 18; i++) { const a = i / 18 * 6.283 + r() * .3, d = 39 + r() * 9, h = new THREE.Mesh(G.sph, mh2); if (sea && Math.cos(a) < .15) continue; h.position.set(Math.cos(a) * d, -.5, Math.sin(a) * d); h.scale.set(10 + r() * 8, 3 + r() * 4, 7 + r() * 5); h.rotation.y = r() * 3; W3.FAR.add(h); }
    }
    const b = bag();
    for (let i = 0; i < Q.far; i++) { const a = r() * 6.283, d = rIn + 2.5 + r() * 22, x = Math.cos(a) * d, zz = Math.sin(a) * d, s = 1 + r() * .9; if (sea && x < 3) continue; pine(b, x, zz, s, r, 0, true, snowy); }
    fill('far', [b], W3.FAR);
    if (sea) {                 // 바다: 구역의 물과 겹치지 않게 아주 조금 낮춘다
      // 넓은 들이 켜져 있으면 들 안의 바다는 둘레의 물(fwater)이 그리고, 여기는 들 바깥만 그린다(겹쳐 그리면 물이 두 겹으로 진해진다)
      const sg = FIELD ? new THREE.RingGeometry(FL.R + 1.7, 85, 96, 1) : new THREE.PlaneGeometry(170, 170); sg.rotateX(-Math.PI / 2);
      const sm = new THREE.Mesh(sg, FIELD ? fwaterMat : waterMat); sm.position.y = WL - .004; sm.renderOrder = 1; W3.FAR.add(sm);
    }
  }

  /* ================= 넓은 들: 판 둘레의 걸을 수 있는 땅 (12월 1일, GD-40) =================
     판(칸) 둘레에 걸을 수 있는 들을 넓게 깐다. 들은 칸이 아니어서 모델 판단, 돈, 칸 규칙에 들어가지 않는다.
     판과 들은 한 세모 그물이고 같은 셰이더와 잡음, 같은 눈 얼룩 셈을 쓴다. 판 가까이에서 들은 판의 바탕 칸과 같은 높이와 색이고,
     멀어질수록 구역의 풍경(논배미와 둑, 냇물과 자갈 여울, 숲 가장자리, 갯골과 염생식물)이 나타난다. 땅은 아주 완만하게 오르내린다.
     - fieldAt(x, z): 그 자리의 높이, 색, 눈, 길인지, 무엇인지(kind). 세모 그물의 점마다 한 번 셈한다.
     - 둘레의 풀과 나무는 칸마다 드문드문 놓고, 멀수록 줄여서 땅의 색이 대신한다. 작은 것은 W3.OUTG, 큰 것은 W3.FBIG. 걸을 때만 보인다.
     - 가꾸는 화면에서는 판에서 멀어질수록 하늘 공의 바탕빛으로 사라진다(setFade). 판은 그대로라서 주인공으로 읽힌다.
       CFG.field.rim 을 'island' 로 두면 예전처럼 섬으로 잘린 흙 단면이 된다. */
  function rimMode() { return FIELD ? (FC.rim || 'blend') : 'island'; }
  const FO = { h: 0, c: [0, 0, 0], snow: 0, path: 0, kind: '', fk: 0 }, FQ = { h: 0, c: [0, 0, 0], snow: 0, path: 0, kind: '', fk: 0 };
  const dike = (d, hw, sl) => 1 - U.sstep(hw, hw + sl, d);       // 둑의 단면: 위는 평평하고 옆은 비탈
  const lerp = (a, b, t) => a + (b - a) * t;
  const hash2 = (a, b) => { const v = Math.sin(a * 127.1 + b * 311.7) * 43758.5453; return v - Math.floor(v); };
  // 아주 완만한 오르내림. 판 가까이는 0 이라 판과 같은 높이로 이어진다.
  const und = (x, z, r) => (U.fbm(x * .16 + 4, z * .16 + 9) - .5) * .26 * U.sstep(W3.zoneR + 1.2, FL.R, r);
  // 구역마다 굽은 길과 물길의 모양 (u: 구역의 바라보는 쪽, v: 그 옆)
  const roadV = u => .55 * Math.sin(u * .16 + .7) + .25 * Math.sin(u * .37 + 2) - .55 * Math.sin(.7) - .25 * Math.sin(2);
  const roadU = v => FL.ub + .4 * Math.sin(v * .21 + 1);
  const bend = v => .75 * Math.sin(v * .3 + .4) + .3 * Math.sin(v * .71 + 1.3);       // 냇물의 굽이
  const seaX = z => FL.xD + .3 * Math.sin(z * .25 + .6);                            // 갯벌 둑
  function layoutField(zoneId) {
    const zr = W3.zoneR, A = { field: -.6, stream: 2.2, forest: .9, coast: 2.9 }[zoneId], kind = A === undefined ? 'plain' : zoneId, z = GD.zone(zoneId);
    FL.R = Math.max(FC.radius || 11.5, zr + 7.7); FL.kind = kind; FL.A = A || 0; FL.view = A; FL.ca = Math.cos(FL.A); FL.sa = Math.sin(FL.A);
    FL.rIn = FL.R + 1.6; FL.fade0 = zr * (FC.fade0 || 1.5); FL.fade1 = zr * (FC.fade1 || 2.5);
    const bt = V.tile(z.base) || V.tile('grass'); FL.base = bt.h; FL.baseC = bt.c; FL.baseSnow = bt.snow === undefined ? 0 : bt.snow;
    const P = (u, v) => [u * FL.ca - v * FL.sa, u * FL.sa + v * FL.ca], hd = (u, v) => { const p = P(u, v); return { x: p[0], z: p[1] }; };
    // 탐조대는 판을 바라보게 길가에 놓는다. 먼 마을은 지붕 몇 채가 보이는 자리(구역의 바라보는 쪽 가까이)에 둔다.
    if (kind === 'field') { FL.ub = zr + 2.5; FL.hides = [hd(roadU(1.9) - .75, 1.9), hd(-(zr + 1.7), roadV(-(zr + 1.7)) - .78)]; FL.village = { a: FL.A + .5, r: FL.R - 1.4, n: 5 }; }
    else if (kind === 'stream') { FL.D = zr + 2.7; FL.uL = zr + .75; FL.hides = [hd(FL.uL + bend(2.4) * .4, 2.4), hd(-(zr + 1.3), 1.0)]; FL.village = { a: FL.A + .42, r: FL.R - 1.2, n: 4 }; }
    else if (kind === 'forest') { FL.rt = zr + 1.3; FL.A2 = FL.A + 2.5; const h = a => { const rr = FL.rt + .5 * Math.sin(a * 2 + 1) + .3 * Math.sin(a * 5 + 2) + .45; return { x: Math.cos(a) * rr, z: Math.sin(a) * rr }; }; FL.hides = [h(FL.A - 1.25), h(FL.A + 1.9)]; FL.village = null; }
    else if (kind === 'coast') { FL.xD = zr + 1.6; FL.hides = [{ x: seaX(2.0), z: 2.0 }, { x: Math.cos(1.75) * (zr + 1.2), z: Math.sin(1.75) * (zr + 1.2) }]; FL.village = { a: -.35, r: FL.R - 1.3, n: 5 }; }
    else { FL.hides = []; FL.village = null; }
    FL.hides.forEach(h => { h.y = 0; h.a = Math.atan2(-h.x, -h.z); });
  }
  // 멀리 보이는 너른 들의 높이와 색. 들의 끝은 이것과 같아지도록 섞어서 이음매가 보이지 않게 한다.
  function farY(x, z, d) { const sk = T.sea ? U.sstep(-FL.rIn * .35, -FL.rIn - .5, x) : 0; return (FL.base - .012 + (U.fbm(x * .15 + 2, z * .15) - .5) * .3 * U.sstep(FL.rIn + 1, FL.rIn + 8, d)) * (1 - sk) - .7 * sk; }
  function fieldAt(x, z, o) {
    const r = Math.hypot(x, z), u = x * FL.ca + z * FL.sa, v = -x * FL.sa + z * FL.ca, zr = W3.zoneR, jit = .94 + .12 * U.vnoise(x * 2.3, z * 2.3);
    const away = U.sstep(zr + .5, zr + 3.2, r);            // 판에서 멀어질수록 1. 판 가까이는 판의 바탕 칸과 같다
    const fade = U.sstep(FL.R + 1.9, FL.R + .3, r);         // 들의 끝으로 갈수록 0: 멀리 보이는 너른 들과 같아진다
    const lift = und(x, z, r), ground = Math.max(FL.base + lift, WL + .03);
    let h = ground, c0 = FL.baseC[0] * jit, c1 = FL.baseC[1] * jit, c2 = FL.baseC[2] * jit, sn = FL.baseSnow, path = 0, kind = 'plain', fk = 0;
    const kd = FL.kind, mixc = (rgb, t) => { c0 = lerp(c0, rgb[0], t); c1 = lerp(c1, rgb[1], t); c2 = lerp(c2, rgb[2], t); };
    if (kd === 'field') {
      // 겨울 논: 살짝 휜 논배미. 배미마다 높이가 조금 달라 둑이 낮은 계단이 된다. 둑이 없는 곳은 두 배미가 합쳐진다.
      const wu = u + (U.fbm(x * .2 + 3, z * .2) - .5) * 1.7 + (U.fbm(x * .55, z * .55 + 6) - .5) * .35, wv = v + (U.fbm(x * .19 + 8, z * .19 + 1) - .5) * 1.5 + (U.fbm(x * .6 + 2, z * .6) - .5) * .3;
      const PU = 2.7, PV = 1.9, pu = wu + .4, pv = wv + .2, iu = Math.floor(pu / PU), iv = Math.floor(pv / PV), fu = pu - iu * PU, fv = pv - iv * PV;
      const keepU = hash2(fu < PU / 2 ? iu : iu + 1, iv + 50) > .22, keepV = hash2(iu + 70, fv < PV / 2 ? iv : iv + 1) > .22;
      const bd = Math.min(keepU ? Math.min(fu, PU - fu) : 9, keepV ? Math.min(fv, PV - fv) : 9);
      const cu = (iu + .5) * PU - .4, cv = (iv + .5) * PV - .2, pc = [cu * FL.ca - cv * FL.sa, cu * FL.sa + cv * FL.ca];
      const floor = Math.max(FL.base + und(pc[0], pc[1], Math.hypot(pc[0], pc[1])) - .012, WL + .025);
      const row = .93 + .07 * Math.sin(wv * 26 + Math.sin(wu * 2) * .6);       // 그루터기 줄
      kind = 'paddy'; h = lerp(h, floor, away); mixc([.75 * jit * row, .65 * jit * row, .43 * jit], away); sn = lerp(sn, -.06, away);
      const frozen = hash2(iu, iv) < .16 && floor < WL + .09;          // 낮은 배미에 물이 남아 얼었다(무논)
      if (frozen) { const t = U.sstep(.07, .16, bd) * away * fade; h = lerp(h, WL - .022, t); mixc([.4, .36, .3], t); sn = lerp(sn, -1, t); if (t > .5) kind = 'flood'; }
      const bt = (1 - U.sstep(.03, .085, bd)) * away * fade; h += .04 * bt; mixc([.63, .57, .39], bt); sn = lerp(sn, -.12, bt); if (bt > .6) kind = 'bund';
      // 작은 물길: 둘째 둑길 옆을 굽이쳐 흐른다
      const dC = Math.abs(u - roadU(v) - .9 - .28 * Math.sin(v * .43)), ct = (1 - U.sstep(.09, .19, dC)) * away * fade;
      if (ct > 0) { h = lerp(h, WL - .06, ct); mixc([.38, .34, .27], ct); sn = lerp(sn, -1, ct); if (ct > .5) kind = 'ditch'; }
      // 둑길 둘: 살짝 굽은 흙길. 판까지 이어진다
      const dA = Math.abs(v - roadV(u)), dB = Math.abs(u - roadU(v)), rt = Math.max(dike(dA, .26, .2), dike(dB, .24, .18)) * fade;
      if (rt > 0) {
        const rut = dA < .45 ? 1 - U.sstep(.02, .055, Math.abs(dA - .12)) : 1 - U.sstep(.02, .055, Math.abs(dB - .11)), top = ground + .045 * away;
        h = lerp(h, top, rt); mixc([lerp(.6, .48, rut), lerp(.55, .42, rut), lerp(.45, .34, rut)], rt); sn = lerp(sn, lerp(-.22, -.7, rut), rt); if (rt > .6) kind = 'road';
      }
      path = Math.max(1 - U.sstep(.24, .3, dA), 1 - U.sstep(.22, .28, dB)) * fade;
    } else if (kd === 'stream') {
      // 봄 냇가: 굽이치는 냇물, 안쪽 굽이의 자갈 여울, 버드나무 선 강둑
      const b = bend(v), w = u - FL.D - b, aw = Math.abs(w), W = 1.0 + .22 * Math.sin(v * .45 + 2), dS = Math.abs(v);
      mixc([.43 * jit, .57 * jit, .29 * jit], away); kind = 'meadow';
      const inner = Math.sin(v * .3 + .4), gw = w < 0 ? .3 + .55 * Math.max(0, inner) : .25 + .5 * Math.max(0, -inner);
      const gt = (1 - U.sstep(W + gw - .15, W + gw + .1, aw)) * fade;
      if (gt > 0) { const gh = WL + .014 + .012 * U.vnoise(x * 6, z * 6), gc = .58 * (.88 + .24 * U.vnoise(x * 11, z * 11)); h = lerp(h, gh, gt); mixc([gc, gc * .97, gc * .9], gt); sn = -1; if (gt > .5) kind = 'gravel'; }
      if (aw < W + .15) { const t = (1 - U.sstep(W - .05, W + .15, aw)) * fade, deep = WL - .03 - .3 * U.sstep(W, W - .55, aw); h = lerp(h, deep, t); mixc([.42, .4, .33], t); if (t > .5) kind = 'river'; }
      if (dS < .34 && aw < W + .2) h = Math.max(h, WL - .07);        // 징검다리 여울: 냇물을 건너는 자리만 얕다
      const uL = FL.uL + b * .4, L1 = dike(Math.abs(u - uL), .26, .34) * fade, L2 = dike(Math.abs(w - W - 1.0), .24, .34) * fade;
      if (L1 > 0) { const top = 1 - U.sstep(.18, .25, Math.abs(u - uL)); h = lerp(h, ground + .11, L1); mixc([lerp(.42, .58, top), lerp(.55, .52, top), lerp(.28, .4, top)], L1); if (L1 > .6) kind = 'levee'; }
      if (L2 > 0) { h = lerp(h, ground + .09, L2); mixc([.42, .55, .28], L2); }
      const back = Math.abs(v - .4 * Math.sin(u * .3)), sp = Math.max(u > 0 && aw > W + .2 && u < FL.D + b + W + 1.2 ? 1 - U.sstep(.14, .2, dS) : 0, u < 0 ? 1 - U.sstep(.14, .2, back) : 0) * fade;
      if (sp > 0) { mixc([.58, .51, .38], sp); h -= .004 * sp; }
      path = Math.max(sp, (1 - U.sstep(.18, .25, Math.abs(u - uL))) * fade);
    } else if (kd === 'forest') {
      // 여름 숲: 판 둘레의 풀밭에서 숲 가장자리로 천천히 짙어진다. 숲 바닥은 이끼와 낙엽
      const ang = Math.atan2(z, x), dR = Math.abs(r - FL.rt - .5 * Math.sin(ang * 2 + 1) - .3 * Math.sin(ang * 5 + 2)), fm = U.sstep(FL.rt + .9, FL.rt + 2.8, r);
      const leaf = U.sstep(.42, .62, U.fbm(x * 1.3 + 2, z * 1.3)), floorC = [lerp(.3, .45, leaf) * jit, lerp(.38, .34, leaf) * jit, lerp(.2, .2, leaf) * jit];
      mixc([.4 * jit, .55 * jit, .27 * jit], away); mixc(floorC, fm * fade); kind = 'meadow';
      const u2 = x * Math.cos(FL.A2) + z * Math.sin(FL.A2), v2 = -x * Math.sin(FL.A2) + z * Math.cos(FL.A2);
      const d1 = u > 0 ? Math.abs(v - .3 * Math.sin(u * .5)) : 9, d2 = u2 > 0 ? Math.abs(v2 - .3 * Math.sin(u2 * .45 + 1)) : 9;
      const tr = Math.max(1 - U.sstep(.14, .22, dR), 1 - U.sstep(.13, .21, d1), 1 - U.sstep(.12, .2, d2)) * fade;
      if (tr > 0) { mixc([.48, .41, .3], tr * .85); h -= .005 * tr; if (tr > .5) kind = 'trail'; }
      path = tr;
      const near = Math.min(dR, d1, d2);
      fk = fm * U.sstep(.35, .8, near) * U.sstep(.3, .45, U.fbm(x * .38 + 11, z * .38 + 4)); if (fk > .5) kind = 'forest';
    } else if (kd === 'coast') {
      // 가을 바닷가: 모래밭에서 갯벌로. 갯골이 굽이치고 갯벌 위쪽에 칠면초 같은 붉은 염생식물. 판 뒤로 풀 덮인 갯벌 둑
      const shore = -zr * .5 + (U.fbm(z * .4, 3.3) - .5) * .6, flatEnd = -(FL.R - 1.6), xD = seaX(z);
      mixc([.8 * jit, .73 * jit, .56 * jit], away); kind = 'sand';
      if (x > shore + 1.2) { const g = U.sstep(shore + 1.2, shore + 3, x) * (1 - U.sstep(xD - .6, xD - .3, x)) * U.sstep(.35, .55, U.fbm(x * .5, z * .5 + 3)); mixc([.6 * jit, .6 * jit, .4 * jit], g * away); }
      if (x < shore) {
        const b = U.sstep(shore, shore - .8, x), wetk = .85 + .3 * U.vnoise(x * 1.7, z * 1.7);
        h = lerp(h, WL + .006 + .003 * Math.sin(z * 14 + x * 3), b); mixc([.36 * wetk, .33 * wetk, .29 * wetk], b); if (b > .5) kind = 'flat';
        const salt = U.sstep(.5, .62, U.fbm(x * 1.4 + 5, z * 1.4)) * U.sstep(shore - 2.6, shore - 1.4, x) * (1 - U.sstep(shore - .4, shore - .1, x)) * .75;
        if (salt > 0) { mixc([.44, .31, .27], salt * .8 * fade); if (salt > .4 && kind === 'flat') kind = 'salt'; }
        const cx1 = -(zr + 3.1) + 1.1 * Math.sin(z * .42 + .5) + .45 * Math.sin(z * 1.05 + 2), cx2 = -(zr + 5.6) + .9 * Math.sin(z * .5 + 1.7), dc = Math.min(Math.abs(x - cx1), Math.abs(x - cx2) * 1.3);
        const ck = (1 - U.sstep(.16, .36, dc)) * b * fade; if (ck > 0) { h = lerp(h, WL - .11, ck); mixc([.33, .36, .35], ck); if (ck > .5) kind = 'creek'; }
        const sea = U.sstep(flatEnd, flatEnd - 1.2, x); if (sea > 0) { h = lerp(h, WL - .42, sea); if (sea > .5) kind = 'sea'; }
      }
      if (x > xD + .4) { const rc = U.sstep(xD + .4, xD + 1.0, x); mixc([.66 * jit, .58 * jit, .4 * jit], rc); if (rc > .5) kind = 'reclaim'; }
      const dw = Math.abs(x - xD), dk = dike(dw, .26, .36) * fade;
      if (dk > 0) { h = lerp(h, ground + .11, dk); const top = 1 - U.sstep(.18, .26, dw); mixc([lerp(.5, .63, top), lerp(.54, .59, top), lerp(.34, .5, top)], dk); if (dk > .6) kind = 'dike'; }
      const sp = (1 - U.sstep(.15, .21, Math.abs(z - .25 * Math.sin(x * .6)))) * (x > 0 && x < xD ? 1 : 0) * fade;
      if (sp > 0) mixc([.72, .65, .5], sp * .8);
      path = Math.max(sp, (1 - U.sstep(.18, .26, dw)) * fade);
    }
    // 들의 끝: 멀리 보이는 너른 들의 높이와 색으로 섞는다
    if (fade < 1) { const t = 1 - fade, g0 = farCol(); h = lerp(h, farY(x, z, Math.max(r, FL.rIn)) + .006, t); mixc(g0, t); }
    o.h = h; o.c[0] = c0; o.c[1] = c1; o.c[2] = c2; o.snow = sn; o.path = path; o.kind = kind; o.fk = fk; return o;
  }
  function farCol() { const z = GD.zone(T.zone); return z.cfg.farColor || (z.cfg.snow ? [.74, .66, .46] : [.5, .6, .34]); }

  /* 가꾸는 화면에서 판 둘레가 바탕빛으로 사라지는 셈 (WebGL 쪽). 다 그린 색에, 그 자리 뒤에 보였을 하늘 공 아래쪽의 색(buildSky)을 섞는다.
     WebGPU 쪽은 같은 셈을 안개 노드(buildFogNode)에서 한다. */
  const FADE = { uTF: { value: 0 }, uR0: { value: 6 }, uR1: { value: 10 }, uTint: { value: skyTint } };
  function fadeShader(m, before) {
    m.onBeforeCompile = sh => {
      if (before) before(sh);
      Object.assign(sh.uniforms, FADE);
      sh.vertexShader = 'varying vec3 vFw;\n' + sh.vertexShader.replace('#include <project_vertex>', '#include <project_vertex>\nvFw = (modelMatrix * vec4(transformed, 1.)).xyz;');
      // 다 사라진 곳은 빛 셈을 건너뛰고 바탕빛만 칠한다(가꾸는 화면의 빠르기)
      const pre = 'varying vec3 vFw;uniform float uTF;uniform float uR0;uniform float uR1;uniform vec3 uTint;\nvec3 gdBg() { float e = normalize(vFw - cameraPosition).y; return min(mix(vec3(.94, .86, .74), vec3(.93, .88, .79), smoothstep(0., -.3, e)) * uTint, vec3(1.)); }\n';
      sh.fragmentShader = pre + sh.fragmentShader.replace('void main() {', 'void main() {\nfloat gdF = uTF * smoothstep(uR0, uR1, length(vFw.xz)); if (gdF > .995) { gl_FragColor = vec4(gdBg(), 1.); return; }')
        .replace('#include <dithering_fragment>', '#include <dithering_fragment>\nif (gdF > 0.) gl_FragColor.rgb = mix(gl_FragColor.rgb, gdBg(), gdF);');
    };
    m.customProgramCacheKey = () => 'gdfade' + (before ? 'w' : '');
  }
  function setFade(on) {
    FADE.uTF.value = on ? 1 : 0; FADE.uR0.value = FL.fade0 || 6; FADE.uR1.value = FL.fade1 || 10;
    if (GPU) { fadeN.value = FADE.uTF.value; fR0N.value = FADE.uR0.value; fR1N.value = FADE.uR1.value; }
  }

  // 둘레의 물(물길, 냇물, 바다). 들녘의 무논은 얇은 얼음이다.
  let fwaterMat = null, ficeMat = null;
  function buildFieldWater() {
    if (fwater) { W3.LAND.remove(fwater); fwater.geometry.dispose(); fwater = null; }
    if (!fwaterMat) {
      fwaterMat = waterMat.clone(); ficeMat = waterMat.clone();
      ficeMat.color.copy(C(.74, .8, .84)); ficeMat.roughness = .3; ficeMat.metalness = .15; ficeMat.opacity = .9; ficeMat.envMapIntensity = .8; ficeMat.normalScale = new THREE.Vector2(.06, .06);
      if (!GPU) { fadeShader(fwaterMat, waterMat.onBeforeCompile); fadeShader(ficeMat, waterMat.onBeforeCompile); }
    }
    const P = T.pos.array, idx = T.outIdx, p = [], uv = [];
    for (let i = 0; i < idx.length; i += 3) { const a = idx[i] * 3, b = idx[i + 1] * 3, c = idx[i + 2] * 3; if (Math.min(P[a + 1], P[b + 1], P[c + 1]) < WL + .004) for (const q of [a, b, c]) { p.push(P[q], WL, P[q + 2]); uv.push(P[q], P[q + 2]); } }
    if (!p.length) return;
    const g = new THREE.BufferGeometry(), nr = new Float32Array(p.length); for (let i = 1; i < nr.length; i += 3) nr[i] = 1;
    g.setAttribute('position', new THREE.Float32BufferAttribute(p, 3)); g.setAttribute('normal', new THREE.BufferAttribute(nr, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
    fwater = new THREE.Mesh(g, GD.zone(T.zone).cfg.snow ? ficeMat : fwaterMat); fwater.renderOrder = 2; fwater.receiveShadow = true; W3.LAND.add(fwater);
  }
  // 가꾸는 화면에서만 판의 경계를 아주 옅은 선으로 그린다
  let rimMat = null;
  function buildRimLine() {
    if (rimLine) { W3.LAND.remove(rimLine); rimLine.geometry.dispose(); rimLine = null; }
    if (rimMode() === 'island') return;
    if (!rimMat) rimMat = new THREE.MeshBasicMaterial({ color: C(1, .97, .88), transparent: true, opacity: FC.rimLine === undefined ? .22 : FC.rimLine, depthWrite: false, fog: false });
    const P = T.pos.array, pos = [], wd = .014;
    for (const e of T.rim) {
      const a = e[0] * 3, b = e[1] * 3, ax = P[a], az = P[a + 2], bx = P[b], bz = P[b + 2], dx = bx - ax, dz = bz - az, l = Math.hypot(dx, dz) || 1;
      let nx = -dz / l, nz = dx / l; if (nx * (ax + bx) + nz * (az + bz) < 0) { nx = -nx; nz = -nz; }       // 바깥쪽
      const ya = Math.max(P[a + 1], WL) + .01, yb = Math.max(P[b + 1], WL) + .01, ex = nx * wd, ez = nz * wd;
      pos.push(ax - ex, ya, az - ez, bx - ex, yb, bz - ez, bx + ex, yb, bz + ez, ax - ex, ya, az - ez, bx + ex, yb, bz + ez, ax + ex, ya, az + ez);
    }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
    rimLine = new THREE.Mesh(g, rimMat); rimLine.renderOrder = 6; rimLine.visible = W3.mode !== 'walk'; W3.LAND.add(rimLine);
  }

  /* 둘레의 풀과 나무. 칸이 아니라 W3.trees 에 들지 않지만, 나무 줄기와 전봇대와 바위와 집은 걸을 때 막는다(TREES, COLL).
     크기는 실제 치수(m)에 1/2.7 을 곱한다. 땅에 붙어 보이도록 큰 것 밑에는 옅은 그늘 원(blob)을 깐다(그림자가 없는 낮음 설정에서도 보인다). */
  const SMALL = { stubble: 1, grass: 1, stem: 1, leaf: 1, plume: 1 }, MU = 1 / 2.7;
  const TREEL = { trunk: 1, crown: 1, branch: 1, bsnow: 1, tip: 1 };      // 둘레의 나무는 그림자를 드리우지 않고 밑의 그늘 원으로 땅에 붙인다(빠르기)
  function blob(b, x, z, rad, k) { mk(x, W3.sample(x, z) + .006, z, 0, 0, 0, rad, 1, rad); put(b, 'blob', _c.setScalar(k || 1)); }
  function genFieldCell(key, b) {
    const c = H.centerK(key), rc = Math.hypot(c[0], c[1]); if (rc > FL.R + 1.4) return;
    const r = U.rng(U.hashStr(key) * 17 + 3), z = GD.zone(T.zone), snowy = !!z.cfg.snow, trees = TREES[key] = [], coll = COLL[key] = [], kd = FL.kind, far = rc > FL.R - .5;
    const dens = Q.veg * (1 - .78 * U.sstep(W3.zoneR + 2, FL.R, rc));        // 멀수록 풀을 줄이고 땅의 색이 대신한다
    const at = p => fieldAt(p[0], p[1], FQ), bl = Q.veg >= 1 ? 4 : Q.veg >= .6 ? 3 : 2;
    const clump = (px, pz, col, hMin, hVar, layer) => { const h = W3.sample(px, pz); if (h < WL + .012) return; for (let k = 0; k < bl; k++) { mk2(px + (r() - .5) * .02, h - .004, pz + (r() - .5) * .02, .1 + r() * .6, r() * 6.28, .0034, hMin + r() * hVar, .0034); put(b, layer, col); } };
    const tree = (px, pz, s, leaf, droop) => {      // 넓은잎나무와 버드나무(droop). 판의 나무와 같은 모양
      const by = W3.sample(px, pz) - .01, tone = .85 + r() * .3; if (by < WL) return;
      mk(px, by, pz, 0, r() * 6, 0, .026 * s, .5 * s, .026 * s); put(b, 'trunk'); trees.push([px, pz, by + .3 * s, 0, 0]);
      for (let k = 0; k < (far ? 2 : 3); k++) { const w = (.18 - k * .03) * s, hh = droop ? w * 1.35 : (.14 - k * .02) * s; mk(px + (r() - .5) * .14 * s, by + (droop ? .42 + k * .09 : .5 + k * .1 + r() * .05) * s, pz + (r() - .5) * .14 * s, r() * 3, r() * 3, 0, w, hh, w); put(b, 'crown', C(leaf[0] * tone, leaf[1] * tone, leaf[2] * tone)); }
      blob(b, px, pz, .22 * s, .8);
    };
    const bare = (px, pz, s) => {         // 잎 진 겨울나무: 줄기와 가지만
      const by = W3.sample(px, pz) - .01, Hh = .95 * s, col = C(.4, .36, .33); if (by < WL + .02) return;
      mk(px, by, pz, 0, 0, 0, .024 * s, Hh, .024 * s); put(b, 'pole', col); trees.push([px, pz, by + Hh * .6, 0, 0]);
      for (let k = 0; k < 7; k++) { const f = .38 + k * .085, az = r() * 6.28 + k * 2.4; mk2(px, by + Hh * f, pz, .45 + r() * .45, az, .009 * s * (1.2 - f), (.42 - f * .22) * s, .009 * s * (1.2 - f)); put(b, 'pole', col); }
      blob(b, px, pz, .2 * s, .6);
    };
    if (kd === 'field') {
      for (let a = 0; a < Math.round(18 * dens); a++) {       // 벼 그루터기: 눈 사이로 드문드문
        const p = rndIn(key, r), f = at(p); if (f.kind !== 'paddy' || W3.snowAt(p[0], p[1]) > .5) continue;
        const h = W3.sample(p[0], p[1]), col = C(.78 + r() * .08, .66 + r() * .06, .38 + r() * .05);
        for (let k = 0; k < bl; k++) { mk2(p[0] + (r() - .5) * .012, h - .005, p[1] + (r() - .5) * .012, r() * .42, r() * 6.28, .0032, .028 + r() * .028, .0032); put(b, 'stubble', col); }
      }
      for (let a = 0; a < Math.round(10 * dens); a++) { const p = rndIn(key, r), f = at(p); if (f.kind === 'bund' || f.kind === 'ditch' && r() < .5) clump(p[0], p[1], C(.72 + r() * .08, .64 + r() * .06, .42), .04, .07, 'grass'); }     // 둑의 마른 풀
      for (let a = 0; a < Math.round(4 * dens); a++) { const p = rndIn(key, r); if (at(p).kind === 'ditch') reed(b, p[0], p[1], .22 + r() * .2, r); }
      const nearHide = FL.hides.some(h => Math.hypot(h.x - c[0], h.z - c[1]) < 1.6);
      if (!far && !nearHide && rc > W3.zoneR + 1.5 && at(c).kind === 'paddy' && r() < .035) for (let a = 0; a < 3 + (r() * 3 | 0); a++) {     // 곤포 사일리지: 실제 지름 1.2m, 길이 1.2m
        const p = [c[0] + (r() - .5) * .7, c[1] + (r() - .5) * .7]; if (at(p).kind !== 'paddy') continue; const h = W3.sample(p[0], p[1]), rad = .6 * MU;
        mk(p[0], h + rad - .01, p[1], Math.PI / 2, 0, r() * 3.1, rad, 1.2 * MU, rad); put(b, 'wrap'); coll.push([p[0], p[1], rad]); blob(b, p[0], p[1], rad * 1.5, .9);
      }
      if (rc > W3.zoneR + 2.2 && r() < .035) { const p = rndIn(key, r, .25), f = at(p); if (f.kind === 'bund' || f.kind === 'paddy') bare(p[0], p[1], 2 + r() * .9); }      // 논둑의 겨울나무
    } else if (kd === 'stream') {
      for (let a = 0; a < Math.round(40 * dens); a++) { const p = rndIn(key, r), f = at(p); if (f.kind === 'meadow' || f.kind === 'levee') clump(p[0], p[1], r() < .05 ? C(.86, .8, .4) : C(.4 + r() * .14, .58 + r() * .1, .26 + r() * .06), .04, .07, 'grass'); else if (f.kind === 'gravel' && r() < .4) { const s = .015 + r() * .03, h = W3.sample(p[0], p[1]); mk(p[0], h + s * .25, p[1], r() * 3, r() * 3, r() * 3, s * 1.3, s * .7, s); const t = .5 + r() * .18; put(b, 'rock', C(t, t * .98, t * .94)); } }
      for (let a = 0; a < Math.round(14 * dens); a++) { const p = rndIn(key, r), w = Math.abs(p[0] * FL.ca + p[1] * FL.sa - FL.D - bend(-p[0] * FL.sa + p[1] * FL.ca)); if (w > .85 && w < 1.15) reed(b, p[0], p[1], .25 + r() * .22, r); }
      const vv = -c[0] * FL.sa + c[1] * FL.ca, wv = c[0] * FL.ca + c[1] * FL.sa - FL.D - bend(vv), f = at(c);
      if (!far && Math.abs(wv) > 1.35 && Math.abs(wv) < 2.6 && Math.abs(vv) > .6 && r() < .32 && f.kind !== 'levee' && f.path < .2) { const p = rndIn(key, r, .25); tree(p[0], p[1], 1.7 + r() * .6, [.55, .66, .32], true); }    // 강둑의 버드나무
      if (f.kind === 'meadow' && wv < -2.8 && r() < .05) { const p = rndIn(key, r, .25); tree(p[0], p[1], 1.8 + r() * .6, [.28, .46, .21]); }
    } else if (kd === 'forest') {
      const f = at(c);
      for (let a = 0; a < 2; a++) { const p = rndIn(key, r, .2), g = at(p); if (g.fk > .45 && r() < .6 + .35 * g.fk) { const s = (1.3 + r() * 1.1) * (.75 + .25 * g.fk); if (r() < .22) { pine(b, p[0], p[1], s * .75, r, undefined, far, false); trees.push([p[0], p[1], 0, 0, 0]); blob(b, p[0], p[1], .2 * s, .7); } else tree(p[0], p[1], s, [.24, .46, .2]); } }
      if (f.fk > .2 && f.fk < .6 && r() < .4) { const p = rndIn(key, r, .2), h = W3.sample(p[0], p[1]); mk(p[0], h + .03, p[1], 0, r() * 3, 0, .17, .08, .15); put(b, 'crown', C(.24, .38, .18)); }     // 숲 가장자리의 덤불
      for (let a = 0; a < Math.round((f.fk > .5 ? 12 : 42) * dens); a++) { const p = rndIn(key, r), g = at(p); if (g.kind !== 'trail') clump(p[0], p[1], g.fk > .5 ? C(.32 + r() * .08, .44 + r() * .08, .22) : C(.38 + r() * .12, .56 + r() * .1, .25), .035, .06, 'grass'); }
    } else if (kd === 'coast') {
      for (let a = 0; a < Math.round(24 * dens); a++) {
        const p = rndIn(key, r), g = at(p);
        if (g.kind === 'sand' && r() < .4) clump(p[0], p[1], C(.68 + r() * .08, .66 + r() * .06, .42), .05, .08, 'grass');
        else if (g.kind === 'salt') clump(p[0], p[1], C(.52 + r() * .08, .26 + r() * .06, .24), .02, .03, 'grass');      // 칠면초
        else if (g.kind === 'reclaim') { if (r() < .5) reed(b, p[0], p[1], .3 + r() * .25, r); }
        else if (g.kind === 'dike' && p[0] < seaX(p[1]) - .15 && r() < .5) { const s = .03 + r() * .03, h = W3.sample(p[0], p[1]); mk(p[0], h + s * .2, p[1], r() * 3, r() * 3, r() * 3, s * 1.4, s * .8, s); const t = .5 + r() * .12; put(b, 'rock', C(t, t, t * .97)); }
        else if (g.kind === 'dike' && r() < .5) clump(p[0], p[1], C(.6, .62, .38), .04, .06, 'grass');
      }
      if (!far && c[0] > seaX(c[1]) + 2.6 && r() < .25) { const p = rndIn(key, r, .25), s = 1.1 + r() * .4; pine(b, p[0], p[1], s, r, undefined, false, false); trees.push([p[0], p[1], 0, 0, 0]); blob(b, p[0], p[1], .2 * s, .7); }     // 해송
    }
  }
  function genFieldExtras(b) {
    const kd = FL.kind, addColl = (x, z, rad) => { const k = H.atK(x, z); (COLL[k] = COLL[k] || []).push([x, z, rad]); }, P = (u, v) => [u * FL.ca - v * FL.sa, u * FL.sa + v * FL.ca];
    if (kd === 'field') {      // 둑길을 따라 선 콘크리트 전봇대. 실제 높이 8m, 지름 25cm. 전깃줄 두 가닥
      const poles = [];
      for (let t = -FL.R; t <= FL.R; t += 4.6) { const p = P(t, roadV(t) + .78), rr = Math.hypot(p[0], p[1]); if (rr > FL.R + .4 || rr < W3.zoneR + .8) { poles.push(null); continue; } poles.push(p); }
      const ph = 8 * MU, cross = 7.4 * MU;
      poles.forEach((p, i) => {
        if (!p) return; const h = W3.sample(p[0], p[1]) - .01, ry = FL.A;
        mk(p[0], h, p[1], 0, 0, 0, .125 * MU * 1.1, ph, .125 * MU * 1.1); put(b, 'pole', C(.62, .62, .6)); mk(p[0], h + cross, p[1], 0, ry + Math.PI / 2, 0, 1.6 * MU, .05, .05); put(b, 'box', C(.5, .5, .48)); addColl(p[0], p[1], .05); blob(b, p[0], p[1], .14, .8);
        const q = poles[i + 1]; if (!q) return; const hq = W3.sample(q[0], q[1]) - .01, dx = q[0] - p[0], dz = q[1] - p[1], l = Math.hypot(dx, dz), ya = Math.atan2(dx, dz);
        for (const off of [-.22, .22]) { const ox = Math.cos(ry + Math.PI / 2) * off, oz = Math.sin(ry + Math.PI / 2) * off; mk((p[0] + q[0]) / 2 + ox, (h + hq) / 2 + cross + .02 - .06, (p[1] + q[1]) / 2 - oz, 0, ya, 0, .004, .004, l); put(b, 'box', C(.15, .15, .15)); }
      });
    }
    if (kd === 'stream') {     // 징검다리
      for (let t = -1.25; t <= 1.25; t += .26) { const k = Math.round(t / .26), w = FL.D + bend(0) + t, p = P(w, k % 2 ? .05 : -.05); mk(p[0], WL - .02, p[1], 0, k * .7, 0, .09, .07, .075); put(b, 'rock', C(.55, .54, .5)); }
    }
    if (FL.village) {          // 먼 마을: 지붕 몇 채. 실제 크기의 시골집(8 x 6m, 처마 3m)
      const v = FL.village, rr = U.rng(77 + FL.kind.length), roofs = [[.62, .3, .24], [.3, .42, .55], [.62, .44, .3], [.42, .44, .46]];
      for (let i = 0; i < v.n; i++) {
        const a = v.a + (rr() - .5) * .3, d = v.r + (rr() - .5) * 1.2, x = Math.cos(a) * d, z = Math.sin(a) * d, f = fieldAt(x, z, FQ); if (f.kind === 'river' || f.kind === 'sea' || f.kind === 'road' || f.h < WL + .02) continue;
        const y = W3.sample(x, z) - .02, ry = a + Math.PI / 2 + (rr() - .5) * .4, w = 8 * MU, dpt = 6 * MU, eave = 3 * MU, rc = roofs[i % roofs.length];
        mk(x, y, z, 0, ry, 0, w, eave, dpt); put(b, 'box', C(.9, .88, .82)); mk(x, y + eave, z, 0, ry, 0, w * .68, 1.6 * MU, dpt * .78); put(b, 'roof', C(rc[0], rc[1], rc[2]));
        addColl(x, z, w * .55); blob(b, x, z, w * .75, .7);
      }
    }
    for (const hd of FL.hides) hideModel(b, hd);
  }
  // 탐조대: 판을 바라보는 작은 나무 오두막(실제 폭 2.4m, 깊이 2m, 높이 2.3m). 앞벽에 눈높이로 틈이 나 있다. 안에 서면 이웃이 알아채지 않는다.
  function hideModel(b, hd) {
    const x = hd.x, z = hd.z, y = W3.sample(x, z) - .005, ry = Math.atan2(-x, -z), fx = Math.sin(ry), fz = Math.cos(ry), sx = Math.cos(ry), sz = -Math.sin(ry), wood = C(.45, .38, .31), dark = C(.3, .25, .2);       // 비바람에 바랜 나무
    const B = (lx, ly, lz, w, hh, dd, col) => { mk(x + sx * lx + fx * lz, y + ly, z + sz * lx + fz * lz, 0, ry, 0, w, hh, dd); put(b, 'box', col); };
    B(0, 0, 0, .9, .02, .74, dark);                          // 바닥
    B(0, 0, .35, .9, .37, .03, wood); B(0, .62, .35, .9, .24, .03, wood);      // 앞벽과 틈 위의 벽. 틈(0.37~0.62)이 눈높이(0.5)에 온다
    B(-.44, 0, 0, .03, .86, .74, wood); B(.44, 0, 0, .03, .86, .74, wood);     // 옆벽
    for (const lx of [-.44, .44]) B(lx, 0, -.36, .04, .88, .04, dark);
    mk(x - fx * .03, y + .86, z - fz * .03, 0, ry, 0, 1.04, .035, .9); put(b, 'box', C(.3, .3, .32));     // 지붕
    blob(b, x, z, .7, .9); hd.y = y;
  }

  /* ================= 밖에서 부르는 것 ================= */
  // 구역의 땅을 처음부터 짓는다 (구역을 옮기거나 땅을 넓혔을 때)
  W3.build = function (zoneId) {
    const zc = GD.zone(zoneId).cfg; T.sea = !!zc.sea; W3.exposureMul = zc.exposure || 1;
    W3.zoneR = SQ3 * H.R * (GD.S.z[zoneId].rings + .5);
    OUTV.c = zc.snow ? [.74, .68, .46] : zc.farColor || V.tile(GD.zone(zoneId).base).c;
    if (FIELD) layoutField(zoneId);
    buildTopology(zoneId); computeLand(); refreshVeg(null); buildFar();
    SNOW.pts.visible = !!GD.zone(zoneId).cfg.snow;
    W3.setMode(W3.mode || 'tend');
    GD.emit('built', zoneId);
  };
  // 칸이 바뀌었을 때: 높이와 색을 다시 셈하고, 바뀐 칸과 이웃 칸의 풀만 다시 만든다
  W3.updateCells = function (keys) {
    const Z = GD.S.z[T.zone];
    if (!keys || Z.rings !== T.rings) { W3.build(T.zone); return; }
    computeLand();
    const set = {}; keys.forEach(k => { set[k] = 1; H.neighbors(k).forEach(n => { if (Z.tiles[n] !== undefined) set[n] = 1; }); });
    refreshVeg(Object.keys(set));
  };
  W3.setMode = function (mode) {
    W3.mode = mode; const walk = mode === 'walk', open = FIELD && rimMode() !== 'island';    // open: 가꾸는 화면에서도 판 둘레가 보이다가 바탕빛으로 사라진다
    // 둘레의 나무와 풀(OUTG, FBIG), 먼 풍경(FAR)은 걸을 때만 보인다. 가꾸는 화면에서 판을 가리지 않게
    W3.FAR.visible = walk; W3.OUTG.visible = walk; W3.FBIG.visible = walk;
    if (outer) outer.visible = walk || open; if (outerFar) outerFar.visible = walk; if (fwater) fwater.visible = walk || open;
    if (skirt) skirt.visible = !walk; ground.visible = !walk && !open; if (rimLine) rimLine.visible = !walk;
    setFade(!walk && open);
    S.fog.density = walk ? .028 : .007;
  };

  /* 다른 장면 그리기: 집 안(room.js)에 들어가 있는 동안에는 바깥 땅 대신 방(W3.alt.scene)만 그린다.
     같은 카메라와 같은 후처리(높음 설정의 번짐과 색 보정)를 쓴다. WebGPU 쪽은 장면마다 후처리 판을 따로 만든다. */
  W3.alt = null;
  function draw() {
    const A = W3.alt;
    if (!A) { if (comp) comp.render(); else if (pipe) pipe.render(); else R.render(S, cam); return; }
    if (comp) { W3.rpass.scene = A.scene; comp.render(); W3.rpass.scene = S; }
    else if (pipe) (A.pipe || (A.pipe = makePipe(A.scene))).render();
    else R.render(A.scene, cam);
  }
  W3.render = function (dt) {
    uTime.value += dt; if (tN) { tN.value = uTime.value; fogD.value = S.fog.density; }
    if (NM) { NM.offset.x += dt * .004; NM.offset.y += dt * .0025; }
    if (SNOW.pts.visible && !W3.alt) snowFrame(uTime.value, cam.position.x, Math.max(cam.position.y, 1.2), cam.position.z);
    dome.position.copy(cam.position);
    R.info.reset();              // 그리기 횟수를 한 장면 단위로 센다(그림자, 반사, 후처리까지 더해서)
    draw();
  };
  W3.stats = function () { const i = R.info.render, m = R.info.memory || {}; return { calls: GPU ? i.drawCalls : i.calls, tris: i.triangles, geoms: m.geometries || 0, tex: m.textures || 0, dpr: W3.dpr, quality: Q.id, renderer: GPU ? W3.backend : 'webgl' }; };
  // 초당 장면 수를 재는 데 쓴다: 장면을 n번 그리고 한 장에 걸린 시간(ms)을 돌려준다
  // 그릴 때마다 그래픽 카드가 일을 마치기를 기다린다. WebGPU 는 기다리는 일이 약속(Promise)이라 결과도 약속으로 돌려준다.
  W3.bench = function (n) {
    if (GPU && W3.backend === 'webgpu') return (async () => {
      // 그림자와 빛은 장면 번호가 바뀔 때만 새로 고쳐진다. 재는 동안에도 실제 한 장면처럼 새로 고치게 번호를 넘긴다.
      const one = async () => { R._nodes.nodeFrame.update(); draw(); await R.backend.device.queue.onSubmittedWorkDone(); };
      for (let i = 0; i < 3; i++) await one();
      const t0 = performance.now(); for (let i = 0; i < n; i++) await one();
      const ms = (performance.now() - t0) / n; R.info.reset(); await one(); return ms;
    })();
    const gl = GPU ? R.backend.gl : R.getContext(), px = new Uint8Array(4), one = () => { if (GPU) R._nodes.nodeFrame.update(); draw(); gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px); };
    for (let i = 0; i < 3; i++) one();
    const t0 = performance.now(); for (let i = 0; i < n; i++) one();
    const ms = (performance.now() - t0) / n; R.info.reset(); one();     // 숫자 판에는 마지막 한 장면만 남긴다
    return ms;
  };
})();
