// 귀띔의 방향 점검 (12월 8일): node model/connect/hint_dirs.js <이름> [학생 JSON] [HIDE]
// 화면에 뜨는 말(넷 이상 동의한 귀띔, 없으면 "더 있으면 좋아요"와 "많아 꺼려요")이 문헌 방향과 맞는지 종마다, 땅마다 센다
// 판 모음: 실제 내륙 장소 400곳을 37칸으로 옮긴 판, 새 처음 땅(논 14, 숲 7, 풀밭 15, 집 1)에서 습지 0~4, 물 0~6, 갈대밭 0~2, 논 +0/4/8, 숲 -2/0/+2칸을 바꾼 판
// 나눔: 늘리라는 땅의 문헌 방향이 + 면 맞음, - 면 어긋남, 없으면 문헌없음. 줄이라는 땅은 반대
// HIDE: 나 안. 문헌 방향이 맞는 땅만 권함(늘림은 + 땅, 줄임은 - 땅)
const fs = require('fs'), path = require('path');
const NAME = process.argv[2] || 'now', JSONP = process.argv[3] || path.join(__dirname, '..', 'export', 'student_field.json'), HIDE = process.argv[4] === 'HIDE';
globalThis.GD_FIELD_MODEL = JSON.parse(fs.readFileSync(JSONP, 'utf8'));
require('./field_model.js'); const FM = globalThis.GD_FM, M = globalThis.GD_FIELD_MODEL;
const NM = { paddy: '논', marsh: '습지', water: '물', reedbed: '갈대밭', grass: '풀밭', wood: '숲', house: '집', greenhouse: '비닐하우스' };
const dirOf = (id, t) => M.species[id].dirs[M.tile2land[t]] || 0;
const cls = (id, t, add) => { const d = dirOf(id, t); return d === 0 ? '문헌없음' : ((d > 0) === add ? '맞음' : '어긋남'); };
const lv = s => s >= 0.7 ? 2 : s >= 0.4 ? 1 : 0;
if (HIDE) FM.litOnly = true;
const boards = [];
for (const b of JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'results', 'site_boards.json'), 'utf8'))) boards.push(Object.assign({ reedbed: 0, cells: 37 }, b));
const st = { paddy: 14, grass: 15, wood: 7, house: 1 };
for (let mm = 0; mm <= 4; mm++) for (let ww = 0; ww <= 6; ww++) for (let rr = 0; rr <= 2; rr++) for (const pp of [0, 4, 8]) for (const ff of [-2, 0, 2]) {
  if (mm + ww + rr > 8) continue;
  const b = { paddy: 14 + pp, grass: 15 - mm - ww - rr - pp - ff, wood: 7 + ff, marsh: mm, water: ww, reedbed: rr, house: 1, greenhouse: 0, cells: 37 };
  if (b.grass < 0 || b.wood < 0) continue; boards.push(b);
}
const res = { 판_수: boards.length, HIDE, 종: {} }; const tot = {};
for (const id of Object.keys(M.species)) {
  const C = { 맞음: 0, 어긋남: 0, 문헌없음: 0 }, per = {}, kinds = {}; let total = 0, empty = 0, hintN = 0;
  for (const b of boards) {
    if (FM.unknownSp(id, b) || lv(FM.score(id, b)) === 2) continue; total++;
    const h = FM.hint(id, b); let act = [];
    if (h && h.stable) { act = [[h.T, !h.less, '귀띔']]; hintN++; }
    else { const le = FM.lackAndExcess(id, b); if (le.lack) act.push([le.lack.T, true, '모자람']); if (le.excess) act.push([le.excess.T, false, '꺼림']); }
    if (!act.length) empty++;
    for (const [t, add, kind] of act) { const c = cls(id, t, add); C[c]++; const k = NM[t] + (add ? ' 늘림' : ' 줄임') + ' (' + c + ')'; per[k] = (per[k] || 0) + 1; kinds[kind] = (kinds[kind] || 0) + 1; }
  }
  const n = C.맞음 + C.어긋남 + C.문헌없음;
  const r = { '판(높음 아님, 모름 아님)': total, '뜬 말': n, ...C, '맞음_%': n ? Math.round(1000 * C.맞음 / n) / 10 : null, '귀띔(몇 칸까지)': hintN, '빈 판': empty, 종류: kinds, 땅별: Object.fromEntries(Object.entries(per).sort((a, b) => b[1] - a[1])) };
  res.종[M.species[id].name] = r; console.log(M.species[id].name, JSON.stringify(r));
  for (const k of ['판(높음 아님, 모름 아님)', '뜬 말', '맞음', '어긋남', '문헌없음', '귀띔(몇 칸까지)', '빈 판']) tot[k] = (tot[k] || 0) + r[k];
}
tot['맞음_%'] = Math.round(1000 * tot.맞음 / tot['뜬 말']) / 10; res.모두 = tot; console.log('모두', JSON.stringify(tot));
fs.writeFileSync(path.join(__dirname, '..', 'results', 'hint_dirs_' + NAME + '.json'), JSON.stringify(res, null, 1));
