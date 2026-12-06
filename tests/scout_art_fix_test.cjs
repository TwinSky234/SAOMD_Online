const {test} = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname,'../client/scout_art_fix.js'),'utf8');
function setup(available=true) {
 const hooks=new Map(), memory=new Map(), events=[], copies=[]; let next=0x3000000, detached=0;
 class P {
  constructor(n){this.n=n} add(n){return new P(this.n+n)} sub(p){return new P(this.n-p.n)}
  equals(p){return this.n===p.n} toInt32(){return this.n} toUInt32(){return this.n}
  writeByteArray(){} writeU64(n){memory.set(this.n,n)} writePointer(p){memory.set(this.n,p)}
  readPointer(){return memory.get(this.n)||new P(0)}
 }
 const alloc=n=>{const p=new P(next);next+=n+24;return p};
 const files=new P(100), vt=new P(200);memory.set(100,vt);memory.set(200+0xe8,new P(300));
 const context={ptr:n=>new P(n),send:e=>events.push(e),
  Memory:{alloc,allocUtf8String:s=>{const p=alloc(s.length+1);memory.set(p.n,s);return p}},
  Interceptor:{attach:(p,c)=>{hooks.set(p.n,c);return {detach(){detached++}}}},
  NativeFunction:function(p){
   if(p.n===0x152d564)return ()=>files;
   if(p.n===300)return ()=>available;
   if(p.n===0xc39804)return (v,s)=>{copies.push(memory.get(s.add(16).readPointer().n));memory.set(v.n+8,new P(copies.length*24))};
   throw Error('unexpected native function');
  }};
 vm.createContext(context);vm.runInContext(source,context);
 const fix=context.SAOMDScoutArtFix.install(new P(0));
 return {fix,hooks,events,copies,P,memory,detached:()=>detached};
}
test('variant fallback affects only active fixture master and verified Scout callers',()=>{
 const s=setup(), hook=s.hooks.get(0xfbacf4);
 const args=()=>[new s.P(36011),new s.P(0)]; let a=args();
 const frame={returnAddress:new s.P(0x114d340)};
 hook.onEnter.call(frame,a);assert.equal(a[1].n,0);
 s.fix.begin();hook.onEnter.call(frame,a);assert.equal(a[1].n,4);
 a=args();hook.onEnter.call({returnAddress:new s.P(123)},a);assert.equal(a[1].n,0);
 a=[new s.P(999),new s.P(0)];hook.onEnter.call(frame,a);assert.equal(a[1].n,0);
 s.fix.dispose();s.fix.dispose();assert.equal(s.detached(),2);
});
test('empty still vector receives requested copies, populated vectors are preserved',()=>{
 const s=setup();s.fix.begin();const hook=s.hooks.get(0x1166798);
 const frame={context:{x8:new s.P(500)}};
 hook.onEnter.call(frame,[null,null,new s.P(7)]);hook.onLeave.call(frame);
 assert.equal(s.copies.length,7);assert.ok(s.copies.every(p=>p.startsWith('images/quest/chapter/still/1001/')));
 hook.onLeave.call(frame);assert.equal(s.copies.length,7);
});
test('unavailable assets and excessive counts never allocate still entries',()=>{
 for(const [available,count] of [[false,7],[true,33]]) {
  const s=setup(available);s.fix.begin();const hook=s.hooks.get(0x1166798),frame={context:{x8:new s.P(500)}};
  hook.onEnter.call(frame,[null,null,new s.P(count)]);hook.onLeave.call(frame);
  assert.equal(s.copies.length,0);
 }
});
