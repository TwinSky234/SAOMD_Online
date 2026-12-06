const {test} = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../client/scout_preview.js'), 'utf8');
function setup(live = null, historical = null) {
  const calls = [], replacements = new Map();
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
    readPointer() {return new Pointer(memory.get(this.n) || 0)}
    readU32() {return memory.get(this.n) || 0}
    replace(n) {this.n = n}
  }
  const ptr = n => new Pointer(n);
  const sandbox = {ptr, send: e => events.push(e),
    SAOMDNativeCodec: {create: () => ({})},
    SAOMDNativeLottery: {create: () => ({deliverList: (...args) => {calls.push(args); return args[2].length}})},
    NativeCallback: function(fn) {return fn},
    Interceptor: {replace(p, fn){replacements.set(p.n, fn)}, revert(){}, attach(p, h) {
      hooks.set(p.n, h); return {detach(){hooks.delete(p.n)}};
    }}
  };
  if (historical) sandbox.SAOMDHistoricalBanners = historical;
  if (live) {
    sandbox.SAOMDScoutLive = {create: () => live};
    if (live.registeredMode === true) sandbox.SAOMDR5RegisteredScoutMode = true;
  }
  vm.createContext(sandbox); vm.runInContext(source, sandbox);
  const preview = sandbox.SAOMDScoutPreview.install(ptr(0));
  memory.set(0x3000000, 0x3100000);
  memory.set(0x3100560, 0x16b0000);
  const find = hooks.get(0xfb0a40);
  const context = {returnAddress: ptr(0x11746fc)};
  find.onEnter.call(context); find.onLeave.call(context, ptr(0x3000000));
  return {hooks, events, ptr, preview, memory, calls, replacements};
}
test('touch setting is observed without mutation', () => {
  const {hooks, events, ptr} = setup();
  const hook = hooks.get(0x16af368);
  for (const [widget, caller, expected] of [
    [0x3000000, 0x1178f24, 0],
    [0x3001000, 0x1178f24, 0],
    [0x3000000, 0x1178f28, 0]
  ]) {
    const args = [ptr(widget), ptr(0)];
    hook.onEnter.call({returnAddress: ptr(caller)}, args);
    assert.equal(args[1].toInt32(), expected);
  }
  assert.equal(events.filter(e => e.event === 'scout-preview-touch-state').length, 1);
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

test('offline override requires character Scout, exact caller, and matching thread', () => {
  const {hooks, ptr, memory} = setup();
  const event = hooks.get(0xb238dc), offline = hooks.get(0xba3f5c);
  const eventContext = {threadId: 7};
  memory.set(0x4000020, 0x4100000);
  const check = (threadId, caller, expected) => {
    const context = {threadId, returnAddress: ptr(caller)}, result = ptr(1);
    offline.onEnter.call(context); offline.onLeave.call(context, result);
    assert.equal(result.toInt32(), expected);
  };
  check(7, 0xb23908, 1); // No active shop event.
  memory.set(0x4100024, 2);
  event.onEnter.call(eventContext, [ptr(0), ptr(0x4000000)]);
  check(7, 0xb23908, 0);
  check(8, 0xb23908, 1);
  check(7, 0xdce264, 1); // Driver selection remains offline.
  memory.set(0x4100024, 1); // Nested equipment event must not inherit override.
  event.onEnter.call(eventContext, [ptr(0), ptr(0x4000000)]);
  check(7, 0xb23908, 1);
  event.onLeave.call(eventContext);
  check(7, 0xb23908, 0);
  event.onLeave.call(eventContext);
  check(7, 0xb23908, 1);
  event.onEnter.call(eventContext, [ptr(0), ptr(0)]);
  check(7, 0xb23908, 1);
  event.onLeave.call(eventContext);
});

test('live wallet and Scout entry share one gate without bypassing the earlier restriction', () => {
  const {hooks, ptr, memory, events} = setup({walletGate: p => p.toInt32() === 0x117bb1c, dispose(){}});
  const event = hooks.get(0xb238dc), offline = hooks.get(0xba3f5c);
  memory.set(0x4000020, 0x4100000); memory.set(0x4100024, 2);
  event.onEnter.call({threadId:7}, [ptr(0), ptr(0x4000000)]);
  for (const [caller, expected] of [[0xb23908,0],[0x117bb1c,0],[0xdce264,1]]) {
    const frame={threadId:7,returnAddress:ptr(caller)}, value=ptr(1);
    offline.onEnter.call(frame); offline.onLeave.call(frame,value);
    assert.equal(value.toInt32(),expected);
  }
  const restriction=hooks.get(0xc8c7e0), frame={threadId:7,returnAddress:ptr(0xb238f8)}, value=ptr(1);
  restriction.onEnter.call(frame); restriction.onLeave.call(frame,value);
  assert.equal(value.toInt32(),1);
  assert.equal(events.at(-1).event,'scout-preview-entry-restriction');
  assert.equal(events.at(-1).blocked,true);
});

test('historical artwork preview delivers three entries and never routes a draw', () => {
  const banners=[{info:{id:556204}},{info:{id:556179}},{info:{id:556109}}];
  const s=setup(null,banners);
  s.replacements.get(0xdecce0)(s.ptr(1),105);
  assert.equal(s.calls[0][2],banners);
  assert.equal(s.events.at(-1).count,3);
  s.replacements.get(0xded2d8)(s.ptr(1),556204,1,2,0,0,s.ptr(0));
  assert.equal(s.events.at(-1).event,'scout-preview-draw-disabled');
});

test('Dream Stage is first and permanent with zero or many scheduled banners', () => {
  for(const count of [0,25]) {
    const live={refresh(){},decorateHistorical:entries=>entries,dispose(){}};
    const x=setup(live,Array.from({length:count},(_,i)=>({info:{id:600000+i}})));
    x.replacements.get(0xdecce0)(x.ptr(1),105);
    const entries=x.calls[0][2];
    assert.equal(entries.length,count+1);
    assert.equal(entries[0].info.id,555001);
    assert.equal(entries[0].info.name,'Dream Stage Collaboration');
    assert.deepEqual(Array.from(entries[0].price_list,p=>p.price),[25,275]);
  }
});
test('live historical entry routes only when backend capability enables it', () => {
  const runs=[];
  const live={walletGate:()=>false,dispose(){},refresh(){},
    decorateHistorical:entries=>entries,canDraw:id=>id===600000,
    run(...args){runs.push(args)}};
  const banners=[{info:{id:600000}},{info:{id:600001}}];
  const x=setup(live,banners);
  x.replacements.get(0xdecce0)(x.ptr(1),105);
  x.replacements.get(0xded2d8)(x.ptr(1),600000,1,2,0,0,x.ptr(0));
  assert.equal(runs.length,1);
  x.replacements.get(0xded2d8)(x.ptr(1),600001,1,2,0,0,x.ptr(0));
  assert.equal(runs.length,1);
  assert.equal(x.events.at(-1).reason,'historical-not-verified');
});

test('registered synchronous direct-JNI preview delivers all dynamic banners only once', () => {
  const entries=[
    {info:{id:555001,preview_image_path:'dream.jpg'}},
    {info:{id:720023,preview_image_path:'20023_scout_top.png'}},
    {info:{id:720091,preview_image_path:'20091_scout_top_s.png'}}
  ];
  const live={
    registeredMode:true,
    refreshAsync(_api,done){done(null,{scope:'ok'});return 1;},
    bannerEntries(){return entries;},
    canDraw(){return false;},
    walletGate(){return false;},
    dispose(){}
  };
  const x=setup(live);
  x.replacements.get(0xdecce0)(x.ptr(1),105);
  assert.equal(x.calls.length,1,'build555 must receive one initial list delivery');
  assert.equal(x.calls[0][2].length,3);
  assert.deepEqual(Array.from(x.calls[0][2],e=>e.info.id),[555001,720023,720091]);
  assert.equal(x.events.some(e=>e.event==='scout-r4-readonly-placeholder-delivered'),false);
});
