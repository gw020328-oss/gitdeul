/* 깃들: 겨울 들녘의 학생 모델을 데모에 잇는 초안
   - 서버 없이 브라우저에서 돈다. 학생 모델은 student_field.js(전역 GD_FIELD_MODEL)에 들어 있다
   - demo/js/rules.js 다음에 이 파일을 읽으면, 들녘 7종의 score, stayScore, unknown, why, parts, hint 만 모델로 바뀐다
   - 다른 구역과 다른 종은 지금의 임시 규칙 그대로다
   - 모델이 보지 못하는 것(물꼬, 볏짚 팔기, 푯말, 가림막, 불청객)은 문헌 규칙과 게임 규칙으로 남는다
   데모에 넣는 일은 총괄이 차례를 정해 따로 한다. 이 파일은 model/ 안의 초안이다. */
(function (root) {
  const M = root.GD_FIELD_MODEL; if (!M) return;
  const GD = root.GD || {}; const FM = {};
  const cl = v => Math.max(0, Math.min(1, v));
  const LAND = M.land, NL = LAND.length, li = {}; LAND.forEach((k, i) => { li[k] = i; });

  /* ---------- 칸 개수 -> 모델 입력 ---------- */
  // n: GD.rules.counts 가 내는 칸 종류별 개수. 모델이 모르는 칸(정한 짝이 없는 칸)은 세지 않는다
  FM.shares = function (n) {
    const s = new Array(NL).fill(0); let tot = 0;
    for (const t in M.tile2land) { const c = n[t] || 0; if (c > 0) { s[li[M.tile2land[t]]] += c; tot += c; } }
    return tot > 0 ? s.map(v => v / tot) : s;
  };
  // 판이 실제 땅의 어디까지인가. 규원이 landscape 로 정함 (11월 30일). core 는 견줘 보려고 남겨 둠
  //  core:      판 = 반지름 1km. 둘레 5km는 들녘 지점의 가운데 모습(게임 규칙)이고 판은 그 가운데 1/25
  //  landscape: 판을 둘레 5km까지 줄여 그린 것으로 본다. 두 창 모두 판의 비율
  FM.mode = M.boardMode || 'core';
  FM.features = function (n) {
    const sh = FM.shares(n), x = [];
    for (const w of M.windows) {
      if (w === '1' || FM.mode === 'landscape') x.push(...sh);
      else x.push(...M.background5.map((b, i) => b * (1 - M.tileShare['5'] * 37) + sh[i] * M.tileShare['5'] * 37));
    }
    return x.concat(M.stdEffort);   // 1월 중순, 보통 목록
  };

  /* ---------- 나무 따라가기 ---------- */
  function runTrees(mod, x) {
    let s = mod.base;
    for (const tr of mod.trees) { let i = 0, d = tr[0]; while (d.length > 1) { i = x[d[0]] <= d[1] ? d[2] : d[3]; d = tr[i]; } s += d[0]; }   // 잎은 [값]
    return s;
  }
  FM.logit = (id, x) => runTrees(M.species[id].model, x);
  FM.foldLogits = (id, x) => M.species[id].folds.map(m => runTrees(m, x));
  // 점수: 실제 지점들 사이의 순위에 맞춰 늘인다. 하위 50%가 0.4 아래(낮음), 상위 10%가 0.7 위(높음)
  // 게임의 단계 문턱(config.js 의 levelCut 0.4, 0.7)을 그대로 쓰게 하려는 것이다
  function rankScore(id, z) {
    const c = M.species[id].cuts, a = [0, 0.4, 0.7, 1];
    if (z <= c[0]) return 0;
    for (let k = 0; k < 3; k++) if (z <= c[k + 1]) return a[k] + (a[k + 1] - a[k]) * (z - c[k]) / (c[k + 1] - c[k]);
    return 1;
  }
  FM.has = id => !!M.species[id];
  // 두루미는 "모델과 문헌"(규원이 정함). 모델이 들녘 안에서 두루미를 가르지 못해서 잠자리 규칙을 곱한다
  // 방향(문헌 규칙): 두루미는 얕은 여울과 물가를 잠자리로 쓴다. 문화재청 고시 제2022-53호(2022.5.12)
  //   「연천 임진강 두루미류 도래지」 천연기념물 지정: 자갈과 여울, 주변 농경지를 휴식지, 잠자리, 먹이터로 이용
  //   유승화 외 2011, 한국환경생태학회지 25(4): 철원에서 두루미 취식 밀도는 잠자리에서 멀수록 줄었다
  // 크기(게임 규칙): 잠잘 물이 없으면 0.6배, 넉넉하면(습지 2칸, 물 4칸, 물꼬 2개 어치) 그대로. 0.6과 칸 수는 문헌에서 온 숫자가 아니다
  //   물꼬(물 댄 논)를 잠자리로 세는 것도 게임 규칙이다. 문헌에서 무논은 먹이터로 나온다
  FM.roost = n => Math.min(1, ((n['@watergate'] || 0) + (n.marsh || 0) + 0.5 * (n.reedbed || 0) + 0.5 * (n.water || 0)) / 2);
  FM.literature = (id, n) => id === 'crane' ? 0.6 + 0.4 * FM.roost(n) : 1;
  FM.modelScore = (id, n) => rankScore(id, FM.logit(id, FM.features(n)));
  FM.score = (id, n) => FM.modelScore(id, n) * FM.literature(id, n);
  FM.basisOf = id => id === 'crane' ? { come: '모델과 문헌 규칙', stay: '모델과 문헌 규칙', note: '잠자리가 필요하다는 방향은 문헌, 0.6배라는 크기와 물꼬를 잠자리로 세는 것은 게임 규칙' } : { come: '모델', stay: '모델과 문헌 규칙' };

  /* ---------- 아직 모름 ---------- */
  // 판의 땅 비율이 학습 지점들과 얼마나 먼가 (Meyer와 Pebesma 2021). 문턱은 지역을 가린 교차검증에서 정했다
  // 종마다 따로 잰다 (12월 1일). 그 종의 학생에게 중요한 땅에 무게를 둔 거리를 문턱으로 나눈 값 r
  //  r <= 1 기록 범위 안, 1 < r <= H 덜 확실(단계는 보여 주고 약하게 말함), r > H 아직 모름
  //  근거: 가린 지역에서 r 1~2 구간의 점수가 크게 떨어짐 (model/results/aoa_species.json)
  const A = M.aoaSp; FM.H = A.hard;
  function distW(ref, mu, sd, e, sh) {
    const z = LAND.map((k, j) => (sh[j] - mu[j]) / sd[j] * e.w[j]); let best = Infinity;
    for (const r of ref) { let d = 0; for (let j = 0; j < z.length; j++) { const q = z[j] - r[j] * e.w[j]; d += q * q; } if (d < best) best = d; }
    return Math.sqrt(best) / e.dbar / e.T;
  }
  FM.ratio = function (id, n) {
    const sh = FM.shares(n), e = A.species[id]; let r = distW(A.ref1, A.mu1, A.sd1, e['1'], sh);
    if (FM.mode === 'landscape') r = Math.max(r, distW(A.ref5, A.mu5, A.sd5, e['5'], sh));
    return r;
  };
  FM.unknownSp = (id, n) => FM.ratio(id, n) > FM.H;
  FM.uncertainSp = (id, n) => { const r = FM.ratio(id, n); return r > 1 && r <= FM.H; };
  // 판 전체: 가장 먼 종의 r. 모든 종이 모름일 때만 판 전체를 모름으로 본다
  FM.dissimilarity = n => Math.max(...Object.keys(M.species).map(id => FM.ratio(id, n)));
  FM.unknown = n => Object.keys(M.species).every(id => FM.unknownSp(id, n));

  /* ---------- 머묾 ---------- */
  // 점검 문서(11월 22일)와 이번 다시 잰 결과: 따로 만든 머무는가 모델은 어려운 발길에서 통하지 않았다.
  // 그래서 오는가 점수를 쓰고, 돌봄은 문헌 규칙, 불청객은 게임 규칙으로 곱한다 (지금 rules.js 의 틀과 같다)
  // 물꼬(물 댄 논)는 자료에 없다. 두루미, 황새, 기러기가 겨울 무논을 잠자리와 먹이터로 쓴다는 문헌 규칙으로 더한다
  const WET_ROOST = { crane: 1, stork: 1, beangoose: 1, wfgoose: 0.5 };
  FM.stayScore = function (id, n, care) {
    const wg = Math.min(2, n['@watergate'] || 0) * 0.05 * (WET_ROOST[id] || 0);
    const sold = n.soldable ? n.sold / n.soldable : 0, food = (id === 'crane' || id === 'beangoose' || id === 'wfgoose') ? 1 - 0.3 * sold : 1;
    return cl(FM.score(id, n) * food * (.74 + .26 * care.ratio) * (n.intruder ? .8 : 1) + wg);
  };

  /* ---------- 설명: 무엇을 몇 칸 바꾸면 단계가 오르는가 ---------- */
  const PAINT = ['paddy', 'marsh', 'water', 'reedbed', 'grass', 'wood'];       // 칸 바꾸기에 나오는 들녘 칸
  const level = s => s >= 0.7 ? 2 : s >= 0.4 ? 1 : 0;
  function likes(id, t) { const d = M.species[id].dirs[M.tile2land[t]]; return d > 0; }
  // T 칸을 k개 늘린다. 빼는 칸은 풀밭부터, 그다음 이 이웃이 바라지 않는 칸 가운데 많은 것부터
  function addTiles(id, n, T, k) {
    const m = Object.assign({}, n); m[T] = (m[T] || 0) + k; let left = k;
    const order = ['grass'].concat(PAINT.filter(d => d !== 'grass').sort((a, b) => (m[b] || 0) - (m[a] || 0)));
    for (const D of order) { if (D === T || likes(id, D) || M.tile2land[D] === M.tile2land[T]) continue; const t = Math.min(left, m[D] || 0); m[D] -= t; left -= t; if (!left) break; }
    return left ? null : m;
  }
  function removeTiles(n, T, k) { if ((n[T] || 0) < k) return null; const m = Object.assign({}, n); m[T] -= k; m.grass = (m.grass || 0) + k; return m; }
  // 늘리라고 권할 칸: 바탕 칸(풀밭)은 그것을 바라는 이웃(마른 들이 늘수록 좋은 종)에게만. 다른 이웃에게 풀밭을 늘리라는 말은 사실 다른 칸을 줄이라는 말이라 줄이기 쪽에서 다룬다
  const addTargets = id => PAINT.filter(t => t !== 'grass' || likes(id, t));
  // 귀띔은 문헌 방향이 있는 땅만 권한다 (12월 8일, hintRule "literature"). 늘리라는 말은 늘수록 좋은 땅, 줄이라는 말은 늘수록 나쁜 땅만
  //  판단(점수)은 그대로이고 말만 가린다. 문헌 방향이 없는 땅의 효과는 모델이 배운 것이라 화면에서 권하지 않는다
  const litOnly = () => M.hintRule === 'literature' || FM.litOnly === true;
  const dirOf = (id, t) => M.species[id].dirs[M.tile2land[t]] || 0;
  const okAdd = (id, t) => !litOnly() || dirOf(id, t) > 0;
  const okRm = (id, t) => !litOnly() || dirOf(id, t) < 0;
  // 가장 적게 바꿔 단계가 오르는 길. 판이 기록 범위 밖으로 나가는 길은 고르지 않는다
  FM.hint = function (id, n) {
    const L = level(FM.score(id, n)); if (L === 2) return null; let best = null;
    const tries = [];
    for (const T of addTargets(id).filter(t => okAdd(id, t))) for (let k = 1; k <= 10; k++) tries.push({ T, k, m: () => addTiles(id, n, T, k) });
    for (const T of ['greenhouse', 'wood'].filter(t => okRm(id, t))) for (let k = 1; k <= Math.min(10, n[T] || 0); k++) tries.push({ T, k, less: true, m: () => removeTiles(n, T, k) });
    for (const t of tries) {
      if (best && t.k >= best.k) continue;
      const m = t.m(); if (!m) continue;
      if (level(FM.score(id, m)) > L && !FM.unknownSp(id, m) && !FM.uncertainSp(id, m)) best = { T: t.T, k: t.k, L, less: !!t.less, m };   // 권하는 판은 그 종의 기록 범위 안
    }
    if (!best) return null;
    // 흔들리지 않는가: 지역 하나씩 뺀 학생 다섯 가운데 넷 이상이 같은 바꾸기로 점수가 오른다고 볼 때만 보여 준다
    // 문헌 규칙(두루미의 잠자리)도 같이 곱해서 견준다. 규칙만으로 오르는 바꾸기도 모델 다섯이 내려간다고 보지 않으면 동의로 센다
    const x0 = FM.features(n), x1 = FM.features(best.m), f0 = FM.foldLogits(id, x0), f1 = FM.foldLogits(id, x1), l0 = FM.literature(id, n), l1 = FM.literature(id, best.m);
    best.agree = f0.filter((v, i) => rankScore(id, f1[i]) * l1 > rankScore(id, v) * l0).length; best.stable = best.agree >= 4;
    return best;
  };
  const GAIN = 0.2;   // 두 칸을 바꿨을 때 로짓이 이만큼은 올라야 말한다 (게임 규칙)
  // 두 칸을 더했을 때 가장 많이 오르는 칸 (모자란 것), 두 칸을 뺐을 때 가장 많이 오르는 칸 (많아 꺼리는 것)
  FM.lackAndExcess = function (id, n) {
    const x0 = FM.logit(id, FM.features(n)); let lack = null, excess = null;
    if (id === 'crane' && FM.roost(n) < 1) { const mm = addTiles(id, n, 'marsh', 1); return { lack: { T: mm && !FM.unknownSp(id, mm) && !FM.uncertainSp(id, mm) ? 'marsh' : 'water', g: 1 }, excess: null }; }   // 잠잘 물가가 모자라면 그것부터 (문헌 규칙). 습지를 더하면 범위 밖이면 물
    // 판을 기록 범위 밖으로 내보내는 칸은 권하지 않는다
    for (const T of addTargets(id).filter(t => okAdd(id, t))) { const m = addTiles(id, n, T, 2); if (!m || FM.unknownSp(id, m)) continue; const g = FM.logit(id, FM.features(m)) - x0; if (g > GAIN && (!lack || g > lack.g)) lack = { T, g }; }
    for (const T of ['greenhouse', 'wood', 'grass', 'paddy', 'water', 'marsh', 'reedbed'].filter(t => okRm(id, t))) { const m = removeTiles(n, T, 2); if (!m) continue; const g = FM.logit(id, FM.features(m)) - x0; if (g > GAIN && (!excess || g > excess.g)) excess = { T, g }; }
    return { lack, excess };
  };
  // 다른 이웃이 내려가는가 (conflict 귀띔)
  FM.conflict = function (id, h, ids) {
    for (const o of ids) { if (o === id || !FM.has(o)) continue; if (level(FM.score(o, h.m)) < level(FM.score(o, h.n0))) return o; }
    return null;
  };

  /* ---------- 창구 모양 (준형의 가짜 판단 창구와 같게. 서버 쪽은 model/serve/judge.py) ---------- */
  // 입력 { counts: {P 논, Q 물 댄 논, M 습지, W 물, R 갈대밭, F 숲, G 풀밭, V 집터, H 비닐하우스, S 볏짚 판 논}, signs: 푯말 수 }
  const CODE2TILE = { P: 'paddy', Q: 'paddy', S: 'paddy', M: 'marsh', W: 'water', R: 'reedbed', F: 'wood', G: 'grass', V: 'house', H: 'greenhouse' };
  const TNAME = { paddy: '논', marsh: '습지', water: '물', reedbed: '갈대밭', grass: '풀밭', wood: '숲', house: '집터', greenhouse: '비닐하우스' };
  const LVN = ['낮음', '보통', '높음'];
  const josa = (w, pair) => { const c = w.charCodeAt(w.length - 1) - 0xac00, has = c >= 0 && c <= 11171 && c % 28 > 0, [a, b] = pair.split('/'); return w + (has ? a : b); };
  FM.toCounts = function (inp) {
    const c = inp.counts || {}, n = {}; for (const t in TNAME) n[t] = 0;
    for (const k in c) if (CODE2TILE[k]) n[CODE2TILE[k]] += +c[k];
    n['@watergate'] = +(c.Q || 0); n.sold = +(c.S || 0); n.soldable = (+(c.P || 0)) + (+(c.Q || 0)) + (+(c.S || 0));
    n['@sign'] = +(inp.signs || 0); n.intruder = inp.intruder ? 1 : 0; n.cells = 0; for (const t in TNAME) n.cells += n[t]; return n;
  };
  /* 게임의 들녘 상태(GD.S.z.field) -> 창구에 보내는 요청. toCounts 의 반대이고, 바꾸는 법은 docs/주고받는_값.md 의 "보내는 값" 표다
     논은 물꼬가 있으면 Q(볏짚을 팔았어도 Q), 물꼬 없이 볏짚을 팔았으면 S, 둘 다 없으면 P. 집, 길, 정자는 모두 V. signs 는 푯말이 놓인 칸 수 */
  const TILE2CODE = { paddy: 'P', marsh: 'M', water: 'W', reedbed: 'R', wood: 'F', grass: 'G', house: 'V', path: 'V', pavilion: 'V', greenhouse: 'H' };
  FM.toRequest = function (Z) {
    const tiles = (Z && Z.tiles) || {}, items = (Z && Z.items) || {}, sold = (Z && Z.sold) || {}, counts = {}; let signs = 0;
    for (const k in tiles) {
      const t = tiles[k], it = items[k]; let code = TILE2CODE[t]; if (!code) continue;
      if (t === 'paddy') code = (it && it.watergate) ? 'Q' : sold[k] ? 'S' : 'P';
      counts[code] = (counts[code] || 0) + 1; if (it && it.sign) signs++;
    }
    return { counts: counts, signs: signs };
  };
  function careOf(n) { let c = n['@sign'] > 0 ? 1 : 0; const left = n.soldable ? 1 - n.sold / n.soldable : 0; if (n.soldable >= 2 && left >= .7) c += 1; return { ratio: Math.min(1, c / 3) }; }
  function judgeText(id, n, unk) {
    const nm = M.species[id].name;
    if (unk || FM.unknownSp(id, n)) return '이런 땅은 관찰 기록에 거의 없어요. 그래서 예보는 짐작하지 않고 모른다고 말해요.';
    return judgeText0(id, n) + (FM.uncertainSp(id, n) ? UNC : '');
  }
  const UNC = ' 다만 이런 땅은 기록이 드물어 덜 확실해요.';
  FM.UNC = UNC;
  function judgeText0(id, n) {
    const nm = M.species[id].name;
    if (level(FM.score(id, n)) === 2) return josa(nm, '이/가') + ' 올 가능성이 높아요. 그래도 매번 오는 건 아니에요. 머물게 하려면 조용히 지켜보고 돌봄 아이템을 놓아 보세요.';
    const h = FM.hint(id, n);
    if (h && h.stable) return josa(TNAME[h.T], '을/를') + ' ' + h.k + (h.less ? '칸 줄이면 ' : '칸 더 두면 ') + josa(nm, '이/가') + " 올 가능성이 '" + LVN[h.L + 1] + "'으로 올라가요.";
    const { lack, excess } = FM.lackAndExcess(id, n); let r = josa(nm, '은/는') + ' 칸 몇 개로는 부족해요.';
    if (lack) r += ' ' + josa(TNAME[lack.T], '이/가') + ' 더 있으면 좋아요.'; if (excess) r += ' ' + josa(TNAME[excess.T], '이/가') + ' 많아 꺼려요.';
    return r;
  }
  FM.judge = function (inp) {
    const n = FM.toCounts(inp), d = FM.dissimilarity(n), unk = FM.unknown(n), out = { zone: 'field', mode: FM.mode, unknown: unk, distance: Math.round(d * 1000) / 1000, species: {} };
    const r3 = v => Math.round(v * 1000) / 1000;
    for (const id in M.species) {
      const c = FM.score(id, n), st = FM.stayScore(id, n, careOf(n));
      const r = FM.ratio(id, n);
      out.species[id] = { name: M.species[id].name, come: r3(c), comeLevel: LVN[level(c)], stay: r3(st), stayLevel: LVN[level(st)], unknown: r > FM.H, uncertain: r > 1 && r <= FM.H, distance: r3(r), text: judgeText(id, n, unk), basis: FM.basisOf(id) };
    }
    return out;
  };

  root.GD_FM = FM;

  /* ---------- rules.js 에 잇기 ---------- */
  // 들녘 7종만 바꾼다. 화면에 근거를 "모델"로 보여 주려면 FM.basis(id) 를 쓴다
  FM.install = function () {
    const RL = GD.rules, U = GD.util; if (!RL || FM.installed) return; FM.installed = true;
    const old = { score: RL.score, stayScore: RL.stayScore, unknown: RL.unknown, why: RL.why, parts: RL.parts, hint: RL.hint, hintText: RL.hintText };
    const isF = id => FM.has(id) && GD.SP[id] && GD.SP[id].zone === 'field';
    const nm = t => (GD.zone('field').tile[t] || { name: t }).name;
    RL.score = (id, n) => isF(id) ? FM.score(id, n) : old.score(id, n);
    RL.stayScore = (id, n, z) => isF(id) ? FM.stayScore(id, n, RL.care(z || 'field', n)) : old.stayScore(id, n, z);
    RL.unknown = (z, n) => z === 'field' ? FM.unknown(n) : old.unknown(z, n);
    RL.unknownSp = (id, n) => isF(id) ? FM.unknownSp(id, n) : false;
    RL.uncertainSp = (id, n) => isF(id) ? FM.uncertainSp(id, n) : false;
    const oldExplain = RL.explain;
    RL.explain = function (z, id, n) {
      if (!isF(id) || RL.unknown(z, n)) return oldExplain(z, id, n);
      if (FM.unknownSp(id, n)) return GD.SP[id].name + '에게는 이런 땅이 관찰 기록에 거의 없어요. 그래서 예보는 짐작하지 않고 모른다고 말해요.';
      return oldExplain(z, id, n) + (FM.uncertainSp(id, n) ? UNC : '');
    };
    RL.why = function (id, n) {
      if (!isF(id)) return old.why(id, n);
      const { lack, excess } = FM.lackAndExcess(id, n); let s = lack ? U.josa(nm(lack.T), '이/가') + ' 더 있으면 좋아요.' : '지금 땅에서 더 바랄 것이 뚜렷하지 않아요.';
      if (excess) s += ' ' + U.josa(nm(excess.T), '이/가') + ' 많아 꺼려요.';
      return s;
    };
    RL.parts = function (id, n) {
      if (!isF(id)) return old.parts(id, n);
      const want = PAINT.filter(t => likes(id, t)); return want.map(t => nm(t) + ' ' + (n[t] || 0) + '칸').join(', ') || '바라는 칸을 모델이 따로 꼽지 않았어요';
    };
    RL.hint = function (id, n, z) {
      if (!isF(id)) return old.hint(id, n, z);
      const h = FM.hint(id, n); if (!h) return null;
      if (!h.stable) return null;            // 모델끼리 답이 갈리면 숫자를 말하지 않는다. 이때 explain 은 "칸 몇 개로는 부족해요" 문장으로 간다
      h.n0 = n; return h;
    };
  };
  FM.basis = id => FM.has(id) ? 'model' : null;
  if (GD.rules) FM.install();
})(typeof window !== 'undefined' ? window : globalThis);
