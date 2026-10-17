'use strict';
const assert=require('node:assert/strict');
const {installSAOMD240PhotonTrace:install}=require('../client/saomd240_photon_observer.cjs');
const profile=require('../analysis/saomd240/photon-profile.json');
function harness({arch='arm',corrupt=false,failAt=-1}={}) {
  const attached=[],events=[],detached=[];
  function pointer(n) {return {add:x=>pointer(n+x), toString:()=>String(n),
    readByteArray(length) {
      const row=profile.find(r=>r.rva-1===n);
      const bytes=Buffer.from(row.prefix,'hex');if(corrupt)bytes[0]^=1;
      return Uint8Array.from(bytes).buffer;
    }};}
  const env={Process:{arch,pointerSize:arch==='arm'?4:8,
    getModuleByName:()=>({base:pointer(0),size:0x1600000})},send:e=>events.push(e),
    Interceptor:{attach(address,callbacks){
      if(attached.length===failAt)throw Error('simulated attach failure');
      attached.push(callbacks);return {detach:()=>detached.push(address)};
    }}};
  return {env,attached,events,detached};
}
for(const options of [{arch:'arm64'},{corrupt:true}]) {
  const h=harness(options);assert.throws(()=>install(profile,h.env));assert.equal(h.attached.length,0);
}
{
  const h=harness();assert.throws(()=>install(profile.slice(1),h.env));assert.equal(h.attached.length,0);
}
{
  const h=harness({failAt:3});assert.throws(()=>install(profile,h.env));assert.equal(h.detached.length,3);
}
{
  const h=harness(),session=install(profile,h.env);assert.equal(h.attached.length,7);
  const i=profile.findIndex(r=>r.name.includes('Client7connect'));
  const context={};const args=[{toString:()=> 'client-A'}];
  h.attached[i].onEnter.call(context,args);
  h.attached[i].onLeave.call(context,{toInt32:()=>1});
  assert.equal(h.events[1].accepted,true);assert.equal(h.events[1].client,'client-A');
  session.stop();assert.equal(h.detached.length,7);
}
console.log('PASS: architecture/prefix/completeness guards; rollback; event correlation; detach');
