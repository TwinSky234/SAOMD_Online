'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const source=fs.readFileSync(path.join(__dirname,'../client/r5_original_native_reader_source.js'),'utf8');
class Ptr{
 constructor(addr,data){this.addr=addr;this.data=data;}
 add(v){return new Ptr(this.addr+v,this.data);}
 sub(other){return new Ptr(this.addr-other.addr,this.data);}
 compare(other){return Math.sign(this.addr-other.addr);}
 toUInt32(){return this.addr>>>0;}
 isNull(){return this.addr===0;}
 equals(other){return this.addr===other.addr;}
 toString(){return '0x'+this.addr.toString(16);}
 readPointer(){return this.data.vector.get(this.addr)||new Ptr(0,this.data);}
 readS32(){return this.data.characters.get(this.addr-0x10)?.localId??-1;}
 readU32(){return this.data.words.get(this.addr)??0;}
}
function create(){
 const data={vector:new Map(),characters:new Map(),words:new Map(),attached:[]};
 const kirito=new Ptr(0x900000,data),asuna=new Ptr(0x910000,data);
 data.characters.set(kirito.addr,{localId:71,masterId:11001});
 data.characters.set(asuna.addr,{localId:72,masterId:12001});
 const begin=new Ptr(0x500000,data),end=begin.add(16),base=new Ptr(0x10000000,data);
 data.vector.set(begin.addr,kirito);data.vector.set(begin.addr+8,asuna);
 const env={globalThis:{},ptr:x=>new Ptr(x,data),
  Instruction:{parse:p=>({
   [0x11aa360]:{mnemonic:'ldp',opStr:'x21, x22, [x0]'},
   [0x11aa3e8]:{mnemonic:'sub',opStr:'x8, x22, x21'},
   [0x11aa3ec]:{mnemonic:'asr',opStr:'x8, x8, #3'},
   [0x11aa3f0]:{mnemonic:'stur',opStr:'x8, [x29, #-0x80]'}
  })[p.addr-base.addr]||{mnemonic:'unknown',opStr:''}},
  NativeFunction:function(){return arg=>data.characters.get(arg.addr-0x18)?.masterId??0;},
  Interceptor:{attach:(addr,callbacks)=>{
   const h={addr:addr.addr,callbacks,detached:false,detach(){this.detached=true;}};
   data.attached.push(h);return h;
  }}};
 vm.runInNewContext(source,env,{filename:'r5_native_reader_mock.js'});
 const api=env.globalThis.SAOMDR5OriginalNativeReader;
 for(const site of api.LEVEL_SITES)for(const [rva,word] of site.guard)data.words.set(base.addr+rva,word);
 return {api,base,begin,end,kirito,asuna,data,env};
}
const snapshot=(...items)=>({scope:'r5-validated-in-process-owned-snapshot',build:555,
 originalV05aVerifierPassed:true,count:items.length,formationRevision:1,
 entries:items.map(([master,backend,level])=>({masterId:master,backendOwnedId:backend,authoritativeLevel:level}))});
