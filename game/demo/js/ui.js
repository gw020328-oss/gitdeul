/* 깃들 데모: 화면의 글과 창
   알림(아침 소식), AI 패널, 칸과 아이템 고르기, 도감, 지도, 오늘의 결산, 설정.
   게임의 규칙은 여기에 없다. sim.js 가 알린 것을 받아 보여 주기만 한다. */
(function () {
  const CFG = GD.CFG, U = GD.util, H = GD.hex, V = GD.vis, RL = GD.rules, SIM = GD.sim, esc = U.esc;
  const UI = GD.ui = {};
  const $ = id => document.getElementById(id);
  const S = () => GD.S;
  const tag = (k) => '<span class="tag ' + ({ temp: 'temp', game: 'game', literature: 'lit', model: 'model' }[k]) + '">' + GD.BASIS[k] + '</span>';
  // 오는가 판단의 근거: 겨울 들녘 7종은 실제 모델(두루미는 모델과 문헌 규칙), 나머지는 아직 임시 규칙
  const FMon = () => !!(window.GD_FM && window.GD_FM.installed);
  const comeBasis = (spId) => FMon() && window.GD_FM.has(spId) && GD.SP[spId].zone === 'field' ? (spId === 'crane' ? tag('model') + tag('literature') : tag('model')) : tag('temp');
  const zoneBasis = (zid) => FMon() && zid === 'field' ? tag('model') : tag('temp');
  const ic = (name, cls) => '<svg class="ic' + (cls ? ' ' + cls : '') + '"><use href="#i-' + name + '"/></svg>';
  const ZICON = { field: 'snow', stream: 'drop', forest: 'leaf', coast: 'wave' };
  UI.ic = ic;
  /* 세 단계 표시: 들름 발자국, 머묾 둥지, 깃듦 깃털 도장. 오를수록 크고 진하다.
     기호 하나의 상태: 도감에 적었으면 done(채움), 다다랐지만 안 적었으면 due(점선), 아직이면 off(흐림).
     '지금 와 있음'은 단계와 다른 뜻이라 먹빛 눈 표시(hereMark, hereTag)로 따로 둔다. */
  const STK = ['', 'visit', 'stay', 'settle'], STI = ['', 'track', 'nest', 'feather'], STS = { done: '적었어요', due: '찾아가 바라보면 적혀요', off: '아직이에요' };
  const stg = (i, state, sm) => i ? '<span class="stg ' + STK[i] + ' ' + state + (sm ? ' sm' : '') + '" title="' + GD.STG[i] + ': ' + STS[state] + '">' + ic(STI[i]) + '</span>' : '';
  const stgState = (spId, i) => (S().rec[spId] || 0) >= i ? 'done' : SIM.stage(spId) >= i ? 'due' : 'off';
  const stgWord = i => i ? '<span class="stg-word ' + STK[i] + '">' + GD.STG[i] + '</span>' : '';
  const HERE = '지금 와 있어요', HERE_SHORT = { '자리를 비켰어요': '자리 비킴', '흔적만 있어요': '흔적만', '지금은 보이지 않아요': '안 보일 때' };
  const hereMark = hw => '<i class="here-mark' + (hw === HERE ? '' : ' dim') + '" title="' + esc(hw || '') + '">' + ic('eye') + '</i>';
  const hereTag = hw => hw ? '<span class="here-tag' + (hw === HERE ? '' : ' dim') + '" title="' + esc(hw) + '">' + ic('eye') + (hw === HERE ? '와 있음' : HERE_SHORT[hw] || hw) + '</span>' : '';
  const stgLegend = () => '<div class="stg-legend"><p>' + [1, 2, 3].map(i => '<span>' + stg(i, 'done', true) + stgWord(i) + ' ' + ['', '처음 들렀어요', '며칠째 머물러요', '제 터로 삼았어요'][i] + '</span>').join('') + '</p><p>채움은 적은 기록, 점선은 다다랐지만 아직 안 적음(찾아가 바라보면 적혀요), 흐림은 아직이에요. 먹빛 눈 꼬리표는 지금 와 있는 이웃이에요.</p></div>';
  // 소식 줄 앞의 기호: 머무는 이웃, 깃든 이웃
  const newsMark = (id) => {
    const s = S(), Z = s.z[s.zone], z = GD.zone(s.zone), k = id === 'stay' ? 2 : id === 'settled' ? 3 : 0; if (!k) return '';
    const due = z.species.some(sp => Z.here[sp.id] && SIM.stage(sp.id) === k && (s.rec[sp.id] || 0) < k);
    return stg(k, due ? 'due' : 'done', true);
  };
  UI.stg = stg;
  /* 가능성은 글 대신 막대 셋(낮음 하나, 보통 둘, 높음 셋)으로. 색만으로 가르지 않게 막대 수가 다르다.
     아직 모름은 점선 동그라미의 물음표. 마우스를 올리면 낱말이 보인다. */
  const LVC = ['low', 'mid', 'high', 'unk'];
  const lvMeter = (lv, silent, what) => silent ? '<span class="lvm unk" title="' + (what || '올 가능성') + ': 아직 모름">?</span>' : '<span class="lvm ' + LVC[lv] + '" title="' + (what || '올 가능성') + ': ' + GD.LV[lv] + '"><i></i><i></i><i></i></span>';
  const tierMark = sp => sp.tier === 'hard' ? '<span class="tier-hard" title="' + GD.TIER.hard + ': ' + GD.TIER_LINE.hard + '">' + ic('peak') + '</span>' : '';
  // 처음 한 번만 하는 말. 이미 있는 s.seen 에 적는다(저장의 모양은 그대로)
  const once = key => !(S().seen && S().seen[key]);
  const saw = key => { const s = S(); if (!s.seen) return; if (!s.seen[key]) { s.seen[key] = 1; GD.state.save(); } };
  // 접힌 칸(details)이 다시 그려져도 열린 채로 남게 기억한다
  const openKeys = {};
  const fold = (key, summary, body, cls) => '<details class="fold' + (cls ? ' ' + cls : '') + '" data-k="' + key + '"' + (openKeys[key] ? ' open' : '') + '><summary>' + summary + '</summary>' + body + '</details>';
  document.addEventListener('toggle', e => { const d = e.target; if (d && d.dataset && d.dataset.k) openKeys[d.dataset.k] = d.open; }, true);
  let newsIdx = 0; const lastCame = {};
  let palTab = 'tile', selSp = null, dirty = true, aiFold = false;
  UI.dirty = () => { dirty = true; };

  /* ================= 알림 ================= */
  UI.toast = function (msg, sub, ms, cls, html, icon) {
    const box = $('notes'), n = document.createElement('div'); n.className = 'card note' + (cls ? ' ' + cls : '') + (icon ? ' withic' : '');
    n.innerHTML = (icon || '') + (icon ? '<div>' : '') + '<span>' + (html ? msg : esc(msg)) + '</span>' + (sub ? '<small>' + (html ? sub : esc(sub)) + '</small>' : '') + (icon ? '</div>' : '');
    box.appendChild(n); while (box.children.length > 3) box.removeChild(box.firstChild);
    requestAnimationFrame(() => n.classList.add('on'));
    const kill = () => { n.classList.remove('on'); setTimeout(() => n.remove(), 500); };
    const t = setTimeout(kill, ms || 5200); n.addEventListener('click', e => { if (e.target.closest('summary, details')) { clearTimeout(t); return; } clearTimeout(t); kill(); });
    return n;
  };

  /* ================= 창 ================= */
  const queue = []; let open = false;
  UI.modalOpen = () => open || $('intro').style.display !== 'none';
  function show(m) {
    open = true; SIM.paused = true;
    $('mh').textContent = m.title; $('mb').innerHTML = m.html; const box = $('mbtn'); box.innerHTML = '';
    $('modal').firstElementChild.className = 'card' + (m.wide ? ' wide' : '');
    (m.btns || [['닫기']]).forEach((b, i) => { const e = document.createElement('button'); e.textContent = b[0]; if (b[2] || (i && !b[3])) e.className = 'b2'; e.onclick = () => { const keep = b[1] && b[1]() === false; if (!keep) UI.close(); }; box.appendChild(e); });
    $('modal').style.display = 'flex'; if (GD.walk) GD.walk.unlock(); $('obs').style.display = 'none';
    if (m.after) m.after();
  }
  UI.modal = function (title, html, btns, opt) { const m = Object.assign({ title, html, btns }, opt || {}); if (open) queue.push(m); else show(m); };
  UI.close = function () { $('modal').style.display = 'none'; open = false; SIM.paused = $('intro').style.display !== 'none'; if (queue.length) show(queue.shift()); UI.dirty(); };

  /* ================= 늘 보이는 것 ================= */
  const stageWord = (sp) => GD.STG[SIM.stage(sp)] || '';
  function hereWord(Z, spId) {
    const h = Z.here[spId]; if (!h) return null;
    if (h.away) return '자리를 비켰어요';
    const sp = GD.SP[spId];
    if (sp.hidden && !S().rec[spId]) return '흔적만 있어요';
    if (sp.dayPart.indexOf(SIM.phase().id) < 0) return '지금은 보이지 않아요';
    return '지금 와 있어요';
  }
  function topCard() {
    const s = S(), z = GD.zone(s.zone), Z = s.z[s.zone], ph = SIM.phase();
    document.body.dataset.zone = s.zone; document.body.dataset.q = s.settings.quality;
    $('zmark').innerHTML = ic(ZICON[s.zone] || 'hex');
    $('ttl').textContent = z.name + (Z.done ? ' · ' + z.keeper + (s.keeper ? ' ' + s.keeper : '') : '');
    $('sub').textContent = s.year + '해째 ' + z.season + ' · ' + s.day + '일째 / ' + CFG.yearDays;
    $('phase').textContent = ph.name;
    $('timeic').innerHTML = '<use href="#i-' + (ph.id === 'dusk' || ph.id === 'night' ? 'moon' : 'sun') + '"/>';
    // 돈은 숫자만. 오늘 아침 수입과 근거는 마우스를 올리면
    const L = s.today && s.today.income;
    $('coin').innerHTML = ic('coin', 'coin') + '<b>' + s.money + '</b><span class="pop">돈' + tag('game') + (L ? '<br>오늘 아침 +' + L.sum + '<br>기본 ' + L.base + (L.big ? ' · 돈 되는 칸 ' + L.big : '') + (L.stay ? ' · 보전 ' + L.stay : '') + (L.crop ? ' · 수확 ' + L.crop : '') : '') + '</span>';
    $('clk').className = SIM.canSleep() ? 'sleep' : '';
  }
  const nameList = (ids, max) => { const nm = ids.map(id => GD.SP[id].name); return nm.length > max ? nm.slice(0, max).join(', ') + ' 외 ' + (nm.length - max) + '종' : nm.join(', '); };
  // 오늘의 소식: 온 이웃 한 줄, 할 거리는 한 줄씩 넘기며 본다
  function newsBox() {
    const s = S(), T = s.today; if (!T) { $('news').innerHTML = ''; return; }
    const came = T.came[s.zone] || [], N = T.news.length; if (newsIdx >= N) newsIdx = 0;
    const cur = T.news[newsIdx], m = cur ? newsMark(cur.id) : '';
    $('news').innerHTML = '<b>' + ic('bird') + '오늘의 소식</b><div class="who" title="' + esc(came.map(id => GD.SP[id].name).join(', ')) + '">' + (came.length ? esc(U.josa(nameList(came, 3), '이/가')) + ' 왔어요' : '아무도 오지 않았어요') + '</div>'
      + (cur ? '<div class="nline">' + m + '<span>' + esc(cur.text) + '</span>' + (N > 1 ? '<span class="pg"><button data-n="-1" aria-label="앞 소식">' + ic('prev') + '</button>' + (newsIdx + 1) + '/' + N + '<button data-n="1" aria-label="다음 소식">' + ic('next') + '</button></span>' : '') + '</div>' : '');
  }
  $('news').addEventListener('click', e => { const b = e.target.closest('[data-n]'); if (!b) return; const N = (S().today.news || []).length || 1; newsIdx = (newsIdx + +b.dataset.n + N) % N; newsBox(); });
  function guestBox() {
    const s = S(), z = GD.zone(s.zone), Z = s.z[s.zone]; let h = '';
    if (Z.guest && Z.guest.state === 'waiting') {
      const g = z.earn.guest || { name: '손님' }, hit = SIM.guestHitPreview(s.zone), n = RL.counts(s.zone), guarded = (n['@sign'] || 0) + (n['@blind'] || 0) > 0;
      h += '<b>' + esc(U.josa(g.name, '이/가')) + ' 왔어요</b>' + (s.zone === 'field' ? (guarded ? '푯말 덕에 덜 깎여요.' : '푯말이나 가림막이 있으면 덜 깎여요.') : '내버려 둬도 편안함이 깎여요.')
        + '<div><button class="p" data-g="send">돌려보낸다</button><button data-g="take">받는다 · 돈 +' + CFG.income.guest + ', 편안함 -' + hit + '</button></div>';
    }
    if (Z.intruder) {
      const it = GD.INTRUDER[Z.intruder.id], zi = z.intruder || {};
      h += (h ? '<div class="gap"></div>' : '') + '<b title="' + esc((it.harm || zi.harm || '') + '. 막는 법: ' + (it.counter || zi.counter || []).join(', ')) + '">불청객: ' + esc(it.name) + '</b>' + esc(it.harm || zi.harm || '이웃의 편안함이 깎인다') + '.'
        + '<div><button class="p" data-g="fix">걷어 낸다 · 돈 ' + CFG.intruderFixCost + '</button></div>';
    }
    $('guest').innerHTML = h;
  }
  $('guest').addEventListener('click', e => {
    const g = e.target.dataset && e.target.dataset.g; if (!g) return; const zid = S().zone;
    if (g === 'fix') { const r = SIM.fixIntruder(zid); UI.toast(r.msg || '', r.sub); }
    else { const r = SIM.answerGuest(zid, g === 'take'); if (r) UI.toast(r.take ? '손님을 받았어요 · 돈 +' + CFG.income.guest : '손님을 돌려보냈어요', r.take ? '오늘 이웃들은 조금 불편해해요.' : '이웃이 조용히 지내요.'); GD.emit('actors'); }
    UI.dirty();
  });

  /* ---------- AI 패널 ----------
     줄마다 이름, 와 있음, 단계, 어려운 발길, 올 가능성 막대만. 고른 이웃만 한 문장.
     무엇을 바꿀지는 칸 기호 하나와 한 문장. 돌봄과 근거는 '근거 보기'로 접는다. */
  const SCOPE = { count: '무엇을 몇 칸 바꿀지까지 말해 줘요', lack: '무엇이 모자란지만 말해 줘요', unknown: '어려운 발길은 아직 모른다고 말해요', conflict: '알려 주지만 다 들어줄 수는 없어요' };
  // AI가 권하는 칸: 육각 견본과 +개수. 누르면 그 칸(아이템)을 고른다
  function hintChip(zid, h) {
    const z = GD.zone(zid), item = h.T[0] === '@', id = item ? h.T.slice(1) : h.T, def = item ? z.item[id] : z.tile[id]; if (!def) return '';
    const sw = item ? (V.itemSwatch[id] || '#a08b62') : V.swatch(id), tool = item ? { t: 'item', id } : { t: 'tile', id };
    return '<button class="hchip" data-tool=\'' + JSON.stringify(tool) + '\' title="누르면 ' + esc(def.name) + '을 골라요"><i style="background:' + sw + '"></i>' + esc(def.name) + ' ' + (h.less ? '-' : '+') + h.k + '</button>';
  }
  function aiPanel() {
    const s = S(), zid = s.zone, z = GD.zone(zid), Z = s.z[zid], n = RL.counts(zid), unk = RL.unknown(zid, n);
    const hdTag = document.querySelector('#ai .hd .tag'); if (hdTag) hdTag.outerHTML = zoneBasis(zid);
    $('aisays').innerHTML = (z.dilemma ? '<span class="k"><i>고민</i>' + esc(z.dilemma) + '</span>' : '') + (once('ai_' + zid) ? '이 구역의 예보는 ' + (SCOPE[z.aiDetail] || '') : '');
    if (!selSp || GD.SP[selSp].zone !== zid) selSp = null;
    let h = ''; const cnt = [0, 0, 0, 0];
    for (const sp of z.species) {
      // 아직 모름과 덜 확실함은 종마다 (겨울 들녘 모델. 다른 구역에는 이 함수가 없어 판 전체 기준 그대로)
      const usp = !unk && !!(RL.unknownSp && RL.unknownSp(sp.id, n)), unc = !unk && !usp && !!(RL.uncertainSp && RL.uncertainSp(sp.id, n));
      const silent = RL.silent(sp.id) || unk || usp, L = RL.level(RL.score(sp.id, n)), SL = RL.level(RL.stayScore(sp.id, n, zid)), st = SIM.stage(sp.id), hw = hereWord(Z, sp.id), c = Math.round(s.comfort[sp.id] || 0);
      cnt[silent ? 3 : L]++;
      h += '<div class="row' + (selSp === sp.id ? ' on' : '') + '" data-sp="' + sp.id + '"><div class="l1">' + (Z.here[sp.id] ? hereMark(hw) : '') + '<b>' + esc(sp.name) + '</b>' + stg(st, stgState(sp.id, st), true) + tierMark(sp) + '<span class="tier">' + GD.TIER[sp.tier] + '</span>'
        + lvMeter(L, silent) + '</div>'
        + '<p>' + esc(unk || usp ? '이런 땅은 본 적이 없어요.' : silent ? (sp.stub ? '아직 내용 자료가 없어요.' : '관찰 기록이 없어서 예보가 아직 몰라요.') : RL.why(sp.id, n)) + (unc ? ' <span class="unsure" title="기록이 드물어 덜 확실해요"><i></i>덜 확실</span>' : '') + '</p>'
        + '<div class="st"><span>머묾 ' + lvMeter(SL, silent, '머물 가능성') + '</span>' + (st ? '<span>' + stg(st, stgState(sp.id, st), true) + stgWord(st) + '</span>' : '') + '</div>'
        + '<i class="cf" title="편안함 ' + c + '"><u style="width:' + c + '%"></u></i></div>';
    }
    $('rows').innerHTML = h;
    $('ai').classList.toggle('fold', aiFold); $('aifold').textContent = aiFold ? '펼치기' : '접기';
    $('aisum').innerHTML = [2, 1, 0, 3].filter(i => cnt[i]).map(i => '<span class="sumi">' + lvMeter(i === 3 ? 0 : i, i === 3) + cnt[i] + '</span>').join('');
    // 무엇을 바꾸면 달라질까: 고른 이웃(없으면 가능성이 낮은 첫 이웃)
    const pick = selSp || (z.species.find(sp => !sp.stub && !RL.silent(sp.id) && RL.level(RL.score(sp.id, n)) < 2) || {}).id;
    let ex = '';
    if (unk) ex = esc(RL.explain(zid, z.species[0].id, n));
    else if (!pick) ex = '모두 높음이에요. 머물게 하려면 돌봄을 놓아 보세요.';
    else {
      const sp = GD.SP[pick], L = RL.level(RL.score(pick, n)), traced = !!s.traceRec[pick];
      const detail = traced ? (z.aiDetail === 'unknown' ? 'lack' : 'count') : z.aiDetail;
      const usp = !!(RL.unknownSp && RL.unknownSp(pick, n)), hh = !RL.silent(pick) && !usp && L < 2 && detail === 'count' ? RL.hint(pick, n, zid) : null;
      if (hh) ex = hintChip(zid, hh) + ' ' + esc(U.josa(sp.name, '이/가')) + ' \'' + GD.LV[Math.min(2, hh.L + 1)] + '\'으로 올라요';
      else if (L === 2 && !RL.silent(pick) && !usp) ex = esc(U.josa(sp.name, '은/는')) + ' 올 가능성이 높아요. 머물게 하려면 돌봄을 놓아 보세요.';
      else ex = esc(RL.explain(zid, pick, n));
    }
    $('exp').innerHTML = ex;
    const care = RL.care(zid, n);
    $('ainote').innerHTML = '<p>돌봄: ' + (care.list.length ? esc(care.list.join(', ')) : '아직 없음') + '. 돌봄이 있으면 온 이웃이 더 편히 머물러요.</p><p>' + (FMon() && zid === 'field' ? '올 가능성은 ' + tag('model') + '이 판단해요. 두루미는 ' + tag('model') + '에 잠잘 물가가 있는지를 ' + tag('literature') + '으로 더해요. 돌봄과 물꼬는 ' + tag('literature') + ', 돈과 불청객은 ' + tag('game') + '이에요.' : '오고 머무는 판단은 진짜 모델 대신 ' + tag('temp') + '이 하고 있어요. 돈의 숫자와 흔적이 생기는 빈도는 ' + tag('game') + '이에요.') + '</p>'
      + '<p class="keys">' + lvMeter(0) + lvMeter(1) + lvMeter(2) + ' 올 가능성 낮음, 보통, 높음 · ' + lvMeter(0, true) + ' 아직 모름 · ' + tierMark({ tier: 'hard' }) + ' 어려운 발길 · 막대는 편안함</p>';
  }
  $('aifold').addEventListener('click', () => { aiFold = !aiFold; UI.dirty(); });
  $('rows').addEventListener('click', e => { const c = e.target.closest('.row'); if (c) { selSp = selSp === c.dataset.sp ? null : c.dataset.sp; saw('ai_' + S().zone); GD.emit('aiPick', c.dataset.sp); UI.dirty(); } });
  $('exp').addEventListener('click', e => { const c = e.target.closest('[data-tool]'); if (!c) return; const t = JSON.parse(c.dataset.tool); palTab = t.t === 'item' ? 'care' : 'tile'; GD.tend.tool = t; GD.emit('palTab', palTab); UI.dirty(); });

  /* ---------- 칸, 돌봄, 벌이, 꾸밈 ---------- */
  const TABS = [['tile', '칸', 'hex'], ['care', '돌봄', 'sprout'], ['earn', '벌이', 'coin'], ['decor', '꾸밈', 'flower']];
  const sameTool = (a, b) => a && b && a.t === b.t && a.id === b.id;
  function palette() {
    const s = S(), zid = s.zone, z = GD.zone(zid), Z = s.z[zid], n = RL.counts(zid), tool = GD.tend.tool;
    $('tabs').innerHTML = TABS.map(t => '<span class="' + (palTab === t[0] ? 'on' : '') + '" data-tab="' + t[0] + '">' + ic(t[2]) + t[1] + '</span>').join('');
    const chip = (t, sw, label, em, cls, tip) => '<div class="chip' + (sameTool(tool, t) ? ' sel' : '') + (cls ? ' ' + cls : '') + '" data-tool=\'' + JSON.stringify(t) + '\'' + (tip ? ' title="' + esc(tip) + '"' : '') + '><i style="background:' + sw + '"></i>' + esc(label) + (em ? ' <em>' + esc(em) + '</em>' : '') + '</div>';
    let h = '', note = '', short = '';
    if (palTab === 'tile') {
      h = z.paintTiles.map(t => chip({ t: 'tile', id: t.id }, V.swatch(t.id), t.name, n[t.id] + '칸', '', t.goodFor)).join('');
      short = (tool && tool.t === 'tile' && z.tile[tool.id] ? z.tile[tool.id].name : '칸') + ' · 한 칸 돈 ' + SIM.tileCost(zid, tool && tool.t === 'tile' && z.tile[tool.id] ? tool.id : z.paintTiles[0].id);
      note = '칸 바꾸기는 한 칸에 돈 ' + SIM.tileCost(zid, z.paintTiles[0].id) + '. 칸을 고르고 땅의 육각형 칸을 누르세요. 누른 채 끌면 이어서 바뀌어요.';
      if (tool && tool.t === 'tile' && z.tile[tool.id] && !z.tile[tool.id].money && !z.tile[tool.id].decor) note = z.tile[tool.id].name + ': ' + z.tile[tool.id].goodFor + '. 한 칸에 돈 ' + SIM.tileCost(zid, tool.id) + '.' + (z.tile[tool.id].engine ? ' (게임 쪽에서 임시로 넣은 칸)' : '');
    } else if (palTab === 'care') {
      h = z.items.map(i => { const open2 = SIM.itemOpen(zid, i.id), st = Z.stock[i.id] || 0; return chip({ t: 'item', id: i.id }, V.itemSwatch[i.id] || '#a08b62', i.name, n['@' + i.id] + '개' + (st ? ' · 가진 것 ' + st : ''), open2 ? '' : 'off'); }).join('')
        + (n.soldable ? '<div class="chip info">남겨 둔 먹이 <em>' + (n.soldable - n.sold) + ' / ' + n.soldable + '칸</em></div>' : '');
      short = (tool && tool.t === 'item' && z.item[tool.id] ? z.item[tool.id].name : '아이템') + ' · 돈 ' + SIM.itemCost(zid);
      note = '아이템은 돈 ' + SIM.itemCost(zid) + '. 놓은 것을 다시 누르면 거둬요. 거둔 것은 돈 없이 다시 놓을 수 있어요. 먹이는 팔지 않고 남겨 두면 돼요.';
      if (tool && tool.t === 'item' && z.item[tool.id]) { const it = z.item[tool.id]; note = it.name + ': ' + it.does + '. 놓는 곳: ' + (it.placeOn.indexOf('*') >= 0 ? '아무 칸' : it.placeOn.map(id => z.tile[id] ? z.tile[id].name : id).join(', ')) + '.' + (SIM.itemOpen(zid, it.id) ? '' : ' 어려운 발길의 이웃을 처음 도감에 적으면 살 수 있어요.') + (it.engine ? ' (쉴 자리를 구역마다 무엇으로 할지는 아직 정해지지 않아 임시로 둔 것)' : ''); }
    } else if (palTab === 'earn') {
      h = z.tiles.filter(t => t.money).map(t => chip({ t: 'tile', id: t.id }, V.swatch(t.id), t.name, n[t.id] + '칸 · 매일 +' + CFG.income.big)).join('');
      const sm = z.earn.small; if (sm) h += chip({ t: 'small' }, '#d9bf6a', sm.name, '남은 칸 ' + (n.soldable - n.sold));
      const ec = SIM.expandCost(zid); h += '<div class="chip' + (ec === undefined ? ' off' : '') + '" data-act="expand"><i style="background:#c9d6c2"></i>땅 넓히기 <em>' + (ec === undefined ? '다 넓혔어요' : '돈 ' + ec) + '</em></div>';
      const big = z.tiles.find(t => t.money);
      short = big ? big.name + ' · 매일 +' + CFG.income.big : '벌이';
      note = (big ? '돈 되는 칸은 짓는 데 돈 ' + SIM.tileCost(zid, big.id) + ', 매일 +' + CFG.income.big + '. 헐면 절반이 돌아와요. ' + (z.earn.big && z.earn.big.price ? '대가: ' + z.earn.big.price + '. ' : '') : '')
        + (sm ? sm.name + '는 한 칸에 한 해 한 번, 돈 +' + CFG.income.small + '. 남기면 먹이가 돼요' + (sm.leaveFor ? '(' + sm.leaveFor + ')' : '') + '. ' : '') + '어려운 발길의 이웃이 머물면 보전 수입이 매일 들어와요.';
    } else {
      h = GD.DECOR.map(d => chip(d.occupy ? { t: 'tile', id: d.id } : { t: 'decor', id: d.id }, V.decorSwatch[d.id], d.name, '돈 ' + CFG.decorCost[d.id])).join('');
      short = '꾸밈 · 판단에 드는 것은 길과 정자';
      note = '꾸밈은 내 보호구역을 꾸며요. 길과 정자는 칸을 차지해서 이웃의 판단에 들어가요. 돌담은 상관이 없어요.';
    }
    $('chips').innerHTML = h;
    $('palnote').innerHTML = fold('pal', esc(short) + '<span class="more">자세히</span>', '<p>' + esc(note) + tag('game') + (z.hasWalk ? '' : '<br>이 구역은 걷는 화면이 준비 중이에요. 이웃에 마우스를 가만히 올려 두면 바라보는 것이고, 옅은 고리(흔적)는 눌러서 찾아요.') + '</p>', 'palfold');
  }
  $('tabs').addEventListener('click', e => { const c = e.target.closest('[data-tab]'), t = c && c.dataset.tab; if (t) { palTab = t; GD.emit('palTab', t); UI.dirty(); } });
  $('chips').addEventListener('click', e => {
    const c = e.target.closest('.chip'); if (!c) return;
    if (c.dataset.act === 'expand') { const r = SIM.expand(S().zone); UI.toast(r.msg, r.sub); UI.dirty(); return; }
    if (c.dataset.tool) { GD.tend.tool = JSON.parse(c.dataset.tool); UI.dirty(); }
  });

  function buttons() {
    const s = S(), z = GD.zone(s.zone), walk = GD.view.mode === 'walk', can = SIM.canSleep();
    $('bMode').innerHTML = walk ? ic('hex') + '가꾸기<kbd>M</kbd>' : (z.hasWalk ? ic('walk') + '걷기<kbd>M</kbd>' : ic('walk') + '걷는 화면은 준비 중');
    $('bMode').title = walk ? '땅 가꾸러 가기' : '걸으러 가기';
    $('bMode').disabled = !walk && !z.hasWalk;
    $('bSleep').innerHTML = ic('moon') + (can ? '잠자리에 들기<kbd>Z</kbd>' : '해 질 녘부터');
    $('bSleep').title = can ? '오늘의 결산을 보고 잠들어요' : '해가 지면 잘 수 있어요';
    $('bSleep').disabled = !can;
    $('bSit').classList.toggle('on', !!GD.walk.sit);
    $('bSit').innerHTML = ic('eye') + (GD.walk.sit ? '일어서기<kbd>C</kbd>' : '앉기<kbd>C</kbd>');
    $('bSit').title = '앉아서 바라보면 시간이 빨리 가요';
    // 화면 아래 안내. 쌍안경(F)은 늘 보이는 줄에 둔다. 쌍안경을 들었거나 탐조대 안, 길 위이면 둘째 줄로 알려 준다.
    const WK = GD.walk, L = GD.photo.cur(), st = WK.cam ? '사진기 · 누르거나 Space 찍기 · ' + (GD.photo.owned().length > 1 ? '휠 렌즈 · ' : '') + 'V 내리기' : WK.binoc ? '쌍안경으로 보는 중 · F 내리기 · 멀리 있는 이웃도 가만히 바라보면 도감에 적혀요' : WK.hide ? '탐조대 안 · 이웃이 알아채지 않아요 · 멀리까지 바라볼 수 있어요' : WK.path ? '길 위 · 이웃이 덜 놀라요' : '';
    $('vfl').textContent = L.name + ' · ' + L.zoom + '배';
    const RM = GD.room;
    if (RM.on) { $('tag').innerHTML = RM.resting ? '<span>쉬는 중 · ' + esc((CFG.phases.find(p => p.id === RM.resting) || {}).name || '') + '까지</span><br><span class="st">누르거나 C 로 일어나기</span>' : '<span>사진 벽, 흔들의자, 침대를 눌러요 · R 나가기</span><span class="more"> · C 쉬기 · Z 잠자리 · M 가꾸기 · B 도감 · P 사진첩 · T 지도</span>'; return; }
    $('tag').innerHTML = '<span>WASD 걷기 · F 쌍안경 · V 사진기 · ' + (WK.locked ? 'Esc 풀기' : WK.freeLook ? '마우스로 둘러보기' : '누르면 둘러보기') + '</span><span class="more"> · Shift 뛰기 · C 기다리기 · M 가꾸기 · B 도감 · P 사진첩 · T 지도 · N 소리</span>' + (st ? '<br><span class="st">' + st + '</span>' : RM.near ? '<br><span class="st">집 문 앞 · R 들어가기</span>' : '');
  }
  UI.refresh = function () {
    if (!S() || !S().today) return;
    topCard(); newsBox(); guestBox(); buttons();
    if (GD.view.mode === 'tend') { aiPanel(); palette(); }
  };
  UI.frame = function () {
    const w = Math.round(S().clock / CFG.dayLen * 1000) / 10; if (UI._w !== w) { UI._w = w; $('clku').style.left = w + '%'; }
    if (dirty) { dirty = false; UI.refresh(); }
  };
  function obsBar() {
    const walk = GD.view.mode === 'walk', src = walk ? GD.walk : GD.tend, o = $('obs');
    if (!src.obsSp || src.obs <= 0) { o.style.display = 'none'; return; }
    o.style.display = 'block'; $('obst').textContent = U.josa(GD.SP[src.obsSp].name, '을/를') + ' 가만히 바라보는 중'; $('obsb').style.width = Math.round(src.obs * 100) + '%';
  }
  GD.on('obs', obsBar);

  /* ================= 아침 소식 ================= */
  GD.on('morning', () => {
    if (GD.tut && GD.tut.quietMorning()) { UI.dirty(); return; }      // 첫 아침의 첫날에는 아침 소식을 띄우지 않는다
    const s = S(), T = s.today, came = T.came[s.zone] || [], prev = lastCame[s.zone], fresh = prev ? came.filter(id => prev.indexOf(id) < 0) : came;
    SIM.openZones().forEach(o => { lastCame[o.id] = (T.came[o.id] || []).slice(); });
    newsIdx = 0;
    const head = fresh.length ? U.josa(nameList(fresh, 3), '이/가') + ' 새로 왔어요' : came.length ? '어제 온 이웃이 그대로 있어요' : '아무도 오지 않았어요';
    const lines = [];
    T.back.forEach(id => { const nm = s.names[id]; if (nm && nm.zone === s.zone) lines.push(U.josa(GD.SP[id].name, '이/가') + ' \'' + nm.name + '\'' + U.josa(nm.name, '으로/로').slice(nm.name.length) + ' 돌아왔어요'); });
    const others = SIM.openZones().filter(o => o.id !== s.zone), on = others.reduce((a, o) => a + (T.came[o.id] || []).length, 0);
    let sub = lines.length ? '<ul>' + lines.map(l => '<li>' + esc(l) + '</li>').join('') + '</ul>' : '';
    if (others.length) sub += fold('morning', '다른 구역에도 ' + on + '종이 왔어요', '<ul>' + others.map(o => { const c = T.came[o.id] || []; return '<li>' + esc(o.name + ': ' + (c.length ? nameList(c, 4) : '조용해요')) + '</li>'; }).join('') + '</ul>', 'mfold');
    UI.toast('<b>' + s.day + '일째 아침</b> · ' + esc(head), sub, 15000, 'morning', true);
    UI.dirty();
  });
  GD.on('phase', ph => {
    if (ph === 'dusk') UI.toast('해 질 녘이에요', '이제 잘 수 있어요.');
    else if (ph === 'night') UI.toast('밤이 됐어요');
    else if (ph === 'day') UI.toast('날이 밝았어요');
    UI.dirty();
  });
  GD.on('toast', o => UI.toast(o.msg, o.sub, o.ms));
  GD.on('ui', UI.dirty); GD.on('land', UI.dirty); GD.on('zone', UI.dirty); GD.on('look', UI.dirty); GD.on('sit', UI.dirty); GD.on('walkstate', UI.dirty);
  GD.on('room', UI.dirty); GD.on('rest', UI.dirty);
  GD.on('binoc', on => { document.body.classList.toggle('binoc', !!on); UI.dirty(); });
  GD.on('cam', on => { document.body.classList.toggle('cam', !!on); UI.dirty(); });
  GD.on('lens', UI.dirty);
  GD.on('spooked', sp => UI.toast('너무 가까이 갔어요', U.josa(GD.SP[sp].name, '이/가') + ' 놀라 물러났어요. 오늘은 편안함이 깎여요. 천천히 다가가세요.'));
  GD.on('trace', o => {
    const sp = GD.SP[o.sp], what = GD.TRACE[o.trace.what] || '흔적';
    if (o.trace.type === 'passed') UI.toast(sp.name + '의 ' + U.josa(what, '을/를') + ' 찾았어요', '다녀간 흔적이에요. 가까워지고 있어요. 예보가 ' + sp.name + '에 대해 더 자세히 말해 줘요.', 7000);
    else UI.toast(sp.name + '의 ' + U.josa(what, '을/를') + ' 찾았어요', '숨은 이웃의 흔적이에요. 지금 어딘가에 있어요. ' + (sp.dayPart.length < 4 ? '나오는 때: ' + sp.dayPart.map(p => CFG.phases.find(x => x.id === p).name).join(', ') + '.' : ''), 7000);
    UI.dirty();
  });

  /* ================= 도감에 적힘, 이름 짓기, 구역 열림 ================= */
  GD.on('record', o => {
    const s = S(), sp = GD.SP[o.sp], scene = [sp.stages.visit, sp.stages.stay, sp.stages.settle][o.k - 1] || '';
    let sub = (scene ? scene.replace(/\.$/, '') + '. ' : '') + '돈 +' + o.gain + '.';
    if (o.events.indexOf('care') >= 0) sub += ' 푯말과 가림막을 살 수 있게 됐어요.';
    if (o.k === 1) sub += ' ' + GD.TIER_LINE[sp.tier] + '.';
    UI.toast(esc(sp.name + '의 ') + stgWord(o.k) + '을 도감에 적었어요', esc(sub), 8000, 'rec', true, stg(o.k, 'done'));
    if (o.name) UI.modal(U.josa(sp.name, '이/가') + ' 깃들었어요', '<p class="settle-line">' + stg(3, 'done') + '<span>' + stgWord(3) + ' · ' + esc(s.year + '해째 ' + s.day + '일째') + '</span></p>' + esc(U.josa(sp.name, '이/가') + ' 이 땅을 제 터로 삼았어요. 깃든 자리에 이름을 지어 주세요. 이웃이 아니라 땅의 이름이에요. 팻말이 서고, 지도와 도감에 남아요.')
      + '<p><input type="text" id="nm" maxlength="12" value="' + esc(o.name.suggest) + '"></p>', [['이 이름으로 짓기', () => { const nm = SIM.nameSpot(o.sp, $('nm').value); UI.toast('\'' + nm + '\' 팻말을 세웠어요'); }]], { after: () => { const i = $('nm'); i.focus(); i.select(); } });
    o.events.forEach(ev => {
      if (ev.open) { const nz = GD.zone(ev.open); UI.modal(U.josa(nz.name, '이/가') + ' 열렸어요', esc(U.josa(sp.name, '이/가') + ' 깃들었어요. 깃듦이 다음 구역을 여는 열쇠예요.') + '<small>' + (ev.ready ? '지도(T)에서 ' + esc(U.josa(nz.name, '으로/로')) + ' 갈 수 있어요. 날은 모든 구역에서 같이 가요. 돈도 하나로 써요.' : '이 구역의 내용 자료는 아직 준비 중이에요.') + '</small>', [['계속 가꾸기'], ['지도 보기', () => { setTimeout(UI.map, 0); }]]); }
      if (ev.done) { const dz = GD.zone(ev.done); UI.modal(dz.name + '을 완성했어요', '어려운 발길의 이웃이 모두 깃들었어요. 들머리에 솟대가 섰어요. 이제 "' + esc(dz.keeper) + '"라고 불려요.<small>' + s.year + '해째 ' + s.day + '일째에 완성했어요. 완성은 끝이 아니에요. 해마다 이웃이 돌아오는지 지켜보게 돼요.</small>', [['계속 가꾸기']]); GD.emit('objects'); }
    });
    UI.dirty();
  });

  /* ================= 오늘의 결산과 잠 ================= */
  UI.sleep = function (forced) {
    if (!SIM.canSleep() || open) return;
    const st = SIM.settlement(), s = S();
    let h = '<table><tr><th>오늘 한 일</th><th>달라진 것</th></tr>' + (st.rows.length ? st.rows.map(r => '<tr><td>' + esc(r[0]) + '</td><td>' + esc(r[1]) + '</td></tr>').join('') : '<tr><td>둘러보기만 했어요</td><td>땅은 그대로예요</td></tr>') + '</table>';
    h += '<h3>내일' + zoneBasis(s.zone) + '</h3><table class="tmr"><tr><th>이웃</th><th>올</th><th>머묾</th><th></th></tr>';
    st.tomorrow.filter(t => t.zone === s.zone).forEach(t => { const sp = GD.SP[t.sp]; h += '<tr><td><span class="stg-line">' + esc(sp.name) + (t.here && t.stage ? stg(t.stage, stgState(t.sp, t.stage), true) : '') + '</span></td><td>' + lvMeter(t.lv, t.silent) + '</td><td>' + lvMeter(t.stay, t.silent, '머물 가능성') + '</td><td class="chg">' + (t.silent ? '' : t.lv > t.lv0 ? '오름' : t.lv < t.lv0 ? '내림' : '') + '</td></tr>'; });
    h += '</table>';
    const other = SIM.openZones().filter(z => z.id !== s.zone);
    if (other.length) h += '<small>다른 구역에서 높음 ' + other.reduce((a, z) => a + st.tomorrow.filter(t => t.zone === z.id && !t.silent && t.lv === 2).length, 0) + '종</small>';
    h += '<small>' + (once('settle_note') ? '높아도 매번 오지는 않아요. 예보는 가능성이에요. ' : '') + '오늘 돈 ' + (st.moneyDelta >= 0 ? '+' : '') + st.moneyDelta + '</small>'; saw('settle_note');
    const go = () => { UI.close(); const next = () => UI.fadeTo(() => { const r = SIM.nextMorning(); }); if (!(GD.room.on && GD.room.sleepScene(next))) next(); return false; };      // 집 안이면 잠드는 장면 뒤에(room.js)
    UI.modal(s.day + '일째의 결산', h, forced ? [['잠자리에 들기', go]] : [['잠자리에 들기', go], ['조금 더 있기']]);
  };
  UI.fadeTo = function (fn) { const f = $('fade'); f.classList.add('on'); SIM.paused = true; setTimeout(() => { fn(); f.classList.remove('on'); SIM.paused = open; UI.dirty(); }, 700); };
  GD.on('nightEnd', () => { UI.toast('밤이 깊었어요', '오늘을 마무리해요.'); UI.sleep(true); });
  GD.on('yearEnd', sum => {
    const s = S(), rows = sum.rows.map(r => '<tr><td>' + esc(GD.zone(r.zone).name) + '</td><td>' + esc(GD.SP[r.sp].name) + '</td><td><span class="stg-line">' + (r.stage ? stg(r.stage, r.rec >= r.stage ? 'done' : 'due', true) + stgWord(r.stage) : '오지 않음') + '</span></td><td><span class="stgs" title="도감 ' + r.rec + ' / 3">' + [1, 2, 3].map(i => stg(i, r.rec >= i ? 'done' : r.stage >= i ? 'due' : 'off', true)).join('') + '</span></td></tr>').join('');
    UI.modal(sum.year + '해째가 끝났어요', '철새와 여름새가 떠났어요. 이번 해의 기록이에요.<table>' + (rows || '<tr><td>아직 만난 이웃이 없어요</td></tr>') + '</table>'
      + (sum.names.length ? '<p>이름을 지은 자리: ' + esc(sum.names.map(n => n.name).join(', ')) + '</p>' : '') + '모은 돈 ' + sum.money + ' · 수확 수입 +' + sum.crop + tag('game')
      + '<small>깃들었던 이웃은 땅이 머물 만하게 남아 있으면 다음 해 첫 며칠 안에 돌아와요. 돌아올 가능성도 예보가 알려 줘요. 도감의 기록과 자리의 이름은 그대로 남아요.</small>',
      [['다음 해로', () => { UI.close(); UI.fadeTo(() => { const crop = SIM.newYear(); UI.toast('새 해가 왔어요', '수확으로 돈 +' + crop + '. 작은 벌이도 새로 할 수 있어요.', 7000); }); return false; }]]);
  });

  /* ================= 도감 ================= */
  let dexZone = null, dexSp = null, dexView = 'dex';
  const viewTabs = () => '<div class="vtab"><span data-v="dex"' + (dexView === 'dex' ? ' class="on"' : '') + '>' + ic('book') + '도감</span><span data-v="album"' + (dexView === 'album' ? ' class="on"' : '') + '>' + ic('cam') + '사진첩</span></div>';
  function dexHtml() {
    if (dexView === 'album') return albumHtml();
    const s = S(); dexZone = dexZone || s.zone; const z = GD.zone(dexZone), Z = s.z[dexZone];
    const total = GD.ALLSP.reduce((a, sp) => a + (s.rec[sp.id] || 0), 0);
    let h = viewTabs() + '<div class="dex-count">적은 기록 ' + total + ' / ' + GD.ALLSP.length * 3 + '</div><div class="ztab">' + GD.ZONES.map(o => '<span class="z-' + o.id + (o.id === dexZone ? ' on' : '') + (s.z[o.id] && s.z[o.id].open ? '' : ' lock') + '" data-z="' + o.id + '">' + ic(ZICON[o.id] || 'hex') + o.name + '</span>').join('') + '</div><div class="dex"><div class="list">';
    z.species.forEach(sp => {
      const k = s.rec[sp.id] || 0, st = SIM.stage(sp.id), hw = Z ? hereWord(Z, sp.id) : null;
      h += '<div class="drow' + (k || s.met[sp.id] ? ' seen' : '') + (hw === HERE ? ' here' : '') + (dexSp === sp.id ? ' on' : '') + '" data-sp="' + sp.id + '"><span class="stgs">' + [1, 2, 3].map(i => stg(i, stgState(sp.id, i), true)).join('') + '</span><span class="nm" title="' + GD.TIER[sp.tier] + (st ? ' · ' + GD.STG[st] : ' · 아직 못 만남') + '">' + esc(sp.name) + tierMark(sp) + '</span>' + hereTag(hw) + '</div>';
    });
    h += fold('dexkey', '기호 풀이', stgLegend() + '<p class="dim">왔다고 저절로 적히지 않아요. 단계마다 찾아가 바라봐야 적혀요. ' + tierMark({ tier: 'hard' }) + ' 어려운 발길</p>', 'dexkey') + '</div><div class="det">';
    const sp = dexSp && GD.SP[dexSp].zone === dexZone ? GD.SP[dexSp] : null;
    if (!sp) h += '<p class="pick">왼쪽에서 이웃을 고르세요.</p>';
    else {
      const k = s.rec[sp.id] || 0, info = s.recInfo[sp.id] || [], nm = s.names[sp.id];
      // 왼쪽 단: 표지(이름, 학명, 발길, 표지 도장, 판단의 근거, 깃든 자리)
      h += '<div class="dcard"><div class="cover">' + photoCover(sp.id) + '<h2>' + esc(sp.name) + '</h2>' + (sp.sci ? '<i class="sci">' + esc(sp.sci) + '</i>' : '') + '<p class="tierline">' + GD.TIER[sp.tier] + ' · ' + GD.TIER_LINE[sp.tier] + '</p>';
      h += '<div class="stamps">' + sp.badges.map(b => '<span class="stamp' + (sp.badgesChecked ? '' : ' q') + '">' + esc(b) + '</span>').join('') + '</div>' + (sp.badges.length && !sp.badgesChecked ? '<small class="in">표지는 확인 중이에요</small>' : '');
      h += FMon() && window.GD_FM.has(sp.id) && sp.zone === 'field'
        ? '<p class="basis-line"' + (sp.id === 'crane' ? ' title="잠잘 물가가 필요하다는 것은 문헌, 얼마나 깎는지는 게임 규칙이에요."' : '') + '>올 ' + comeBasis(sp.id) + '<br>머묾 ' + tag('model') + tag('literature') + '</p>'
        : '<p class="basis-line" title="모델을 연결하면 ' + (sp.basis === 'literature' ? '문헌 규칙. 좌표 자료가 없어 발표된 연구로 판단해요.' : '모델') + '">지금은 ' + tag('temp') + '</p>';
      if (nm) h += '<p class="spot">깃든 자리의 이름<br><b>' + esc(nm.name) + '</b> (' + nm.y + '해째 ' + nm.d + '일째)</p>';
      if (s.traceRec[sp.id]) h += '<p class="tierline">찾은 흔적: ' + s.traceRec[sp.id] + '번</p>';
      h += '</div><div class="recs">';
      // 오른쪽 단: 단계마다의 기록. 실제 이야기는 머묾 뒤에 넓게
      const scenes = [sp.stages.visit, sp.stages.stay, sp.stages.settle];
      const cell = i => {
        const r = info.find(x => x.k === i), state = r ? 'done' : stgState(sp.id, i);
        let c = '<section class="rec s-' + STK[i] + (r ? ' on' : state === 'due' ? ' due' : ' off') + (i === 3 ? ' wide' : '') + '"><h4>' + stg(i, r ? 'done' : state) + '<span class="st-name">' + GD.STG[i] + '</span>' + (r ? '<span class="when">' + r.year + '해째 ' + r.day + '일째</span>' : state === 'due' ? '<span class="due-when">아직 안 적었어요</span>' : '') + '</h4>';
        if (!r && state === 'due') c += '<p' + (i === 3 ? ' title="적으면 깃든 자리에 이름을 지을 수 있어요"' : '') + '>찾아가 바라보면 적혀요</p>';
        else if (!r) c += '<p class="dim">아직이에요</p>';
        else {
          if (scenes[i - 1]) c += '<p class="scene">' + esc(scenes[i - 1]) + '</p>';
          // 까닭과 그날의 땅은 접어 둔다
          c += fold('rec' + i, '자세히', i < 3 ? '<p><span class="k">' + (i === 1 ? '온 까닭' : '머문 까닭') + '</span>' + esc(r.why || '예보가 아직 모르는 이웃이에요') + '</p><p><span class="k">그날의 내 땅</span>' + esc(r.land) + '</p>'
            : '<p><span class="k">깃들기까지</span>' + r.days + '일</p><p><span class="k">그동안 내가 한 일</span>' + esc(r.did) + '</p>', 'recfold');
        }
        return c + '</section>';
      };
      h += cell(1) + cell(2);
      const r2 = info.find(x => x.k === 2);
      // 실제 이야기는 글을 고치지 않고 접기만 한다(글은 민영의 GD-36)
      if (r2) h += '<section class="rec story">' + fold('story', '실제 이야기' + (sp.story.checked ? '' : '<span class="dim">임시, 확인 중</span>'), '<p>' + esc(sp.story.text || '아직 적지 못했어요') + '</p>' + ((sp.story.sources || []).length ? '<p class="dim"><span class="k">출처</span>' + sp.story.sources.map(u => /^https?:/.test(u) ? '<a href="' + esc(u) + '" target="_blank" rel="noopener" title="' + esc(u) + '">' + esc(u.replace(/^https?:\/\/(www\.)?/, '').split('/')[0]) + '</a>' : esc(u)).join(' · ') + '</p>' : ''), 'storyfold') + '</section>';
      h += cell(3) + '</div></div>';
      if (k < 2) h += '<small>실제 이야기는 머묾을 적으면 열려요.</small>';
    }
    return h + '</div></div>';
  }
  UI.dex = function (view) {
    if (open) return;
    dexView = view === 'album' ? 'album' : 'dex';      // B 는 도감, P 는 사진첩으로 연다. 창 안에서는 위의 탭으로 오간다
    UI.modal((S().park || '깃들 보호구역') + ' 도감' + (S().keeper ? ' · 지킴이 ' + S().keeper : ''), dexHtml(), [['닫기']], { wide: true });
    $('mb').onclick = e => {
      const zt = e.target.closest('[data-z]'), r = e.target.closest('.drow'), vt = e.target.closest('[data-v]'), buy = e.target.closest('[data-buy]'), ln = e.target.closest('[data-lens]'), ac = e.target.closest('[data-asp]');
      if (vt) dexView = vt.dataset.v;
      else if (zt) { dexZone = zt.dataset.z; dexSp = null; } else if (r) dexSp = r.dataset.sp;
      else if (buy) { const o = GD.photo.buy(buy.dataset.buy); if (o.msg) UI.toast(o.msg, o.sub); }
      else if (ln) GD.photo.use(ln.dataset.lens);
      else if (ac) { dexSp = ac.dataset.asp; dexView = 'dex'; }
      else return;
      $('mb').innerHTML = dexHtml(); UI.dirty();
    };
  };

  /* ================= 관찰 사진 =================
     결과 카드(찍은 바로 뒤), 사진첩(도감 창의 둘째 탭), 도감 표지. 규칙은 photo.js 에 있다. */
  const starRow = (n, sm) => '<span class="stars' + (sm ? ' sm' : '') + '" title="별 ' + n + ' / 3">' + [0, 1, 2].map(i => ic('star', i < n ? 'on' : 'off')).join('') + '</span>';
  const when = r => r.y + '해째 ' + r.d + '일째';
  const sceneName = (spId, k) => { const sc = GD.photo.scenes(spId)[k - 1]; return sc ? sc.name : ''; };
  UI.h = { ic, esc, starRow, when, sceneName, stg };      // 다른 파일(room.js)의 창에서 같은 모양을 쓴다
  function photoCover(spId) {
    const c = GD.photo.cover(spId); if (!c) return '';
    const src = GD.photo.img(c.id);
    return '<figure class="pcover">' + (src ? '<img src="' + src + '" alt="">' : '<i class="noimg">' + ic('cam') + '</i>') + '<figcaption>' + starRow(c.st, true) + (c.sc ? '<span>' + esc(sceneName(spId, c.sc)) + '</span>' : '') + '<span class="w">' + when(c) + '</span></figcaption></figure>';
  }
  function albumHtml() {
    const s = S(), P = GD.photo; dexZone = dexZone || s.zone; const z = GD.zone(dexZone), Z = s.z[dexZone];
    let h = viewTabs() + '<div class="dex-count">찍은 장면 ' + P.count() + ' / ' + P.total() + '</div>';
    // 렌즈: 가진 것은 눌러서 끼우고, 없는 것은 돈으로 산다
    h += '<div class="lensbar"><span class="k">' + ic('cam') + '렌즈</span>' + CFG.photo.lenses.map(l => {
      const has = P.has(l.id), cur = P.cur().id === l.id;
      return '<span class="lens' + (cur ? ' on' : '') + (has ? '' : ' no') + '"><b>' + esc(l.name) + '</b><i>' + l.zoom + '배</i>' + (has ? (cur ? '<em>끼움</em>' : '<button data-lens="' + l.id + '">끼우기</button>') : '<button data-buy="' + l.id + '"' + (s.money < l.cost ? ' class="poor" title="돈이 모자라요"' : '') + '>' + ic('coin') + l.cost + ' 사기</button>') + '</span>';
    }).join('') + '</div>';
    h += '<div class="ztab">' + GD.ZONES.map(o => '<span class="z-' + o.id + (o.id === dexZone ? ' on' : '') + (s.z[o.id] && s.z[o.id].open ? '' : ' lock') + '" data-z="' + o.id + '">' + ic(ZICON[o.id] || 'hex') + o.name + '</span>').join('') + '</div><div class="album">';
    z.species.forEach(sp => {
      const al = s.photo.alb[sp.id] || {}, st = SIM.stage(sp.id), met = st > 0 || s.met[sp.id], cov = P.cover(sp.id);
      h += '<div class="acard' + (met ? '' : ' unmet') + '" data-asp="' + sp.id + '" title="눌러서 도감 보기"><h4>' + esc(sp.name) + tierMark(sp) + (cov ? starRow(cov.st, true) : '') + '</h4><div class="aslots' + (al[0] ? ' four' : '') + '">';
      // 장면 없는 사진은 그 종의 가장 좋은 사진일 때만 남아 있다(표지). 그때만 넷째 칸으로 보인다
      for (const k of al[0] ? [1, 2, 3, 0] : [1, 2, 3]) {
        if (!k) { const r = al[0], src = P.img(r.id); h += '<div class="aslot on cov" title="장면 없는 사진 · ' + when(r) + '"><i class="ph">' + (src ? '<img src="' + src + '" alt="">' : ic('cam')) + '</i><span>그 밖</span>' + starRow(r.st, true) + '</div>'; continue; }
        const r = al[k], src = r && P.img(r.id), state = r ? 'on' : st >= k ? 'due' : 'off';
        h += '<div class="aslot ' + state + (cov && r && cov.id === r.id ? ' cov' : '') + '" title="' + GD.STG[k] + ' · ' + esc(sceneName(sp.id, k)) + (r ? ' · ' + when(r) : state === 'due' ? ' · 지금 찍을 수 있어요' : '') + '"><i class="ph">' + (src ? '<img src="' + src + '" alt="">' : r ? ic('cam') : '') + '</i><span>' + stg(k, r ? 'done' : state, true) + esc(sceneName(sp.id, k)) + '</span>' + (r ? starRow(r.st, true) : '') + '</div>';
      }
      h += '</div></div>';
    });
    h += '</div>' + fold('albumkey', '사진과 별', '<p>V로 사진기를 들고, 누르거나 Space로 찍어요. 별은 셋이에요. 알맞은 거리, 몸 전체가 담긴 구도, 그 단계에서만 보이는 몸짓.</p><p>이웃이 나를 알아채면 몸짓 별이 붙지 않아요. 놀라 달아나면 사진을 망쳐요. 종마다 가장 좋은 한 장이 도감 표지가 돼요.</p>', 'dexkey');
    return h;
  }
  let shotT = 0;
  GD.on('photo', o => {
    const box = $('shot'); clearTimeout(shotT);
    if (o.none) { box.classList.remove('on'); UI.toast('찍힌 이웃이 없어요', '이웃을 틀 안에 두고 찍어요.', 2600); return; }
    const sp = GD.SP[o.sp], k = o.kept;
    let line = o.ruined ? o.tip : !o.st ? (o.tip || '흐린 사진이에요') + '.' : k ? (k.first ? '사진첩에 넣었어요. 도감 표지가 됐어요.' : k.cover ? '도감 표지가 바뀌었어요.' : '사진첩에 넣었어요.') : '더 좋은 사진이 이미 있어요.';
    if (!o.ruined && o.st && o.st < 3 && o.tip) line = o.tip + '. ' + line;
    box.innerHTML = '<img src="' + o.big + '" alt=""><div class="cap"><b>' + esc(sp.name) + '</b>' + (o.scene ? '<span class="scn">' + stg(o.scene.stage, 'done', true) + esc(o.scene.name) + '</span>' : '') + starRow(o.ruined ? 0 : o.st) + '</div><small>' + esc(line) + '</small>';
    box.classList.add('on'); box.onclick = () => box.classList.remove('on');
    const fr = document.querySelector('#vf .fr'); if (fr) { fr.classList.remove('flash'); void fr.offsetWidth; fr.classList.add('flash'); }
    shotT = setTimeout(() => box.classList.remove('on'), 5200);
  });

  /* ================= 지도 ================= */
  function mapSvg() {
    const s = S(), RB = 100, SQ3 = Math.sqrt(3), pos = [[110, 110], [260, 110 + RB * SQ3 / 2], [410, 110], [560, 110 + RB * SQ3 / 2]];
    let g = '';
    GD.ZONES.forEach((z, i) => {
      const [cx, cy] = pos[i], Z = s.z[z.id], openZ = Z && Z.open, pts = H.corners(cx, cy, RB, true).map(p => p[0].toFixed(1) + ',' + p[1].toFixed(1)).join(' ');
      g += '<polygon points="' + pts + '" ' + (openZ ? 'fill="' + V.zoneColor[z.id] + '" ' : '') + 'class="' + (openZ ? '' : 'zlock ') + (z.id === s.zone ? 'zcur' : 'zoff') + '" stroke-width="' + (z.id === s.zone ? 4 : 1.5) + '"/>';
      if (openZ) {
        const rr = RB * .92 / (SQ3 * (Z.rings + .5)), k = rr / H.R;
        for (const key in Z.tiles) { const c = H.centerK(key), t = Z.tiles[key], wet = t === 'paddy' && Z.items[key] && Z.items[key].watergate; g += '<polygon points="' + H.corners(cx + c[0] * k, cy + c[1] * k, rr * .94, false).map(p => p[0].toFixed(1) + ',' + p[1].toFixed(1)).join(' ') + '" fill="' + (wet ? V.tile('paddy+watergate').sw : V.swatch(t)) + '"/>'; }
        for (const id in s.names) { const nm = s.names[id]; if (nm.zone !== z.id) continue; const c = H.centerK(nm.cell); g += '<circle cx="' + (cx + c[0] * k) + '" cy="' + (cy + c[1] * k) + '" r="4" class="spot" stroke-width="1.5"/>'; }
      } else g += '<text x="' + cx + '" y="' + (cy + 5) + '" text-anchor="middle" font-size="15" class="zname">' + z.name + '</text>';
    });
    return '<svg id="mapsvg" viewBox="0 0 670 310">' + g + '</svg>';
  }
  UI.map = function () {
    if (open || document.body.classList.contains('tut')) return;      // 지도는 첫 아침을 마친 둘째 날에 처음 보인다
    GD.emit('mapOpen');
    const s = S(); let cards = '';
    GD.ZONES.forEach((z, i) => {
      const Z = s.z[z.id], openZ = Z && Z.open, prev = GD.ZONES[i - 1], settled = z.hard.filter(sp => s.rec[sp.id] >= 3).length;
      let st;
      if (!z.ready) st = s.flags['opened_' + z.id] ? '열렸지만 내용 자료가 준비 중이에요' : '준비 중';
      else if (!openZ) st = prev.name + '에서 어려운 발길의 이웃 한 종이 깃들면 열려요';
      else st = (Z.done ? '완성했어요. 솟대가 섰어요. ' : '') + '깃든 어려운 발길 ' + settled + ' / ' + z.hard.length + (z.hasWalk ? '' : ' · 걷는 화면은 준비 중');
      const names = Object.keys(s.names).filter(id => s.names[id].zone === z.id).map(id => s.names[id].name);
      cards += '<div class="zcard z-' + z.id + (z.id === s.zone ? ' cur' : '') + '"><b>' + ic(ZICON[z.id] || 'hex') + z.name + (z.id === s.zone ? ' · 지금 여기' : '') + '</b>' + esc(st) + (names.length ? '<br>이름을 지은 자리: ' + esc(names.join(', ')) : '') + (openZ && z.id !== s.zone ? '<br><button data-go="' + z.id + '">이 구역으로 가기</button>' : '') + '</div>';
    });
    UI.modal((S().park || '깃들 보호구역') + ' 지도', mapSvg() + '<div class="zrow">' + cards + '</div><small>구역은 큰 육각형이고 서로 변을 맞대고 있어요. 그 안의 칸은 작은 육각형이에요. 붉은 점은 이름을 지은 자리예요. 날은 열린 구역 모두에서 같이 가요.</small>' + (GD.dev && GD.dev.on ? '<button class="mbtn b2" data-dev="open">개발용: 모두 열기</button>' : ''), [['닫기']], { wide: true });
    $('mb').onclick = e => {
      const go = e.target.dataset.go, dv = e.target.dataset.dev;
      if (go) { UI.close(); GD.goZone(go); }
      if (dv) { GD.dev.openAll(); UI.close(); UI.map(); }
    };
  };

  /* ================= 설정 ================= */
  UI.settings = function () {
    if (open) return;
    const s = S(), q = s.settings.quality, info = GD.contentInfo, ws = GD.w3.stats();
    const seg = (name, opts, cur) => '<span class="seg">' + opts.map(o => '<span class="' + (o[0] === cur ? 'on' : '') + '" data-' + name + '="' + o[0] + '">' + o[1] + '</span>').join('') + '</span>';
    const h = '<div class="set"><label>그래픽</label>' + seg('q', Object.keys(CFG.quality).map(k => [k, CFG.quality[k].name]), q)
      + '<div class="line">화면이 끊기면 낮음으로 바꿔 보세요. 바꾸면 화면을 다시 불러와요. 지금 초당 장면 수는 <b id="fpsnow">' + (GD.fps ? GD.fps.now : '') + '</b>이에요. 낮음은 그림자와 물 반사를 끄고 간단한 모형을 써요.</div>'
      + '<label>소리</label>' + seg('snd', [['on', '켜기'], ['off', '끄기']], s.settings.sound ? 'on' : 'off')
      + '<label>마우스로 둘러보는 빠르기</label>' + seg('look', [[.6, '느리게'], [1, '보통'], [1.5, '빠르게']], s.settings.look)
      + '<label>저장</label><div class="line">' + (GD.state.storageOk() ? '이 브라우저에 저절로 저장돼요. 새로 고쳐도 이어져요.' : '이 브라우저는 저장소를 쓸 수 없어요. 창을 닫으면 사라지니 파일로 내보내 두세요.') + '</div>'
      + '<button class="mbtn b2" data-act="export">파일로 내보내기</button><button class="mbtn b2" data-act="import">파일에서 불러오기</button><button class="mbtn b2" data-act="reset">처음부터 다시</button><input type="file" id="impf" accept=".json,application/json" style="display:none">'
      + '<label>이름</label><div class="line">지킴이 <input type="text" id="setKeeper" maxlength="10" style="width:120px;font-size:13px;padding:4px 8px" value="' + esc(s.keeper || '') + '"> 보호구역 <input type="text" id="setPark" maxlength="14" style="width:160px;font-size:13px;padding:4px 8px" value="' + esc(s.park || '') + '"> <button class="mbtn b2" data-act="names" style="margin:0;padding:5px 12px;font-size:13px">바꾸기</button></div>'
      + '<label>안내</label><div class="line">처음 온 사람을 위한 첫 아침 안내를 다시 볼 수 있어요. 지금 하던 판은 그대로 두고, 들녘의 새벽으로 돌아가 한 번 더 밟아요.</div><button class="mbtn b2" data-act="tut">첫 아침 다시 보기</button>'
      + '<label>이 데모에 대하여</label><div class="line">' + (FMon() ? '겨울 들녘 일곱 종의 올 가능성은 탐조 기록으로 배운 실제 모델이 판단해요. 나머지 구역은 아직 임시 규칙이에요.' : '예보는 모두 임시 규칙이에요. 실제 모델은 아직 연결하지 않았어요.') + ' 숫자는 모두 임시예요. 내용 자료: 구역 ' + info.zones.length + '곳, 이웃 ' + info.species + '종' + (info.stubs ? ' (자료 없는 종 ' + info.stubs + ')' : '') + '. 간단한 모형: ' + (window.GD_SIMPLE ? '있음' : '없음(임시 덩어리로 보여요)') + '.</div></div>';
    UI.modal('설정', h, [['닫기']]);
    $('mb').onclick = e => {
      const d = e.target.dataset;
      if (d.q && d.q !== s.settings.quality) { s.settings.quality = d.q; s.settings.autoChecked = true; GD.state.saveNow(); location.reload(); }
      else if (d.snd) { s.settings.sound = d.snd === 'on'; if (GD.audio) GD.audio.setMute(!s.settings.sound); GD.state.save(); UI.close(); UI.settings(); }
      else if (d.look) { s.settings.look = +d.look; GD.state.save(); UI.close(); UI.settings(); }
      else if (d.act === 'export') GD.state.exportFile();
      else if (d.act === 'import') $('impf').click();
      else if (d.act === 'names') { s.keeper = $('setKeeper').value.trim().slice(0, 10) || '지킴이'; s.park = $('setPark').value.trim().slice(0, 14) || '깃들 보호구역'; GD.state.saveNow(); UI.toast('이름을 바꿨어요', s.park + ' · 지킴이 ' + s.keeper); UI.dirty(); }
      else if (d.act === 'tut') { UI.close(); GD.tut.start(true); }
      else if (d.act === 'reset') { UI.close(); UI.modal('처음부터 다시 할까요', '지금까지의 땅, 도감, 돈, 자리의 이름이 모두 지워져요. 되돌릴 수 없어요.', [['지우고 처음부터', () => { GD.state.reset(); GD.state.saveNow(); location.reload(); }, true], ['그만두기', null, false, true]]); }
    };
    $('impf').onchange = e => { const f = e.target.files[0]; if (!f) return; const rd = new FileReader(); rd.onload = () => { try { GD.state.importText(rd.result); location.reload(); } catch (er) { UI.toast('불러오지 못했어요', er.message); } }; rd.readAsText(f); };
  };

  /* ================= 버튼과 키 ================= */
  UI.bind = function () {
    let from = 0; const seg = $('clk').querySelectorAll('i');
    CFG.phases.forEach((p, i) => { if (seg[i]) seg[i].style.width = Math.round((p.until - from) * 1000) / 10 + '%'; from = p.until; });
    $('bDex').onclick = UI.dex; $('bMap').onclick = UI.map; $('bSet').onclick = UI.settings;
    $('bMode').onclick = () => GD.toggleMode(); $('bSleep').onclick = () => UI.sleep(false);
    $('bSit').onclick = () => GD.walk.setSit(!GD.walk.sit);
    window.addEventListener('keydown', e => {
      if (e.target && e.target.tagName === 'INPUT') { if (e.code === 'Enter' && open) { const b = $('mbtn').firstElementChild; if (b) b.click(); } return; }
      if ($('intro').style.display !== 'none') return;
      if (open) { if (e.code === 'Escape') { const bs = $('mbtn').children; if (bs.length === 1 && bs[0].textContent === '닫기') UI.close(); } return; }
      if (/^(KeyR|KeyC|Escape)$/.test(e.code) && GD.room.key(e.code)) return;      // 집에 들어가고 나오기, 집 안에서 쉬기(room.js)
      if (GD.room.on && /^Key[FV]$|^Space$|^Digit/.test(e.code)) return;            // 집 안에서는 쌍안경, 사진기를 쓰지 않는다
      if (e.code === 'KeyM') GD.toggleMode();
      else if (e.code === 'KeyB') UI.dex();
      else if (e.code === 'KeyT') UI.map();
      else if (e.code === 'KeyZ') UI.sleep(false);
      else if (e.code === 'KeyC' && GD.view.mode === 'walk') GD.walk.setSit(!GD.walk.sit);
      else if (e.code === 'KeyF' && GD.view.mode === 'walk') GD.walk.setBinoc(!GD.walk.binoc);
      else if (e.code === 'KeyV' && GD.view.mode === 'walk') GD.walk.setCam(!GD.walk.cam);
      else if (e.code === 'Space' && GD.view.mode === 'walk' && GD.walk.cam) { e.preventDefault(); GD.photo.shoot(); }
      else if (/^Digit[1-3]$/.test(e.code) && GD.walk.cam) { const l = CFG.photo.lenses[+e.code.slice(5) - 1]; if (l && !GD.photo.use(l.id)) UI.toast(U.josa(l.name, '은/는') + ' 아직 없어요', '사진첩(P)에서 살 수 있어요.'); }
      else if (e.code === 'KeyP') UI.dex('album');
      else if (e.code === 'KeyN') { const s = S(); s.settings.sound = !s.settings.sound; if (GD.audio) GD.audio.setMute(!s.settings.sound); UI.toast(s.settings.sound ? '소리를 켰어요' : '소리를 껐어요'); }
    });
  };

  /* ================= 시작 화면 ================= */
  // 시작 화면: 제목과 부제, 시작하기. 새로 시작하면 이름 두 개를 짓는다(비워 두면 기본 이름).
  UI.intro = function (hasSave, onStart) {
    const box = $('introbtn'); box.innerHTML = '';
    const b = (label, fn, b2) => { const e = document.createElement('button'); e.textContent = label; if (b2) e.className = 'b2'; e.onclick = fn; box.appendChild(e); };
    const start = (fresh, names) => { $('intro').style.display = 'none'; document.body.classList.remove('pre'); SIM.paused = false; onStart(fresh, names); };
    const askNames = () => {
      $('introA').style.display = 'none'; $('introB').style.display = 'block'; $('nmKeeper').focus();
      const go = () => start(true, { keeper: $('nmKeeper').value.trim().slice(0, 10) || '지킴이', park: $('nmPark').value.trim().slice(0, 14) || '깃들 보호구역' });
      $('nmGo').onclick = go; $('nmKeeper').onkeydown = $('nmPark').onkeydown = e => { e.stopPropagation(); if (e.code === 'Enter') go(); };
    };
    if (hasSave) { const s = S(); b('이어서 하기', () => start(false)); let armed = false; b('처음부터 다시', e => { if (armed) { askNames(); return; } armed = true; e.target.textContent = '기록을 지우고 시작하려면 한 번 더 누르세요'; }, true); $('introsave').textContent = '저장된 기록: ' + (s.park ? s.park + ', ' : '') + s.year + '해째 ' + s.day + '일째, 돈 ' + s.money + '.'; }
    else { b('시작하기', askNames); $('introsave').textContent = GD.state.storageOk() ? '' : '이 브라우저는 저장소를 쓸 수 없어요. 설정에서 파일로 내보낼 수 있어요.'; }
  };
})();
