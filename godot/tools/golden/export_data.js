/* 웹 판의 숫자와 바탕 자료를 JSON 으로 내보낸다 (설계 4장 1번. 일회용).
     node godot/tools/golden/export_data.js
   만드는 것 (godot/data/)
     config.json  웹 판 config.js 의 GD.CFG. 규칙의 기준이 고도로 넘어간 뒤로는 이 파일만 고친다
     words.json   config.js 의 낱말(GD.TIER, GD.LV, GD.STG 등)
     base.json    data_base.js 의 GD.BASE, content.js 의 구역 설정(ZCFG)과 꾸밈, visuals.js 의 칸 높이
   sync_data.py --js 가 부른다. 웹 판은 읽기만 한다. */
const fs = require('fs'), path = require('path');
const { load, REPO } = require('./web.js');
const GD = load().GD;
const OUT = path.join(REPO, 'godot', 'data');
const write = (name, obj) => { fs.writeFileSync(path.join(OUT, name), JSON.stringify(obj, null, 1) + '\n'); console.log('썼음', name); };

write('config.json', GD.CFG);
write('words.json', { TIER: GD.TIER, TIER_LINE: GD.TIER_LINE, LV: GD.LV, STG: GD.STG, TRACE: GD.TRACE, BASIS: GD.BASIS, KEEPER: GD.KEEPER });

// visuals.js 의 칸 생김새 가운데 규칙이 쓰는 높이만(물고기 칸 고르기). 이름 어림 목록은 정규식 글로
const vis = { WL: GD.vis.WL, h: {}, guess: [] };
for (const id in GD.vis.tiles) vis.h[id] = GD.vis.tiles[id].h;
const src = fs.readFileSync(path.join(REPO, 'game', 'demo', 'js', 'visuals.js'), 'utf8');
const m = src.match(/const GUESS = \[([\s\S]*?)\];/);
for (const g of m[1].matchAll(/\[\/([^/]+)\/, '([a-z]+)'\]/g)) vis.guess.push([g[1], g[2]]);
vis.fallbackH = 0.03;
write('base.json', {
  base: GD.BASE,
  zoneCfg: Object.fromEntries(GD.ZONES.map(z => [z.id, z.cfg])),
  decor: GD.DECOR,
  vis
});