test('native scan distinguishes original Kirito local ID71 from master11001',()=>{
 const v=create(),scan=v.api.scanPinnedOriginalVector(v.base,v.begin,v.end);
 assert.equal(scan.count,2);
 assert.deepEqual(Array.from(scan.rows,r=>[r.localOwnedId,r.masterCharacterId]),[[71,11001],[72,12001]]);
 const index=v.api.makeAuthenticatedOwnerIndex(snapshot([11001,68996,1]),scan);
 assert.equal(index.count,1);assert.equal(index.globalOriginalCount,2);
 assert.equal(index.byLocalId.get(71).masterId,11001);
 assert.equal(index.byLocalId.get(71).authoritativeLevel,1);
 assert.equal(index.byLocalId.get(72),undefined);
});
test('first original UI site changes only Kirito Level register, not the underlying character object',()=>{
 const v=create(),scan=v.api.scanPinnedOriginalVector(v.base,v.begin,v.end);
 const index=v.api.makeAuthenticatedOwnerIndex(snapshot([11001,68996,1]),scan);
 v.api.attachLevelReturnOverlays(v.base,()=>index);
 assert.equal(v.data.attached.length,2);
 const first=v.data.attached[0];assert.equal(first.addr,v.base.addr+0x11aed34);
 const state={context:{x22:v.kirito,x0:v.env.ptr(70)}};
 first.callbacks.onEnter.call(state);
 assert.equal(state.context.x0.addr,1);
 assert.equal(v.data.characters.get(v.kirito.addr).localId,71);
 const unowned={context:{x22:v.asuna,x0:v.env.ptr(80)}};
 first.callbacks.onEnter.call(unowned);
 assert.equal(unowned.context.x0.addr,80);
});
test('second original Level display site uses x25, supports dynamically earned character',()=>{
 const v=create(),scan=v.api.scanPinnedOriginalVector(v.base,v.begin,v.end);
 const index=v.api.makeAuthenticatedOwnerIndex(snapshot([11001,68996,1],[12001,68997,7]),scan);
 v.api.attachLevelReturnOverlays(v.base,()=>index);
 const second=v.data.attached[1];assert.equal(second.addr,v.base.addr+0x11af8d8);
 const state={context:{x25:v.asuna,x0:v.env.ptr(80)}};
 second.callbacks.onEnter.call(state);
 assert.equal(state.context.x0.addr,7);
});
test('same local ID with a different pointer does not get somebody else’s level',()=>{
 const v=create(),scan=v.api.scanPinnedOriginalVector(v.base,v.begin,v.end);
 const index=v.api.makeAuthenticatedOwnerIndex(snapshot([11001,68996,1]),scan);
 v.api.attachLevelReturnOverlays(v.base,()=>index);
 const imposter=new Ptr(0x920000,v.data);v.data.characters.set(imposter.addr,{localId:71,masterId:11001});
 const state={context:{x22:imposter,x0:v.env.ptr(70)}};
 v.data.attached[0].callbacks.onEnter.call(state);
 assert.equal(state.context.x0.addr,70);
});
test('one changed original Level setter word stops both candidate hook installations',()=>{
 const v=create();v.data.words.set(v.base.addr+0x11aed40,0);
 assert.throws(()=>v.api.attachLevelReturnOverlays(v.base,()=>null),/opcode mismatch/);
 assert.equal(v.data.attached.length,0);
});
test('missing earned native model blocks owner registry; do not silently discard card',()=>{
 const v=create(),scan=v.api.scanPinnedOriginalVector(v.base,v.begin,v.end);
 assert.throws(()=>v.api.makeAuthenticatedOwnerIndex(snapshot([11001,68996,1],[99999,68997,7]),scan),/hydrate/);
});

test('R5 count hook changes ONLY scratch x8 at ASR, preserving original x21/x22 source vector pointers',()=>{
 const v=create(),scan=v.api.scanPinnedOriginalVector(v.base,v.begin,v.end);
 const index=v.api.makeAuthenticatedOwnerIndex(snapshot([11001,68996,1]),scan);
 const result=v.api.attachScopedCountOverlay(v.base,()=>index);
 assert.equal(result.handle.addr,v.base.addr+0x11aa3ec);
 const state={context:{x21:v.begin,x22:v.end,x8:v.env.ptr(16)}};
 result.handle.callbacks.onEnter.call(state);
 assert.equal(state.context.x8.addr,8); // original ASR #3 yields count ONE
 assert.equal(state.context.x21.addr,v.begin.addr);assert.equal(state.context.x22.addr,v.end.addr);
 assert.equal(result.allInventoryCountScreensCovered,false);
});
test('count overlay leaves native count unchanged on stale/mismatched authenticated global inventory',()=>{
 const v=create(),scan=v.api.scanPinnedOriginalVector(v.base,v.begin,v.end);
 const index=v.api.makeAuthenticatedOwnerIndex(snapshot([11001,68996,1]),scan);
 const result=v.api.attachScopedCountOverlay(v.base,()=>({...index,globalOriginalCount:952}));
 const state={context:{x21:v.begin,x22:v.end,x8:v.env.ptr(16)}};
 result.handle.callbacks.onEnter.call(state);
 assert.equal(state.context.x8.addr,16);
});
