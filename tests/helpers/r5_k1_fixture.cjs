'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const vm=require('node:vm');
const fs=require('node:fs');

const BASE=0x50000000,SIZE=40330480,STARTER=11001;
const WORDS=new Map([
 [0x012be088,0x320003e1],[0x012be08c,0x97ffff54],
 [0x012be0f8,0xb94002bc],[0x012be100,0x2a1c03e1],
 [0x012be104,0x97e1cefc],[0x012be108,0xaa0003fa],
 [0x012be10c,0xb400597a],[0x012bec2c,0xb94077e8],
 [0x012bec30,0x11000508],[0x012bec34,0xb90077e8],
 [0x012bec38,0x910012b5],[0x012bec3c,0xeb1802bf],
 [0x012bec40,0x54ffa5c1],[0x012bec44,0x52800148],
 [0x00b31cf4,0xa9be4ff4],
 [0x00dda7f0,0x91038000],[0x00dda7f4,0xd65f03c0]
]);
const CALLERS=[
  0x00b5853c,0x00b59460,0x00cb0154,0x00da8cc4,0x00dac434,
  0x00e90df0,0x00e90fa0,0x00e91590,0x011218c0,0x0112c7dc,
  0x011a7f04,0x011a91fc,0x011aa35c,0x011ac684,0x011b4c40,
  0x011b8d88,0x011b8e70,0x011b9d94,0x013b709c,0x013b8930,
  0x013ba120
];
function bl(at,target){const diff=(target-at)/4;assert.equal(diff|0,diff);return (0x94000000|(diff&0x03ffffff))>>>0;}
function frida(script,overrides={}){
 const words=new Map(WORDS);
 words.set(0x012be104,bl(0x012be104,0x00b31cf4));
 words.set(0x012be08c,bl(0x012be08c,0x012bdddc));
 for(const at of CALLERS)words.set(at,bl(at,0x00dda7f0));
 for(const [at,value] of Object.entries(overrides))words.set(Number(at),value);
 const hooks=new Map(),logs=[],objects=new Map();
 class P{
   constructor(n){this.n=n;}
   add(x){return new P(this.n+x);}
   sub(o){return new P(this.n-o.n);}
   equals(o){return !!o&&this.n===o.n;}
   compare(o){return Math.sign(this.n-o.n);}
   toUInt32(){return this.n>>>0;}
   isNull(){return this.n===0;}
   readU32(){return words.get(this.n-BASE)??0;}
   readS32(){return objects.get(this.n)?.s32??0;}
   writeS32(v){const old=objects.get(this.n)||{};objects.set(this.n,{...old,s32:v|0});}
   readPointer(){return new P(objects.get(this.n)?.pointer??0);}
   replace(o){this.n=o.n;}
 }
 const ptr=n=>new P(n instanceof P?n.n:n);
 const sandbox={
   Process:{arch:'arm64',pointerSize:8,attachModuleObserver({onAdded}){
      onAdded({name:'libcocos2dcpp.so',size:SIZE,base:ptr(BASE)});
      return {detach(){}};
   }},
   Module:{getGlobalExportByName:()=>ptr(BASE+0x4500000)},
   Memory:{allocUtf8String:s=>s},
   NativeFunction:function(){return (_level,_tag,msg)=>{logs.push(JSON.parse(msg.slice(msg.indexOf('{'))));return 0;};},
   Interceptor:{attach(address,callbacks){hooks.set(address.n,callbacks);
      return {detach(){hooks.delete(address.n);}};}},
   ptr, rpc:{exports:{}},console:{log(...args){logs.push({text:args.join(' ')});}}
 };
 vm.runInNewContext(script,sandbox,{filename:'r5_kirito_only_dummy_bootstrap_pilot.js'});
 sandbox.rpc.exports.init('early');
 function lookup(master,originalResult=BASE+0x400000,returnSite=0x012be108){
   const h=hooks.get(BASE+0x00b31cf4);
   assert.ok(h,'original master lookup hook must exist');
   const stack=BASE+0x3500000;
   objects.set(stack+0x74,{s32:1});
   const state={returnAddress:ptr(BASE+returnSite),context:{sp:ptr(stack)}};
   const result=ptr(originalResult);
   h.onEnter.call(state,[ptr(BASE+0x555),ptr(master)]);
   h.onLeave.call(state,result);
   return result.n;
 }
 function loopEnd(){
   const h=hooks.get(BASE+0x012bec44);
   assert.ok(h);h.onEnter.call({});
 }
 function sampleAccessor(site=0x011ac684,count=1,localId=1){
   const header=BASE+0x3300000,array=BASE+0x3300100,character=BASE+0x3300200;
   objects.set(header,{pointer:array});
   objects.set(header+8,{pointer:array+count*8});
   objects.set(array,{pointer:character});
   objects.set(character+0x10,{s32:localId});
   const hook=hooks.get(BASE+0x00dda7f0);
   assert.ok(hook);
   const state={returnAddress:ptr(BASE+site+4)};
   hook.onEnter.call(state);
   hook.onLeave.call(state,ptr(header));
 }
 return {lookup,loopEnd,sampleAccessor,logs,hooks,api:sandbox.rpc.exports,ptr,sandbox};
}
module.exports={frida};
