// 학생 모델 점검: node model/connect/check.js
// 1) 내보낸 나무가 파이썬과 같은 값을 내는가  2) 데모의 처음 땅과 몇 가지 판에서 점수, 단계, 아직 모름, 귀띔
const fs = require('fs'), path = require('path');
const EXP = path.join(__dirname, '..', 'export');
globalThis.GD_FIELD_MODEL = JSON.parse(fs.readFileSync(path.join(EXP, 'student_field.json'), 'utf8'));
require('./field_model.js'); const FM = globalThis.GD_FM, M = globalThis.GD_FIELD_MODEL;
const chk = JSON.parse(fs.readFileSync(path.join(EXP, 'student_check.json'), 'utf8'));
let worst = 0;
for (const id in chk.pred) chk.X.forEach((x, i) => { worst = Math.max(worst, Math.abs(FM.logit(id, x) - chk.pred[id][i])); });
console.log('파이썬과 JS 의 차이(가장 큰 것):', worst.toExponential(2));
const LV = ['낮음', '보통', '높음'], lv = s => s >= 0.7 ? 2 : s >= 0.4 ? 1 : 0;
const NAME = { paddy: '논', marsh: '습지', water: '물', reedbed: '갈대밭', grass: '풀밭', wood: '숲', house: '집', greenhouse: '비닐하우스' };
function board(o) { const n = Object.assign({ paddy: 0, marsh: 0, water: 0, reedbed: 0, grass: 0, wood: 0, house: 0, greenhouse: 0, '@watergate': 0, sold: 0, soldable: 0 }, o); n.cells = 0; for (const k in NAME) n.cells += n[k]; return n; }
const BOARDS = {
  '데모의 처음 땅 (풀밭 29, 논 4, 숲 2, 습지 1, 집 1)': board({ grass: 29, paddy: 4, wood: 2, marsh: 1, house: 1 }),
  '논이 넓은 들 (논 20, 풀밭 6, 숲 5, 물 2, 습지 1, 집 3)': board({ paddy: 20, grass: 6, wood: 5, water: 2, marsh: 1, house: 3 }),
  '물과 습지 (물 8, 습지 4, 갈대밭 2, 논 12, 풀밭 4, 숲 4, 집 3)': board({ water: 8, marsh: 4, reedbed: 2, paddy: 12, grass: 4, wood: 4, house: 3 }),
  '비닐하우스 많음 (비닐하우스 10, 논 12, 풀밭 8, 숲 4, 집 3)': board({ greenhouse: 10, paddy: 12, grass: 8, wood: 4, house: 3 }),
  '물만 (물 30, 풀밭 6, 집 1)': board({ water: 30, grass: 6, house: 1 })
};
const out = {};
for (const mode of ['core', 'landscape']) { FM.mode = mode; console.log('\n===== 판의 방식: ' + mode + ' ====='); out[mode] = {};
for (const [nm, n] of Object.entries(BOARDS)) {
  const di = FM.dissimilarity(n); console.log('\n' + nm + ' | 기록과의 거리 ' + di.toFixed(2) + ' (1을 넘으면 범위 밖)' + (FM.unknown(n) ? ' -> 아직 모름' : ''));
  out[mode][nm] = { distance: +di.toFixed(3), unknown: FM.unknown(n), species: {} };
  for (const id in M.species) {
    const s = FM.score(id, n), h = FM.hint(id, n);
    const ht = h ? (NAME[h.T] + ' ' + h.k + '칸 ' + (h.less ? '줄이면' : '더 두면') + ' ' + LV[h.L + 1] + ' (지역 뺀 모델 ' + h.agree + '/5 동의)') : (lv(s) === 2 ? '-' : '10칸 안에 길 없음');
    console.log('  ' + M.species[id].name.padEnd(5) + ' 점수 ' + s.toFixed(2) + ' ' + LV[lv(s)] + ' | ' + ht);
    out[mode][nm].species[M.species[id].name] = { score: +s.toFixed(3), level: LV[lv(s)], hint: ht };
  }
}
}
FM.mode = M.boardMode || 'core';
fs.writeFileSync(path.join(__dirname, '..', 'results', 'boards.json'), JSON.stringify(out, null, 1));
// 속도
const n = BOARDS[Object.keys(BOARDS)[0]]; let t = Date.now(); for (let i = 0; i < 2000; i++) FM.score('crane', n); const per = (Date.now() - t) / 2000;
t = Date.now(); for (const id in M.species) FM.hint(id, n); console.log('\n점수 한 번 ' + (per * 1000).toFixed(0) + 'µs, 7종 귀띔 찾기 ' + (Date.now() - t) + 'ms');
