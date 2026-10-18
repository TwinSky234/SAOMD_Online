'use strict';
const assert=require('node:assert/strict');
const {installNativePartyFrame}=require('../client/native_party_tick/install.js');
function fixture({badPrefix=false,reject=false,rejectBind=false,writeFails=false}={}){
  const base=0x10000000,calls=[],hooks=[],detaches=[],protections=[],writes=[];
  class Pointer {
    constructor(value){this.value=value;}
    add(n){return new Pointer(this.value+n);}
    isNull(){return this.value===0;}
    readPointer(){return new Pointer(0x50000000);}
    writePointer(value){if(writeFails)throw Error('write failed');writes.push(value);}
    readByteArray(){
      if(badPrefix)return Buffer.alloc(12);
      const entries=new Map([[0xd5c188,'f44fbea9fd7b01a9fd430091'],[0xb2c9d0,'f44fbea9fd7b01a9fd430091'],
        [0xba2194,'f657bda9f44f01a9fd7b02a9'],[0xb237b8,'f44fbea9fd7b01a9fd430091'],
        [0x1532404,'f44fbea9fd7b01a9fd430091'],[0x15324ec,'f44fbea9fd7b01a9fd430091'],[0x152edb4,'f44fbea9fd7b01a9fd430091'],
        [0x1532f48,'f44fbea9fd7b01a9fd430091'],[0x1532fb8,'f44fbea9fd7b01a9fd430091'],
        [0x1533028,'fc6fbaa9fa6701a9f85f02a9'],[0x15331e8,'fc6fbaa9fa6701a9f85f02a9'],
        [0x15333f4,'f657bda9f44f01a9fd7b02a9'],[0x15325d4,'f657bda9f44f01a9fd7b02a9'],
        [0x1532688,'f85fbca9f65701a9f44f02a9'],[0x1532674,'fd7bbfa9fd03009123560b94']]);
      if(entries.has(this.value-base))return Buffer.from(entries.get(this.value-base),'hex');
      return Buffer.from(this.value-base===0x15323f0?'fd7bbfa9fd030091a7020b94':'f85fbca9f65701a9f44f02a9','hex');
    }
  }
  const game={base:new Pointer(base)};
  const env={
    Process:{findRangeByAddress:()=>({protection:'r--'}),getModuleByName(name){assert.equal(name,'libsaomd_party_tick.so');return {getExportByName:name=>({name})};}},
    Memory:{protect(slot,size,mode){assert.equal(size,8);protections.push(mode);return true;}},
    Module:{load(){throw Error('Unsafe loader must not run');}},
    NativeFunction:function(symbol){return (...args)=>{calls.push({name:symbol.name,args});
      if(symbol.name==='st_configure_stack_failure')return new Pointer(0x60000000);
      return reject || rejectBind && symbol.name==='st_bind_renderer'?0:1;};},
    Interceptor:{
      replaceFast(){throw Error('Render replacement must not run');},
      attach(target,callbacks){assert.equal(target.value,base+0x152eb40);hooks.push(callbacks);return {detach(){detaches.push(target.value);}};}
    }
  };
  return {game,env,calls,hooks,detaches,protections,writes,base};
}
const bad=fixture({badPrefix:true});
assert.throws(()=>installNativePartyFrame(bad.game,bad.env,true));
assert.equal(bad.calls.length,0);assert.equal(bad.hooks.length,0);
const rejected=fixture({reject:true});
assert.throws(()=>installNativePartyFrame(rejected.game,rejected.env,true));
assert.equal(rejected.hooks.length,0);
const pass=fixture();installNativePartyFrame(pass.game,pass.env,true);
assert.equal(pass.calls[0].name,'st_configure_passthrough');
assert.equal(pass.calls[0].args[0].value,pass.base+0x15323f0);
const currentEnv={};pass.hooks[0].onEnter([currentEnv]);pass.hooks[0].onEnter([{}]);
assert.equal(pass.calls.filter(c=>c.name==='st_bind_renderer').length,1);
assert.equal(pass.calls.find(c=>c.name==='st_bind_renderer').args[0],currentEnv);
assert.equal(pass.calls.find(c=>c.name==='st_configure_renderer_init').args[0].value,pass.base+0x152eb40);
assert.deepEqual(pass.calls.find(c=>c.name==='st_configure_renderer_lifecycle').args.map(p=>p.value),
 [0x1532404,0x15324ec,0x152edb4].map(rva=>pass.base+rva));
assert.deepEqual(pass.calls.find(c=>c.name==='st_configure_renderer_input').args.map(p=>p.value),
 [0x1532f48,0x1532fb8,0x1533028,0x15331e8,0x15333f4,0x15325d4,0x1532688,0x1532674].map(rva=>pass.base+rva));
assert.equal(pass.detaches.length,0);
pass.hooks[0].onLeave();
assert.deepEqual(pass.detaches,[pass.base+0x152eb40]);
const refusedBind=fixture({rejectBind:true});
installNativePartyFrame(refusedBind.game,refusedBind.env,true);
refusedBind.hooks[0].onEnter([{}]);
refusedBind.hooks[0].onLeave();
assert.equal(refusedBind.detaches.length,1);
const trace=fixture(),tracer=installNativePartyFrame(trace.game,trace.env,true);
tracer.traceStackFailure(trace.game.base.add(0x247ff70),trace.game.base);
assert.deepEqual(trace.protections,['rw-','r--']);
assert.equal(trace.writes[0].value,0x60000000);
assert.equal(trace.calls.at(-1).args[0].value,0x50000000);
const writeFailure=fixture({writeFails:true}),failedTracer=installNativePartyFrame(writeFailure.game,writeFailure.env,true);
assert.throws(()=>failedTracer.traceStackFailure(writeFailure.game.base.add(0x247ff70),writeFailure.game.base),/write failed/);
assert.deepEqual(writeFailure.protections,['rw-','r--']);
const party=fixture();installNativePartyFrame(party.game,party.env,false);
assert.equal(party.calls[0].name,'st_configure');
assert.deepEqual(party.calls[0].args.map(p=>p.value),
  [0x15323f0,0xc9d434,0xc8a284,0xc8a300,0x2278718].map(x=>party.base+x));
assert.equal(party.calls[1].name,'st_configure_quest_context');
assert.deepEqual(party.calls[1].args.map(p=>p.value),[0xd5c188,0xb2c9d0,0xba2194,0xb237b8].map(x=>party.base+x));
console.log('PASS: Android-preloaded module, exact JNI guards, no render inline replacement, one current-env binding, explicit stage selection');
