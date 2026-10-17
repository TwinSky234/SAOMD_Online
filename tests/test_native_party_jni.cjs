'use strict';
const assert=require('node:assert/strict');
const {installNativePartyFrame}=require('../client/native_party_tick/install.js');
function fixture({badPrefix=false,reject=false}={}){
  const base=0x10000000,calls=[],hooks=[];
  class Pointer {
    constructor(value){this.value=value;}
    add(n){return new Pointer(this.value+n);}
    readByteArray(){
      if(badPrefix)return Buffer.alloc(12);
      return Buffer.from(this.value-base===0x15323f0?'fd7bbfa9fd030091a7020b94':'f85fbca9f65701a9f44f02a9','hex');
    }
  }
  const game={base:new Pointer(base)};
  const env={
    Process:{getModuleByName(name){assert.equal(name,'libsaomd_party_tick.so');return {getExportByName:name=>({name})};}},
    Module:{load(){throw Error('Unsafe loader must not run');}},
    NativeFunction:function(symbol){return (...args)=>{calls.push({name:symbol.name,args});return reject?0:1;};},
    Interceptor:{
      replaceFast(){throw Error('Render replacement must not run');},
      attach(target,callbacks){assert.equal(target.value,base+0x152eb40);hooks.push(callbacks);return {detach(){}};}
    }
  };
  return {game,env,calls,hooks,base};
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
assert.equal(pass.calls[1].args[0],currentEnv);
const party=fixture();installNativePartyFrame(party.game,party.env,false);
assert.equal(party.calls[0].name,'st_configure');
assert.deepEqual(party.calls[0].args.map(p=>p.value),
  [0x15323f0,0xc9d434,0xc8a284,0xc8a300,0x2278718].map(x=>party.base+x));
console.log('PASS: Android-preloaded module, exact JNI guards, no render inline replacement, one current-env binding, explicit stage selection');
