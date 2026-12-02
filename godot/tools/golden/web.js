/* 웹 판(game/demo/js)의 규칙을 화면 없이 불러온다. balance_sim.js 와 같은 차례와 같은 가짜 창을 쓴다.
   tools/golden 의 Node 스크립트들이 함께 쓴다. 웹 판은 읽기만 한다. */
const fs = require('fs'), path = require('path'), vm = require('vm');
const REPO = path.join(__dirname, '..', '..', '..');
const JS = path.join(REPO, 'game', 'demo', 'js');
const FILES = ['content_data.js', 'config.js', 'util.js', 'data_base.js', 'content.js', 'visuals.js', 'state.js', 'rules.js', 'student_field.js', 'field_model.js', 'sim.js'];

function load() {
  const store = {};
  const el = () => new Proxy({ style: {}, classList: { add() { }, remove() { }, toggle() { } }, dataset: {} }, { get: (t, k) => k in t ? t[k] : (() => el()) });
  const ctx = {
    console, setTimeout: () => 0, clearTimeout() { }, Math, JSON, Date, Object, Array,
    localStorage: { getItem: k => (k in store ? store[k] : null), setItem: (k, v) => { store[k] = String(v); }, removeItem: k => { delete store[k]; } },
    document: { getElementById: el, addEventListener() { }, hidden: false, createElement: el, body: el() },
    location: { hash: '' }, addEventListener() { }, name: ''
  };
  ctx.window = ctx; vm.createContext(ctx);
  for (const f of FILES) vm.runInContext(fs.readFileSync(path.join(JS, f), 'utf8'), ctx, { filename: f });
  return ctx;
}

// 실수의 64비트를 16진수로 (고도 Num.bits 와 같은 꼴, 큰 쪽이 앞)
const bits = x => { const b = new DataView(new ArrayBuffer(8)); b.setFloat64(0, x); return b.getBigUint64(0).toString(16).padStart(16, '0'); };

module.exports = { load, bits, REPO, JS };
