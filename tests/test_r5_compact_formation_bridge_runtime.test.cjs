'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const vm=require('node:vm');

const REG=fs.readFileSync(path.join(__dirname,'..','client',
 'r5_compact_native_registry.js'),'utf8');
const BRIDGE=fs.readFileSync(path.join(__dirname,'..','client',
 'r5_compact_formation_bridge.js'),'utf8');

function harness(){
 const BASE=0x50000000,GAME=0x60000000;
 const H_F8=GAME+0xf8,H_110=GAME+0x110;
 const A_F8=0x61000000,A_110=0x62000000;
 const R1=0x63000000,R2=0x63000100;
 const ptrs=new Map([
  [H_F8,A_F8],[H_F8+8,A_F8+8],[A_F8,R1],
  [H_110,A_110],[H_110+8,A_110+8],[A_110,R2]
 ]);
 const ints=new Map();
 const hooks=new Map(),events=[];
 const pins=[
  [0x00ddac2c,0xa94fa809],[0x00ddac58,0xa9512809],
  [0x00ddac8c,0xd65f03c0],
  [0x00ddac90,0xa9bd57f6],[0x00ddacb8,0xa94fa668],
  [0x00ddace4,0xa9515a68],
  [0x00ddadb0,0xa9bd57f6],[0x00ddadd8,0xa94fa668],
  [0x00ddae04,0xa9515a68],
  [0x00ddaed0,0x9103e000],[0x00ddaed4,0xd65f03c0]
 ];
 for(const [r,w] of pins)ints.set(BASE+r,w>>>0);
 class P{
  constructor(n){this.n=n>>>0;}
  add(n){return new P(this.n+n);}
  sub(x){return new P(this.n-x.n);}
  isNull(){return this.n===0;}
  equals(x){return x instanceof P&&this.n===x.n;}
  toString(){return '0x'+this.n.toString(16);}
  toUInt32(){return this.n>>>0;}
  toInt32(){return this.n|0;}
  readPointer(){return new P(ptrs.get(this.n)??0);}
  readU32(){return (ints.get(this.n)??0)>>>0;}
  readS32(){return (ints.get(this.n)??0)|0;}
  writeS32(v){ints.set(this.n,v|0);}
 }
 const ptr=n=>new P(n);
 const sandbox={
  Process:{arch:'arm64',pointerSize:8,attachModuleObserver({onAdded}){
   onAdded({name:'libcocos2dcpp.so',size:40330480,base:ptr(BASE)});
   return {detach(){}};
  }},
  Module:{getGlobalExportByName(){return ptr(0x70000000);}},
  Memory:{allocUtf8String:s=>s},
  NativeFunction:function(){return (_pri,_tag,payload)=>{
   try{events.push(JSON.parse(payload));}catch(_){}
   return 0;
  }},
  Interceptor:{attach(address,callbacks){
   hooks.set(address.n,callbacks);
   return {detach(){hooks.delete(address.n);}};
  }},
  console:{log(){}},ptr
 };
 sandbox.globalThis=sandbox;
 const ctx=vm.createContext(sandbox);
 new vm.Script(REG).runInContext(ctx);
 new vm.Script(BRIDGE).runInContext(ctx);
 sandbox.SAOMDR5CompactNativeRegistry.publish([
  {masterId:11001,backendOwnedId:68996,localId:1},
  {masterId:524019,backendOwnedId:68997,localId:2},
  {masterId:777003,backendOwnedId:70005,localId:3},
  {masterId:777004,backendOwnedId:70010,localId:4}
 ],'test');
 // Two formation records spanning both vectors.
 // compact1, legacy Alice, legacy future3, empty, unknown, compact2
 for(const [off,val] of [[0x10,1],[0x14,68997],[0x18,70005],
   [0x1c,0],[0x20,55555],[0x24,2]])ints.set(R1+off,val);
 // future4 legacy plus already compact 3.
 for(const [off,val] of [[0x10,70010],[0x14,3],[0x18,0],
   [0x1c,0],[0x20,0],[0x24,0]])ints.set(R2+off,val);
 sandbox.SAOMDR5CompactFormationBridge.arm();
 return {BASE,GAME,H_F8,H_110,R1,R2,ptr,ints,hooks,events,
  bridge:sandbox.SAOMDR5CompactFormationBridge};
}
function field(h,r,o){return h.ints.get(r+o)??0;}

test('vector boundary canonicalizes all six fields across +f8 and +110',()=>{
 const h=harness();
 const cb=h.hooks.get(h.BASE+0x00ddaed0);assert.ok(cb);
 const state={context:{x0:h.ptr(h.GAME)}};
 cb.onEnter.call(state);
 cb.onLeave.call(state,h.ptr(h.H_F8));
 assert.equal(field(h,h.R1,0x10),1);
 assert.equal(field(h,h.R1,0x14),2);
 assert.equal(field(h,h.R1,0x18),3);
 assert.equal(field(h,h.R1,0x1c),0);
 assert.equal(field(h,h.R1,0x20),55555);
 assert.equal(field(h,h.R1,0x24),2);
 assert.equal(field(h,h.R2,0x10),4);
 assert.equal(field(h,h.R2,0x14),3);
 assert.equal(h.bridge.status().fieldsTranslated,3);
 assert.deepEqual(Array.from(h.bridge.status().gameApiFormationVectors),['0xf8','0x110']);
});

test('central lookup and get100/get200 boundaries normalize returned records generically',()=>{
 for(const rva of [0x00ddac2c,0x00ddac90,0x00ddadb0]){
  const h=harness(),cb=h.hooks.get(h.BASE+rva);assert.ok(cb);
  const state={context:{x0:h.ptr(h.GAME),w1:h.ptr(7)}};
  cb.onEnter.call(state);
  cb.onLeave.call(state,h.ptr(h.R1));
  assert.equal(field(h,h.R1,0x14),2);
  assert.equal(field(h,h.R1,0x18),3);
  // normalizeGameApi also covers alternate +0x110.
  assert.equal(field(h,h.R2,0x10),4);
 }
});

test('bridge never maps unknown IDs or changes already compact IDs',()=>{
 const h=harness(),cb=h.hooks.get(h.BASE+0x00ddaed0);
 const s={context:{x0:h.ptr(h.GAME)}};cb.onEnter.call(s);cb.onLeave.call(s,h.ptr(h.H_F8));
 assert.equal(field(h,h.R1,0x20),55555);
 assert.equal(field(h,h.R1,0x10),1);
 assert.equal(field(h,h.R1,0x24),2);
 assert.ok(h.events.some(e=>e.event==='formation-nonowned-or-unknown-id-left-unchanged'));
});
