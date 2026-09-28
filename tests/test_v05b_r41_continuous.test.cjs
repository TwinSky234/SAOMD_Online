'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const vm=require('node:vm');
const SRC=fs.readFileSync(path.join(__dirname,'../client/standalone_boot_v05b_r41_continuous.js'),'utf8');
const B=0x10000000, ACC=0xdda7f0, SIZE=40330480;
const SITES=[0xb5853c,0xb59460,0xcb0154,0xda8cc4,0xdac434,0xe90df0,
  0xe90fa0,0xe91590,0x11218c0,0x112c7dc,0x11a7f04,0x11a91fc,
  0x11aa35c,0x11ac684,0x11b4c40,0x11b8d88,0x11b8e70,0x11b9d94,
  0x13b709c,0x13b8930,0x13ba120];
function env({badAccessor=false,badSite=false,badSize=false,badTarget=false,arch='arm64'}={}){
  let clock=0,nextId=1;const timers=new Map(),logs=[],attached=[];
  const words=new Map([[ACC,badAccessor?0:0x91038000],[ACC+4,0xd65f03c0]]);
  for(const site of SITES){
    const imm=((ACC-site)/4)&0x03ffffff;
    words.set(site,(0x94000000|imm)>>>0);
  }
  if(badTarget)words.set(SITES[0],0x94000000);
  if(badSite)words.set(SITES[0],0xd65f03c0);
  class Ptr {
    constructor(v){this.v=v;}
    add(d){return new Ptr(this.v+d);}
    sub(other){return new Ptr(this.v-other.v);}
    compare(other){return this.v>other.v?1:this.v<other.v?-1:0;}
    toUInt32(){return this.v>>>0;}
    readU32(){if(!words.has(this.v-B))throw Error('Missing opcode '+(this.v-B).toString(16));return words.get(this.v-B);}
  }
  const observer={detach(){this.detached=true;}};
  const mock={
    Memory:{allocUtf8String(s){return {text:s};}},
    Module:{getGlobalExportByName(){return new Ptr(17);}},
    NativeFunction:function(){return (_lev,_tag,msg)=>{logs.push(msg.text);return 0;};},
    Process:{arch,pointerSize:8,attachModuleObserver({onAdded}){
      onAdded({name:'other.so',base:new Ptr(B),size:4});
      onAdded({name:'libcocos2dcpp.so',base:new Ptr(B),size:badSize?SIZE-4:SIZE});
      return observer;
    }},
    Interceptor:{attach(ptr,cb){const result={ptr,cb,detached:false,detach(){this.detached=true;}};attached.push(result);return result;}},
    setTimeout(fn,delay){const id=nextId++;timers.set(id,{time:clock+delay,fn});return id;},
    clearTimeout(id){timers.delete(id);},Date:{now:()=>clock},
    rpc:{exports:{}},console:{log:(x)=>logs.push(x)}
  };
  vm.runInNewContext(SRC,mock,{filename:'standalone_boot_v05b_r41_continuous.js'});
  function step(ms){
    const target=clock+ms;
    for(let n=0;n<1000;n++){
      let chosen=null;
      for(const [id,t] of timers)if(t.time<=target&&(!chosen||t.time<chosen.t.time))chosen={id,t};
      if(!chosen)break;
      timers.delete(chosen.id);clock=chosen.t.time;chosen.t.fn();
    }
    clock=target;
  }
  function events(name){return logs.filter(x=>x.includes('"event":"'+name+'"')).map(x=>JSON.parse(x.replace(/^.*?v0\.5b-r41 /,'').replace(/^SAOMD_R41 /,'')));}
  function call(site){
    const hook=attached.at(-1);
    assert(hook&&!hook.detached,'Probe must have an attached hook');
    hook.cb.onEnter.call({returnAddress:new Ptr(B+site+4)});
  }
  return {mock,step,events,call,logs,attached,observer,jump(ms){clock+=ms;}};
}

