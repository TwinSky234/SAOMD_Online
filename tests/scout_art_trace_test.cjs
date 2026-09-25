const {test} = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../client/scout_art_trace.js'), 'utf8');
test('trace is gated, observes empty still selection, bounds failures and detaches', () => {
  const hooks = new Map(), events = []; let detached = 0;
  const context = {send:e=>events.push(e),
    Interceptor:{attach:(address, callbacks)=>{hooks.set(address,callbacks);return {detach(){detached++}}}},
    NativeFunction:function(){throw Error('private information must not enter logs')}};
  vm.createContext(context); vm.runInContext(source,context);
  const trace = context.SAOMDScoutArtTrace.install({add:n=>n});
  const hook = hooks.get(0x1166798), invocation = {};
  hook.onEnter.call(invocation,[]);hook.onLeave.call(invocation);
  assert.equal(events.length,0);
  trace.begin();
  assert.equal(events[0].event,'scout-art-trace-read-failed');
  const pointer = {sub:()=>({toInt32:()=>0})};
  const output = {readPointer:()=>pointer,add:()=>({readPointer:()=>pointer})};
  const frame = {context:{x8:output}};
  hook.onEnter.call(frame,[null,{toInt32:()=>3},{toInt32:()=>8}]);
  hook.onLeave.call(frame);
  assert.equal(events[1].event,'scout-art-still-selection');
  assert.equal(events[1].count,0);assert.equal(events[1].requested,8);
  for(let i=0;i<100;i++) trace.begin();
  assert.equal(events.length,80);
  assert.ok(!JSON.stringify(events).includes('private information'));
  trace.dispose();trace.dispose(); assert.equal(detached,2);
});
