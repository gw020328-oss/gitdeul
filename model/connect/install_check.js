// node model/connect/install_check.js : rules.js 를 실제로 읽고 GD 의 나머지는 흉내 내서, field_model.js 의 install 이 오류 없이 도는지 본다
const fs=require('fs'),path=require('path');
const ZT=[['paddy','논'],['marsh','습지'],['water','물'],['reedbed','갈대밭'],['grass','풀밭'],['wood','숲'],['house','집'],['greenhouse','비닐하우스']];
const zone={id:'field',aiDetail:'count',base:'grass',tiles:ZT.map(([id,name])=>({id,name,money:id==='greenhouse'})),items:[{id:'watergate',name:'물꼬',placeOn:['paddy']},{id:'sign',name:'푯말',placeOn:['*']}],smallOn:['paddy'],species:[]};
zone.tile={};zone.tiles.forEach(t=>zone.tile[t.id]=t);zone.item={};zone.items.forEach(i=>zone.item[i.id]=i);zone.paintTiles=zone.tiles.filter(t=>!t.money&&t.id!=='house');
globalThis.window=globalThis;
const josa=(w,p)=>{const c=w.charCodeAt(w.length-1)-0xac00,has=c>=0&&c%28>0;const [a,b]=p.split('/');return w+(has?a:b);};
globalThis.GD={CFG:{levelCut:[.4,.7]},util:{josa},LV:['낮음','보통','높음'],S:{traceRec:{},z:{}},zone:()=>zone,SP:{}};
['crane','stork','swan','kestrel','beangoose','wfgoose','mallard'].forEach(id=>{GD.SP[id]={id,zone:'field',name:id,tier:'hard',likes:[],dislikes:[]};zone.species.push(GD.SP[id]);});
eval(fs.readFileSync(path.join(__dirname,'..','..','demo','js','rules.js'),'utf8'));
eval(fs.readFileSync(path.join(__dirname,'..','export','student_field.js'),'utf8'));
eval(fs.readFileSync(path.join(__dirname,'field_model.js'),'utf8'));
const n={paddy:4,marsh:1,water:0,reedbed:0,grass:29,wood:2,house:1,greenhouse:0,'@watergate':1,'@sign':0,cells:37,sold:1,soldable:4,intruder:0};
for(const id of Object.keys(GD.SP)){const s=GD.rules.score(id,n),st=GD.rules.stayScore(id,n,'field');console.log(id,'score',s.toFixed(2),'stay',st.toFixed(2),'|',GD.rules.explain('field',id,n),'|',GD.rules.why(id,n),'|',GD.rules.parts(id,n));}
console.log('unknown', GD.rules.unknown('field', n), GD.rules.unknown('field', Object.assign({},n,{greenhouse:12,grass:17})));
