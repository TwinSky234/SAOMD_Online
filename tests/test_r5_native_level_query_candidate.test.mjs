import {test} from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
const source=fs.readFileSync(new URL('../client/r5_native_level_query_candidate_source.js',import.meta.url),'utf8');
class P{
 constructor(n,owned){this.n=n;this.owned=owned;}
 add(i){return new P(this.n+i,this.owned);}
 sub(i){return new P(this.n-i,this.owned);}
 isNull(){return this.n===0;}
 equals(b){return this.n===b.n;}
 readS32(){return this.owned.get(this.n-0x10)?.local??-1;}
}
const setup=()=>{
 const owned=new Map([[0x500000,{local:71}],[0x510000,{local:72}]]);
 const calls=[];
 const ctx={globalThis:null,ptr:x=>new P(x,owned),
  Interceptor:{attach:(where,callbacks)=>{
   const handle={where:where.n,callbacks,detach(){}};
   calls.push(handle);return handle;
  }}};
 ctx.globalThis=ctx;
 vm.runInNewContext(source,ctx);
 return {candidate:ctx.SAOMDR5NativeLevelQueryCandidate,
  calls,owned,P:x=>new P(x,owned)};
};
test('global original getter hook is explicitly disabled without separate pinned getter body evidence',()=>{
 const h=setup();
 assert.equal(h.candidate.safeToEnableInAndroid,false);
 assert.equal(h.candidate.originalGetterBodyBytesInCurrentEvidence,false);
 assert.throws(()=>h.candidate.makeCandidate(h.P(0x10000000),()=>null),/unverified/);
 assert.equal(h.calls.length,0);
});
test('hypothetical pinned hook changes ONLY an exact server-owned native getter return, never char bytes',()=>{
 const h=setup(),kirito=h.P(0x500000),asuna=h.P(0x510000);
 const index={count:1,byLocalId:new Map([[71,{
  pointer:kirito,authoritativeLevel:1,masterId:11001}]])};
 const handle=h.candidate.makeCandidate(h.P(0x10000000),()=>index,{originalGetterBytesPinned:true});
 assert.equal(handle.where,0x10000000+0xb2d224);
 const state={},ret={value:70,replace:level=>{ret.value=level.n;}};
 handle.callbacks.onEnter.call(state,[kirito.add(0x70)]);
 handle.callbacks.onLeave.call(state,ret);
 assert.equal(ret.value,1);
 assert.equal(h.owned.get(kirito.n).local,71);
 const other={},asRet={value:80,replace:level=>{asRet.value=level.n;}};
 handle.callbacks.onEnter.call(other,[asuna.add(0x70)]);
 handle.callbacks.onLeave.call(other,asRet);
 assert.equal(asRet.value,80);
});
test('same local ID from a different native object pointer cannot borrow owner Level1',()=>{
 const h=setup(),kirito=h.P(0x500000),fake=h.P(0x520000);
 h.owned.set(fake.n,{local:71});
 const idx={count:1,byLocalId:new Map([[71,{pointer:kirito,authoritativeLevel:1}]])};
 const handle=h.candidate.makeCandidate(h.P(0x10000000),()=>idx,{originalGetterBytesPinned:true});
 const state={},ret={value:70,replace:lv=>{ret.value=lv.n;}};
 handle.callbacks.onEnter.call(state,[fake.add(0x70)]);
 handle.callbacks.onLeave.call(state,ret);
 assert.equal(ret.value,70);
});
test('missing authenticated owned index cannot override original getter result',()=>{
 const h=setup(),k=h.P(0x500000);
 const handle=h.candidate.makeCandidate(h.P(0x10000000),()=>null,{originalGetterBytesPinned:true});
 const state={},ret={value:70,replace:lv=>{ret.value=lv.n;}};
 handle.callbacks.onEnter.call(state,[k.add(0x70)]);
 handle.callbacks.onLeave.call(state,ret);
 assert.equal(ret.value,70);
});
test('no native character write, original global vector manipulation, or network code exists',()=>{
 const executable=source.replace(/\/\*[\s\S]*?\*\//g,'').replace(/\/\/[^\n]*/g,'');
 assert.doesNotMatch(executable,/writePointer|writeS32|writeU32|Memory\.protect|\/v1\/|fetch\s*\(|XMLHttpRequest/);
});
