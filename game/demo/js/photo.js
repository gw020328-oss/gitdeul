/* 깃들 데모: 관찰 사진 (12월 2일, GD-40 2단계)
   걷는 화면에서 V 로 사진기를 든다. 누르거나 Space 로 찍고, 휠이나 1, 2, 3 으로 가진 렌즈를 바꾼다.
   찍으면 별을 매긴다. 별은 셋이고 하나씩 따로 붙는다(거리, 구도, 몸짓). 숫자는 config.js 의 photo 에 있다.
   종마다 들름, 머묾, 깃듦의 장면 칸이 하나씩 있고, 가장 잘 찍은 한 장이 도감 표지가 된다.
   사진은 모델 판단, 편안함, 단계, 도감 기록을 바꾸지 않는다. 돈은 렌즈를 살 때만 나간다.
   저장: 별과 장면은 게임 저장(GD.S.photo)에, 그림은 따로(저장 키 + '_photos') 둔다. 그림 저장이 한도에 걸려도 게임은 그대로 돈다. */
(function () {
  const CFG = GD.CFG, PC = CFG.photo, U = GD.util, SIM = GD.sim, W3 = GD.w3, A = GD.actors;
  const PH = GD.photo = { want: false, cool: 0, last: null };
  const S = () => GD.S;
  const IMG_KEY = CFG.saveKey + '_photos';
  const P = () => { const s = S(); if (!s.photo || !s.photo.alb) s.photo = { lens: ['base'], use: 'base', n: 0, alb: {} }; return s.photo; };

  /* ---------- 렌즈 ---------- */
  PH.lens = id => PC.lenses.find(l => l.id === id) || PC.lenses[0];
  PH.has = id => P().lens.indexOf(id) >= 0;
  PH.cur = () => { const p = P(); return PH.lens(PH.has(p.use) ? p.use : 'base'); };
  PH.fov = () => 2 * Math.atan(Math.tan(26 * Math.PI / 180) / PH.cur().zoom) * 180 / Math.PI;     // 걷는 화면의 시야 52도에서
  PH.owned = () => PC.lenses.filter(l => PH.has(l.id));
  PH.use = function (id) { if (!PH.has(id)) return false; P().use = id; GD.state.save(); GD.emit('lens', id); return true; };
  PH.cycle = function (dir) { const o = PH.owned(), i = o.indexOf(PH.cur()); if (o.length < 2) return; PH.use(o[(i + dir + o.length) % o.length].id); };
  PH.buy = function (id) {
    const l = PH.lens(id), s = S();
    if (PH.has(id)) return { ok: false };
    if (s.money < l.cost) return { ok: false, msg: '돈이 모자라요', sub: l.name + '는 ' + l.cost + '이에요.' };
    s.money -= l.cost; P().lens.push(id); P().use = id; GD.state.saveNow(); GD.emit('lens', id); GD.emit('ui');
    return { ok: true, msg: U.josa(l.name, '을/를') + ' 샀어요 · 돈 -' + l.cost, sub: '더 멀리서도 크게 담겨요.' };
  };

  /* ---------- 그림 저장 ----------
     그림은 작은 WebP(못 만들면 JPEG) 글(data URL)이다. 종마다 많아야 넷(장면 셋, 장면 없는 가장 좋은 한 장)만 남긴다. */
  let IMG = null, full = false;
  function imgs() { if (IMG) return IMG; IMG = {}; try { const raw = localStorage.getItem(IMG_KEY); if (raw) IMG = JSON.parse(raw) || {}; } catch (e) { IMG = {}; } return IMG; }
  let saveT = 0;
  function saveImgs() {
    clearTimeout(saveT);
    saveT = setTimeout(() => {
      // 사진첩에서 쓰지 않는 그림은 지운다
      const used = {}, alb = P().alb; for (const sp in alb) for (const k in alb[sp]) used[alb[sp][k].id] = 1;
      (P().today && P().today.list || []).forEach(r => { used[r.id] = 1; });                  // 오늘 찍은 사진(집의 벽에 걸 후보)
      ((S().house && S().house.wall) || []).forEach(r => { if (r) used[r.id] = 1; });          // 집의 벽에 건 사진
      for (const id in IMG) if (!used[id]) delete IMG[id];
      const raw = JSON.stringify(IMG);
      let ok = raw.length <= PC.storeMax;
      if (ok) { try { localStorage.setItem(IMG_KEY, raw); } catch (e) { ok = false; } }
      if (ok) full = false; else tellFull();
    }, 300);
  }
  function tellFull() { if (!full) GD.emit('toast', { msg: '사진을 저장할 자리가 모자라요', sub: '게임은 그대로 저장돼요. 새 사진은 창을 닫으면 사라져요.' }); full = true; }
  // 게임 저장이 자리가 모자라 실패하면 state.js 가 부른다. 사진 그림을 저장소에서 비워 게임 저장에 자리를 내준다(이번 창에서는 그대로 보인다)
  PH.free = function () { imgs(); try { if (localStorage.getItem(IMG_KEY) === null) return false; localStorage.removeItem(IMG_KEY); } catch (e) { return false; } tellFull(); return true; };
  PH.img = id => imgs()[id] || null;
  PH.forget = () => { IMG = null; full = false; };

  /* ---------- 장면 ----------
     종마다 [들름, 머묾, 깃듦] 의 장면. config.js 의 scenes 에 없는 종은 움직임의 갈래로 정한다. */
  const NAME = { scan: '고개 들기', feed: '먹이 찾기', stroll: '느긋하게 걷기', rest: '쉬기', any: '모습', perch: '앉아 있기' };
  function byMove(sp) {
    const mv = A.MOVE[sp.id] || A.KIND_MOVE[sp.kind] || 'ground', n = A.COUNT[sp.id] || A.COUNT[sp.kind] || [1, 1, 2];
    const grp = (k, nm) => n[k] >= 2 ? { t: 'group', n: n[k], name: nm || (n[k] === 2 ? '함께' : '무리') } : { t: 'rest', name: '쉬기' };
    if (sp.kind === 'plant') return [{ t: 'grow', k: 1, name: '싹' }, { t: 'grow', k: 2, name: '자람' }, { t: 'grow', k: 3, name: '군락' }];
    if (mv === 'swim') return [{ t: 'any', name: '헤엄' }, { t: 'group', n: n[1], name: '떼' }, { t: 'group', n: n[2], name: '큰 떼' }];
    if (mv === 'perch' || mv === 'lounger') return [{ t: 'any', name: mv === 'perch' ? NAME.perch : NAME.any }, { t: 'rest', name: '쉬기' }, grp(2, n[2] === 2 ? '함께' : '가족')];
    if (mv === 'floater') return [{ t: 'scan', name: NAME.scan }, { t: 'feed', name: NAME.feed }, grp(2)];
    if (mv === 'walker') return [{ t: 'scan', name: NAME.scan }, { t: 'stroll', name: NAME.stroll }, grp(2)];
    return [{ t: 'scan', name: NAME.scan }, { t: 'rest', name: '쉬기' }, grp(2)];
  }
  PH.scenes = spId => (PC.scenes[spId] || byMove(GD.SP[spId])).map((o, i) => Object.assign({ stage: i + 1 }, o));
  // 이 이웃이 지금 그 장면을 보이는가. 머묾이나 깃듦의 장면은 그 단계에 다다른 이웃만 한다(actors.js 의 gate). 아래 judge 도 단계를 한 번 더 본다
  function shows(a, sc, inFrame) {
    switch (sc.t) {
      case 'scan': return a.state === 'scan';
      case 'feed': return a.meshy ? a.wf * (1 - a.wa) > .75 : a.mode === 'feed';
      case 'stroll': return a.state === 'stroll' && (a.meshy ? a.walk > .3 : a.mode === 'move');
      case 'rest': return a.mode === 'rest';
      case 'dance': return a.state === 'dance';
      case 'perch': return a.move === 'hover' ? a.stage === 1 : a.perchY !== undefined || a.mode === 'idle';
      case 'hover': return a.move === 'hover' && a.stage >= 2 && a.alt > .5;
      case 'dive': return a.move === 'hover' && a.stage === 3 && (a.dive || 0) % 14 > 12;
      case 'group': return inFrame >= sc.n;
      case 'grow': return a.stage === sc.k;
      default: return true;
    }
  }

  /* ---------- 사진 틀 ----------
     화면 가운데의 3:2 틀. style.css 의 #vf .fr 와 같은 셈이다. */
  PH.frame = function () {
    const w = innerWidth, h = innerHeight; let fh = h * PC.frameH, fw = fh * 1.5; if (fw > w * PC.frameH) { fw = w * PC.frameH; fh = fw / 1.5; }
    return { x: (w - fw) / 2, y: (h - fh) / 2, w: fw, h: fh };
  };

  /* ---------- 찍기 ---------- */
  PH.shoot = function () { if (PH.cool > 0 || !GD.walk.cam || GD.walk.camK < .8 || GD.ui.modalOpen()) return false; PH.want = true; PH.cool = PC.cool; return true; };
  PH.update = function (dt) { if (PH.cool > 0) PH.cool -= dt; };

  const box = new THREE.Box3(), v = new THREE.Vector3(), ray = new THREE.Raycaster();
  // 이웃 하나가 화면에서 차지하는 네모(화소). 카메라 뒤에 있으면 null
  function rectOf(a, cam, W, H) {
    box.makeEmpty(); box.expandByObject(a.obj, !!a.meshy);       // 그림에서 만든 모형은 지금 자세 그대로 잰다
    if (box.isEmpty()) return null;
    let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    for (let i = 0; i < 8; i++) {
      v.set(i & 1 ? box.max.x : box.min.x, i & 2 ? box.max.y : box.min.y, i & 4 ? box.max.z : box.min.z);
      const c = v.clone().applyMatrix4(cam.matrixWorldInverse); if (c.z > -.02) return null;
      v.project(cam); const px = (v.x + 1) / 2 * W, py = (1 - v.y) / 2 * H;
      x0 = Math.min(x0, px); x1 = Math.max(x1, px); y0 = Math.min(y0, py); y1 = Math.max(y1, py);
    }
    return { x0, y0, x1, y1, cx: (x0 + x1) / 2, cy: (y0 + y1) / 2, mid: box.getCenter(new THREE.Vector3()) };
  }
  // 땅이나 건물에 가렸는가(풀과 물은 가리지 않는 것으로 본다)
  function hidden(cam, p) {
    const d = p.clone().sub(cam.position), l = d.length(); ray.set(cam.position, d.normalize()); ray.far = l - .05;
    const objs = [W3.OBJ]; W3.LAND.children.forEach(o => { if (o.isMesh && !o.isInstancedMesh && o.renderOrder !== 2) objs.push(o); });
    return ray.intersectObjects(objs, true).some(h => h.object.visible !== false);
  }
  // 이웃이 보는 쪽(땅 위의 방향). 그림에서 만든 모형은 +X, 간단한 모형은 +Z 가 앞이다(actors.js 의 faceYaw)
  const fwd = a => a.meshy ? [Math.cos(a.yaw), -Math.sin(a.yaw)] : [Math.sin(a.yaw), Math.cos(a.yaw)];

  function judge() {
    const cam = W3.cam, W = innerWidth, H = innerHeight, F = PH.frame(), s = S();
    cam.updateMatrixWorld(); cam.matrixWorldInverse.copy(cam.matrixWorld).invert();
    const inF = r => r.cx > F.x && r.cx < F.x + F.w && r.cy > F.y && r.cy < F.y + F.h;
    const cand = [];
    for (const a of A.list) {
      if (a.gone || a.guest || a.intruder || !a.obj || !a.obj.visible || !GD.SP[a.sp]) continue;
      const r = rectOf(a, cam, W, H); if (!r || !inF(r)) continue;
      if (hidden(cam, r.mid)) continue;
      const size = Math.max((r.y1 - r.y0) / F.h, (r.x1 - r.x0) / F.w), off = Math.hypot((r.cx - (F.x + F.w / 2)) / (F.w / 2), (r.cy - (F.y + F.h / 2)) / (F.h / 2));
      cand.push({ a, r, size, off, score: size * (1 - .5 * Math.min(1, off)) });
    }
    if (!cand.length) return { none: true };
    cand.sort((p, q) => q.score - p.score);
    const main = cand[0], a = main.a, sp = GD.SP[a.sp], mates = cand.filter(c => c.a.sp === a.sp), stage = SIM.stage(a.sp);
    // 놀라서 날아가는 중이면 사진을 망친다
    if (a.state === 'fly' && !a.leaving) return { sp: a.sp, ruined: true, tip: '놀라 날아가 버렸어요' };
    if (a.state === 'away') return { sp: a.sp, ruined: true, tip: '놀라 물러나는 뒷모습이에요' };
    const aware = a.state === 'alert';                                   // 나를 알아채고 경계한다
    // 몸짓: 높은 단계의 장면부터 본다
    let scene = null; const scs = PH.scenes(a.sp);
    if (!aware) for (let i = scs.length - 1; i >= 0; i--) { const sc = scs[i]; if (sc.stage > Math.max(1, stage)) continue; if (sc.t === 'group' ? mates.length >= sc.n : shows(a, sc, mates.length)) { scene = sc; break; } }
    // 무리 장면이면 무리 전체로 거리와 구도를 본다
    const set = scene && scene.t === 'group' ? mates : [main];
    const R = set.reduce((o, c) => ({ x0: Math.min(o.x0, c.r.x0), y0: Math.min(o.y0, c.r.y0), x1: Math.max(o.x1, c.r.x1), y1: Math.max(o.y1, c.r.y1) }), { x0: 1e9, y0: 1e9, x1: -1e9, y1: -1e9 });
    const fill = Math.max((R.y1 - R.y0) / F.h, (R.x1 - R.x0) / F.w), m = PC.edge * F.h;
    const inside = R.x0 > F.x + m && R.x1 < F.x + F.w - m && R.y0 > F.y + m && R.y1 < F.y + F.h - m;
    const f = fwd(a), tx = cam.position.x - a.x, tz = cam.position.z - a.z, tl = Math.hypot(tx, tz) || 1, face = (f[0] * tx + f[1] * tz) / tl;
    const backTurned = (sp.kind === 'bird' || sp.kind === 'mammal') && a.move !== 'hover' && a.state !== 'fly' && a.state !== 'land' && face < PC.back;
    const star = { dist: fill >= PC.fill[0] && fill <= PC.fill[1], comp: inside && !backTurned, pose: !!scene };
    const st = (star.dist ? 1 : 0) + (star.comp ? 1 : 0) + (star.pose ? 1 : 0);
    let tip = '';
    if (aware) tip = '나를 보고 있어요. 조금 물러나요';
    else if (!star.dist) tip = fill < PC.fill[0] ? (PH.cur().zoom < 2 && !PH.has('tele') ? '멀어요. 망원 렌즈가 있으면 크게 담겨요' : '조금 더 크게 담아 봐요') : '너무 꽉 찼어요';
    else if (!star.comp) tip = backTurned ? '뒷모습이에요' : '몸이 틀에 잘렸어요';
    else if (!star.pose) tip = '몸짓을 기다려 봐요';
    // 같은 별 안에서 견줄 점수: 알맞은 크기(틀의 절반쯤)와 가운데에 가까울수록
    const q = st + .3 * (1 - Math.min(1, Math.abs(fill - .55) / .55)) + .2 * (1 - Math.min(1, main.off)) + (scene ? scene.stage * .05 : 0);
    return { sp: a.sp, scene, st, star, tip, q, aware, fill };
  }

  // 방금 그린 화면에서 사진 틀 안을 잘라 그림으로 만든다. 그린 바로 뒤(같은 차례)에 불러야 한다
  function grab(w, h, q) {
    const cv = W3.canvas, F = PH.frame(), kx = cv.width / innerWidth, ky = cv.height / innerHeight;
    const c = document.createElement('canvas'); c.width = w; c.height = h;
    const g = c.getContext('2d'); g.imageSmoothingQuality = 'high';
    g.drawImage(cv, F.x * kx, F.y * ky, F.w * kx, F.h * ky, 0, 0, w, h);
    const webp = c.toDataURL('image/webp', q);       // WebP 를 못 만드는 브라우저는 PNG 를 돌려준다. 그때는 JPEG 로
    return webp.indexOf('data:image/webp') === 0 ? webp : c.toDataURL('image/jpeg', q);
  }

  // 사진첩에 넣는다. 칸: 1~3 은 단계의 장면, 0 은 장면이 없는 사진. 같은 칸이면 별이 많거나 점수가 높은 것이 남는다
  const better = (n, o) => !o || n.st > o.st || (n.st === o.st && n.q > o.q);
  PH.cover = function (spId) {
    const al = P().alb[spId]; if (!al) return null; let best = null;
    for (const k in al) if (better(al[k], best)) best = al[k];
    return best;
  };
  function keep(res, small) {
    const p = P(), s = S(), al = p.alb[res.sp] = p.alb[res.sp] || {}, slot = res.scene ? res.scene.stage : 0;
    const coverBefore = PH.cover(res.sp);
    const rec = { id: 'p' + (++p.n), st: res.st, q: +res.q.toFixed(3), sc: slot, y: s.year, d: s.day, ph: SIM.phase().id, lens: PH.cur().id };
    if (!better(rec, al[slot])) return null;
    // 장면 없는 사진은 모든 장면 사진보다 나을 때만 남긴다(그때는 그것이 표지다)
    if (!slot && [1, 2, 3].some(k => al[k] && !better(rec, al[k]))) return null;
    al[slot] = rec; imgs()[rec.id] = small;
    if (slot && al[0] && !better(al[0], rec)) delete al[0];
    saveImgs(); GD.state.save();
    const cov = PH.cover(res.sp);
    return { slot, rec, first: !coverBefore, cover: cov && cov.id === rec.id && !!coverBefore };
  }

  /* 오늘 찍은 사진: 집의 벽에 걸 후보(room.js). 별이 하나라도 붙은 사진 가운데 좋은 것 몇 장(CFG.house.today)을 그날만 남긴다.
     사진첩에 들어간 사진은 같은 그림을 쓰고, 들어가지 못한 사진만 그림을 하나 더 둔다. 크기는 사진첩 그림과 같다(216 x 144). */
  function today() { const p = P(), s = S(); if (!p.today || p.today.y !== s.year || p.today.d !== s.day) p.today = { y: s.year, d: s.day, list: [] }; return p.today; }
  PH.today = () => today().list.filter(r => imgs()[r.id]);
  function keepToday(res, small, kept) {
    const T = today(), n = (GD.CFG.house && GD.CFG.house.today) || 6;
    const id = kept && kept.id || 'p' + (++P().n);
    const rec = { id, sp: res.sp, sc: res.scene ? res.scene.stage : 0, st: res.st, q: +res.q.toFixed(3), ph: SIM.phase().id };
    T.list.push(rec); if (!kept) imgs()[id] = small;
    T.list.sort((a, b) => b.st - a.st || b.q - a.q); T.list.length = Math.min(T.list.length, n);
    saveImgs(); GD.state.save();
  }

  // main.js 가 그린 바로 뒤에 부른다
  PH.afterRender = function () {
    if (!PH.want) return; PH.want = false;
    const res = judge();
    const out = Object.assign({ big: null }, res);
    if (!res.none) out.big = grab(PC.big[0], PC.big[1], .82);
    if (!res.none && !res.ruined && res.st > 0) { const small = grab(PC.thumb[0], PC.thumb[1], PC.jpegQ); out.kept = keep(res, small); keepToday(res, small, out.kept && out.kept.rec); }
    PH.last = out; GD.emit('photo', out);
    if (GD.audio && GD.audio.shutter) GD.audio.shutter();
  };

  /* ---------- 사진첩에 보일 것 ---------- */
  PH.count = function () { let n = 0; const al = P().alb; for (const sp in al) for (const k of [1, 2, 3]) if (al[sp][k]) n++; return n; };
  PH.total = () => GD.ALLSP.length * 3;
  GD.on('morning', () => { PH.want = false; if (P().today) { today(); saveImgs(); } });     // 어제의 후보는 벽에 걸지 않았으면 지운다
})();
