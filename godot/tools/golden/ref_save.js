/* 저장의 기준 값 (설계 9장: 웹 판에서 "파일로 내보내기"한 저장을 고도에서 그대로 불러옴).
     node godot/tools/golden/ref_save.js    -> godot/tests/fixtures/core/web_save.json, web_save_check.json
   들녘에서 각본대로(씨앗 3) 20일을 돌리며 날마다의 상태(sha256)를 적고, 그 뒤 내보낸 글(JSON.stringify(GD.S, null, 1))과,
   그 글을 불러와 하루를 더 간 뒤의 상태(sha256)를 적는다. 고도는 같은 글을 읽어 같은 상태가 되고, 하루 뒤도 같아야 한다. */
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const { load, REPO } = require('./web.js');
const sha = s => crypto.createHash('sha256').update(s).digest('hex');
const ctx = load(), GD = ctx.GD, SIM = GD.sim;
GD.state.save = GD.state.saveNow = () => true;
// 각본: 금본 비교의 사람이 하지 않는 일(꾸밈, 넓히기, 이름 짓기, 손님 받기, 아이템 거두기, 시간 흐름)까지 20일.
// 고도 쪽 tests/test_core_store.gd 의 _scenario 와 한 줄씩 같다
const h0 = GD.util.hashStr; GD.util.hashStr = s => h0(s + '#3');
GD.state.reset(); const S = GD.S; S.started = true; S.tut.done = true; S.keeper = '규원'; S.park = '깃들 들녘';
GD.ZONES.forEach(z => { if (S.z[z.id]) S.z[z.id].open = z.id === 'field'; });
SIM.startDay();
const Z = S.z.field, days = [];
const A = (key, tool) => SIM.apply('field', key, tool);
for (let d = 1; d <= 20; d++) {
  const res = [];
  if (Z.guest && Z.guest.state === 'waiting') res.push(SIM.answerGuest('field', d % 2 === 0));
  if (Z.intruder && d % 3 === 0) res.push(SIM.fixIntruder('field'));
  Z.trash.forEach((t, i) => { if (i % 2 === 0) SIM.pickTrash('field', i); });
  Z.traces.forEach((t, i) => SIM.findTrace('field', i));
  for (const ph of GD.CFG.phases) {
    S.clock = SIM.phaseStart(ph.id) + 1;
    for (const id of Object.keys(Z.here)) {
      if (SIM.canRecord('field', id)) { const o = SIM.record(id); res.push(o); if (o.k === 3) res.push(SIM.nameSpot(id, '터' + d)); }
      else if (SIM.visible('field', id)) SIM.watched(id);
    }
  }
  if (d === 2) SIM.ensureHere('field', 'wfgoose');
  if (d === 3) res.push(A('0,0', { t: 'tile', id: 'marsh' }), A('1,0', { t: 'tile', id: 'water' }), A('1,-1', { t: 'small' }), A('1,-1', { t: 'small' }));
  if (d === 4) res.push(A('2,-1', { t: 'decor', id: 'wall' }), A('2,-1', { t: 'decor', id: 'wall' }), A('-1,1', { t: 'tile', id: 'path' }), A('3,-3', { t: 'tile', id: 'water' }));
  if (d === 5) { S.clock = 0; SIM.resetPhase(); for (let i = 0; i < 15; i++) SIM.tick(30); res.push(SIM.phase().id, SIM.canSleep()); }
  if (d === 6) res.push(A('0,1', { t: 'item', id: 'watergate' }), A('2,0', { t: 'tile', id: 'water' }), A('-1,0', { t: 'tile', id: 'reedbed' }), A('0,1', { t: 'item', id: 'watergate' }), A('0,1', { t: 'item', id: 'watergate' }), A('0,1', { t: 'tile', id: 'grass' }));
  if (d === 7) res.push(A('0,-1', { t: 'item', id: 'sign' }), A('2,1', { t: 'item', id: 'rest' }));
  if (d === 9) res.push(SIM.expandCost('field'), SIM.expand('field'));
  if (d === 12 && GD.S.money > 20) res.push(A('0,2', { t: 'tile', id: 'water' }), A('-2,0', { t: 'tile', id: 'grass' }));
  if (d === 14) res.push(A('2,-2', { t: 'tile', id: 'greenhouse' }), A('2,-2', { t: 'tile', id: 'paddy' }));
  res.push(SIM.setZone('field'), SIM.guestHitPreview('field'));
  res.push(SIM.settlement());
  if (SIM.nextMorning() === 'yearEnd') { res.push(SIM.yearSummary()); SIM.newYear(); }
  days.push(sha(JSON.stringify({ res, S: GD.S })));
}
GD.util.hashStr = h0;
const pretty = JSON.stringify(GD.S, null, 1);
// 불러와 하루 더
GD.state.importText(pretty);
const loaded = JSON.stringify(GD.S);
SIM.watched('crane'); SIM.nextMorning();
const next = JSON.stringify(GD.S);
const F = path.join(REPO, 'godot', 'tests', 'fixtures', 'core');
fs.writeFileSync(path.join(F, 'web_save.json'), pretty);
fs.writeFileSync(path.join(F, 'web_save_check.json'), JSON.stringify({ days, loaded: sha(loaded), next: sha(next), year: GD.S.year, day: GD.S.day }, null, 1) + '\n');
console.log('썼음 web_save.json', pretty.length, '글자, 다음 날', GD.S.year + '해', GD.S.day + '일');
