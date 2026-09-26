const {test}=require('node:test'),assert=require('node:assert/strict');
const vm=require('node:vm'),fs=require('node:fs'),path=require('node:path');
function setup(){
 const hooks=new Map(),events=[];let detached=0;
 const ctx={send:e=>events.push(e),Interceptor:{attach:(p,h)=>{hooks.set(p,h);return {detach(){detached++}}}}};
 vm.createContext(ctx);vm.runInContext(fs.readFileSync(path.join(__dirname,'../client/scout_visual_trace.js'),'utf8'),ctx);
 return {api:ctx.SAOMDScoutVisualTrace,hooks,events,detached:()=>detached};
}
const ret=n=>({sub:()=>({toInt32:()=>n})});
const ptrString=s=>({readU8:()=>s.length*2,add:()=>({readUtf8String:()=>s})});
test('diagnostic paths exclude private filesystem paths and traversal',()=>{
 const {api}=setup();
 assert.equal(api.assetPath('images/character/a.png'),'images/character/a.png');
 for(const p of ['/sdcard/token.txt','images/character/../token','secret','x'.repeat(513)])
   assert.equal(api.assetPath(p),null);
});
test('reveal trace is gated by active master, exact caller, and bounded budget',()=>{
 const s=setup(),trace=s.api.install({add:x=>x});
 const hook=s.hooks.get(0xfbaf20),args=[{toUInt32:()=>16005}];
 const frame={returnAddress:ret(0x116587c),context:{x8:ptrString('images/character/a.png')}};
 hook.onEnter.call(frame,args);hook.onLeave.call(frame);assert.equal(s.events.length,0);
 trace.begin([16005]);
 for(let i=0;i<60;i++){hook.onEnter.call(frame,args);hook.onLeave.call(frame);}
 assert.equal(s.events.length,48);assert.equal(s.events[0].masterId,16005);
 trace.begin([26006]);hook.onEnter.call(frame,args);hook.onLeave.call(frame);assert.equal(s.events.length,48);
 trace.begin([16005]);frame.returnAddress=ret(123);hook.onEnter.call(frame,args);hook.onLeave.call(frame);
 assert.equal(s.events.length,48);trace.dispose();trace.dispose();assert.equal(s.detached(),2);
});
test('texture trace records only native Scout result swaps without changing arguments',()=>{
 const s=setup(),trace=s.api.install({add:x=>x});trace.begin([16005]);
 const hook=s.hooks.get(0x1544ad0),args=[null,null,ptrString('images/character/a.png')];
 const original=args[2];hook.onEnter.call({returnAddress:ret(0x1165a38)},args);
 assert.equal(args[2],original);assert.equal(s.events[0].event,'scout-reveal-texture-request');
 hook.onEnter.call({returnAddress:ret(123)},args);assert.equal(s.events.length,1);
});