test('single hook continuously covers former sampling gaps and bin boundaries',()=>{
 const e=env();e.mock.rpc.exports.init('auto');e.call(SITES[8]);
 e.step(999);e.call(SITES[19]);e.step(1);e.call(SITES[8]);
 e.step(1500);e.call(SITES[14]);e.step(500);
 assert.equal(e.attached.length,1);assert.equal(e.attached[0].detached,false);
 assert.deepEqual(e.events('aggregate-bin').map(v=>v.observed),[2,1,1]);
 assert.equal(e.events('trace-started')[0].verifiedDirectCallers,21);
});
test('per-bin cap suppresses classification, total cap includes suppressed callbacks',()=>{
 const e=env();e.mock.rpc.exports.init('auto');
 for(let i=0;i<120000;i++)e.call(SITES[2]);
 const b=e.events('aggregate-bin')[0],f=e.events('trace-finished')[0];
 assert.equal(b.observed,2400);assert.equal(b.suppressed,117600);assert.equal(b.capped,true);
 assert.equal(f.reason,'total-call-cap');assert.equal(f.totalCalls,120000);
 assert.equal(f.totalClassified,2400);assert.equal(e.attached[0].detached,true);
 e.step(200000);assert.equal(e.events('trace-finished').length,1);
});
test('deadline flushes final bin, detaches exactly one hook and ends after 150 seconds',()=>{
 const e=env();e.mock.rpc.exports.init('auto');e.step(149500);e.call(SITES[0]);e.step(500);
 assert.equal(e.events('aggregate-bin').length,150);
 assert.equal(e.events('aggregate-bin').at(-1).observed,1);
 assert.equal(e.events('trace-finished')[0].elapsedMs,150000);
 assert.equal(e.events('trace-finished')[0].reason,'overall-time-cap');
 assert.equal(e.attached.length,1);assert.equal(e.attached[0].detached,true);
 assert.equal(e.observer.detached,true);
});
test('dispose flushes partial counts and is idempotent; init cannot restart',()=>{
 const e=env();e.mock.rpc.exports.init('auto');e.step(333);e.call(SITES[0]);
 e.mock.rpc.exports.dispose();e.mock.rpc.exports.dispose();e.mock.rpc.exports.init('auto');e.step(200000);
 assert.equal(e.events('aggregate-bin')[0].durationMs,333);
 assert.equal(e.events('trace-finished')[0].totalCalls,1);
 assert.equal(e.events('trace-finished').length,1);assert.equal(e.attached.length,1);
});
test('unknown and external returns emit categories without raw pointers or per-call logs',()=>{
 const e=env();e.mock.rpc.exports.init('auto');const n=e.logs.length;
 e.call(0x1200050);e.call(-10);assert.equal(e.logs.length,n);e.step(1000);
 assert.deepEqual(e.events('aggregate-bin')[0].sites.map(s=>s.site),['unrecognized-internal-return','external-return']);
 assert.ok(e.logs.every(x=>!x.includes('0x1000')&&!x.includes('Bearer')));
});
for(const options of [{badAccessor:true},{badSite:true},{badTarget:true},{badSize:true},{arch:'x64'}]){
 test('guard rejection before interception '+JSON.stringify(options),()=>{
  const e=env(options);e.mock.rpc.exports.init('auto');e.step(200000);
  assert.equal(e.attached.length,0);assert.equal(e.events('trace-unavailable').length,1);
  assert.equal(e.events('trace-finished').length,1);
 });
}
test('attach failure closes observer and never reports a populated bin',()=>{
 const e=env();e.mock.Interceptor.attach=()=>{throw Error('failure');};
 e.mock.rpc.exports.init('auto');e.step(200000);
 assert.equal(e.events('trace-finished')[0].reason,'hook-error');
 assert.equal(e.events('aggregate-bin').length,0);assert.equal(e.observer.detached,true);
});

test('callback deadline works when timer servicing is delayed',()=>{
 const e=env();e.mock.rpc.exports.init('auto');e.jump(150001);e.call(SITES[0]);
 assert.equal(e.events('trace-finished')[0].reason,'overall-time-cap');
 assert.equal(e.events('trace-finished')[0].totalCalls,0);
 assert.equal(e.attached[0].detached,true);
});
test('per-bin classification budget resets while the hook remains attached',()=>{
 const e=env();e.mock.rpc.exports.init('auto');
 for(let i=0;i<2405;i++)e.call(SITES[2]);e.step(1000);e.call(SITES[1]);e.step(1000);
 assert.deepEqual(e.events('aggregate-bin').map(b=>[b.observed,b.suppressed]),[[2400,5],[1,0]]);
 assert.equal(e.attached.length,1);assert.equal(e.attached[0].detached,false);
});
