const {test} = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../client/scout_preview.js'), 'utf8');
function setup() {
  const hooks = new Map(), events = [], memory = new Map();
  class Pointer {
    constructor(n) {this.n = n}
    add(n) {return new Pointer(this.n + n)}
    sub(p) {return new Pointer(this.n - p.n)}
    equals(p) {return this.n === p.n}
    compare(p) {return Math.sign(this.n - p.n)}
    isNull() {return this.n === 0}
    toInt32() {return this.n | 0}
    toString() {return '0x' + this.n.toString(16)}
    readPointer() {return new Pointer(memory.get(this.n))}
  }
  const ptr = n => new Pointer(n);
  const sandbox = {ptr, send: e => events.push(e),
    SAOMDNativeCodec: {create: () => ({})},
    SAOMDNativeLottery: {create: () => ({deliverList: () => 1})},
    NativeCallback: function(fn) {return fn},
    Interceptor: {replace(){}, revert(){}, attach(p, h) {
      hooks.set(p.n, h); return {detach(){hooks.delete(p.n)}};
    }}
  };
  vm.createContext(sandbox); vm.runInContext(source, sandbox);
  const preview = sandbox.SAOMDScoutPreview.install(ptr(0));
  memory.set(0x3000000, 0x3100000);
  memory.set(0x3100560, 0x16b0000);
  const find = hooks.get(0xfb0a40);
  const context = {returnAddress: ptr(0x11746fc)};
  find.onEnter.call(context); find.onLeave.call(context, ptr(0x3000000));
  return {hooks, events, ptr, preview};
}
test('touch override affects only the captured Scout widget at the footer setup call', () => {
  const {hooks, events, ptr} = setup();
  const hook = hooks.get(0x16af368);
  for (const [widget, caller, expected] of [
    [0x3000000, 0x1178f24, 1],
    [0x3001000, 0x1178f24, 0],
    [0x3000000, 0x1178f28, 0]
  ]) {
    const args = [ptr(widget), ptr(0)];
    hook.onEnter.call({returnAddress: ptr(caller)}, args);
    assert.equal(args[1].toInt32(), expected);
  }
  assert.equal(events.filter(e => e.event === 'scout-preview-touch-enabled').length, 1);
});
test('scene gate is observed without bypassing it; hooks detach on cleanup', () => {
  const {hooks, events, ptr, preview} = setup();
  const gate = hooks.get(0xe80e30), context = {};
  gate.onEnter.call(context, [ptr(23)]);
  gate.onLeave.call(context, ptr(0));
  assert.equal(events.at(-1).event, 'scout-preview-scene-gate');
  assert.equal(events.at(-1).allowed, false);
  preview.dispose();
  assert.equal(hooks.size, 0);
});
