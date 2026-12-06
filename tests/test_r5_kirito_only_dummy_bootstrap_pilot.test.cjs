'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const vm=require('node:vm');
const fs=require('node:fs');
const script=fs.readFileSync('client/r5_kirito_only_dummy_bootstrap_pilot.js','utf8');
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
function frida(overrides={},bootPlan=null){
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
   ptr, rpc:{exports:{}},console
 };
 if(bootPlan)sandbox.SAOMDR5BootOwnedProfileProvider={
  current(){return bootPlan;}
 };
 vm.runInNewContext(script,sandbox,{filename:'r5_kirito_only_dummy_bootstrap_pilot.js'});
 sandbox.rpc.exports.init('early');
 let lastLookupLocal=1;
 function lookup(master,originalResult=BASE+0x400000,returnSite=0x012be108){
   const h=hooks.get(BASE+0x00b31cf4);
   assert.ok(h,'original master lookup hook must exist');
   const stack=BASE+0x3500000;
   objects.set(stack+0x74,{s32:lastLookupLocal});
   const state={returnAddress:ptr(BASE+returnSite),context:{sp:ptr(stack)}};
   const result=ptr(originalResult);
   h.onEnter.call(state,[ptr(BASE+0x555),ptr(master)]);
   h.onLeave.call(state,result);
   lastLookupLocal=objects.get(stack+0x74)?.s32??lastLookupLocal;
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
 return {lookup,loopEnd,sampleAccessor,logs,hooks,api:sandbox.rpc.exports,ptr,
  get lastLookupLocal(){return lastLookupLocal;}};
}
test('original pinned selector/lookup and 21 getter callsites guard; scope only the original DummyDriver call',()=>{
 const r=frida();
 assert.equal(r.api.status().filterHookAttached,true);
 assert.equal(r.lookup(36011,12345,0x012be10c),12345,'wrong return site unchanged');
 assert.equal(r.lookup(36011,12345),0,'non-Kirito master is NULL only in original selector');
 assert.equal(r.lookup(STARTER,12345),12345);
 assert.equal(r.logs.some(x=>x.event==='filter-attached'),true);
 r.api.dispose();
 assert.equal(r.hooks.size,0);
});
test('genuine original 954-row sample becomes ONE Kirito; old 952 are not constructed',()=>{
 const r=frida();
 for(let n=0;n<953;n++){
   // Two original source master rows were already absent in build555.
   assert.equal(r.lookup(36011+n,n<2?0:BASE+0x430000),0);
 }
 assert.equal(r.lookup(STARTER,BASE+0x470000),BASE+0x470000);
 r.loopEnd();
 const summary=r.api.status().completedRun;
 assert.equal(summary.attempts,954);
 assert.equal(summary.starter,1);
 assert.equal(summary.skipped,953);
 assert.equal(summary.alreadyMissing,2);
 assert.equal(summary.forcedNull,951);
 assert.equal(summary.exactOriginalSourceShape,true);
 r.sampleAccessor();
 const observer=r.logs.find(x=>x.event==='shared-original-character-vector-read');
 assert.ok(observer);
 assert.equal(observer.siteRva,'0x11ac684');
 assert.equal(observer.globalNativeCount,1);
 assert.equal(observer.firstLocalId,1);
 assert.equal(observer.uniqueLocals,true);
 assert.equal(observer.expectedAuthenticatedOwnedCount,1);
 assert.equal(observer.authenticatedOwnedCountMatches,true);
 assert.equal(r.api.status().partyCompatibilityRecovery,false);
 assert.equal(r.api.status().kiritoLevelChangeApplied,false);
});
test('authenticated boot admits owned Alice through original constructor with compact native local ID',()=>{
 const plan={
  scope:'r5-authenticated-original-boot-plan-v1',build:555,complete:true,
  compatibilityMode:'compact-native-local-id-v1',
  entries:[
   {masterId:11001,backendOwnedId:68996,localId:1},
   {masterId:524019,backendOwnedId:68997,localId:2}
  ]
 };
 const r=frida({},plan);
 assert.equal(r.lookup(36011,BASE+0x430000),0);
 assert.equal(r.lookup(11001,BASE+0x470000),BASE+0x470000);
 assert.equal(r.lastLookupLocal,1);
 assert.equal(r.lookup(524019,BASE+0x480000),BASE+0x480000);
 assert.equal(r.lastLookupLocal,2);
 for(let n=0;n<951;n++)r.lookup(400000+n,n<2?0:BASE+0x490000);
 r.loopEnd();
 const summary=r.api.status().completedRun;
 assert.equal(summary.attempts,954);
 assert.equal(summary.accepted,2);
 assert.equal(summary.expectedAuthenticatedOwnedCount,2);
 assert.equal(summary.starter,1);
 assert.equal(summary.localWriteFailures,0);
 assert.equal(summary.wantedMissing,0);
 assert.equal(summary.authenticatedOwnedBoot,true);
 assert.equal(summary.exactOriginalSourceShape,true);
 assert.equal(r.logs.some(x=>x.event==='authenticated-original-boot-plan-ready'),true);
});

test('all other master lookup call sites preserve original return; wrong code fails closed',()=>{
 const r=frida({[0x012be10c]:0x00000000});
 assert.equal(r.api.status().filterHookAttached,false);
 assert.equal(r.hooks.size,0);
 assert.equal(r.logs.some(x=>x.event==='pilot-unavailable'),true);
});
test('repeated Kirito source entries fail exact 954-source proof rather than pretending screen acceptance',()=>{
 const r=frida();
 assert.equal(r.lookup(STARTER,BASE+0x470000),BASE+0x470000);
 assert.equal(r.lookup(STARTER,BASE+0x470000),0,'do not generate a second Kirito');
 r.loopEnd();
 assert.equal(r.api.status().completedRun.exactOriginalSourceShape,false);
 const before=r.logs.length;
 r.sampleAccessor();
 assert.equal(r.logs.length,before,'do not assert global proof from invalid source count');
});
test('a late attach without original constructor hits never reports one-Kirito success',()=>{
 const r=frida();
 r.sampleAccessor();
 assert.equal(r.api.status().completedRun,null);
 assert.equal(r.logs.some(x=>x.event==='shared-original-character-vector-read'),false);
});


test('authenticated compact roster rebuilds on a second full 954-row generation after battle',()=>{
 const plan={
  scope:'r5-authenticated-original-boot-plan-v1',build:555,complete:true,
  compatibilityMode:'compact-native-local-id-v1',
  entries:[
   {masterId:11001,backendOwnedId:68996,localId:1},
   {masterId:524019,backendOwnedId:68997,localId:2}
  ]
 };
 const r=frida({},plan);
 function fullPass(){
  assert.equal(r.lookup(36011,0),0);
  assert.equal(r.lookup(36012,0),0);
  for(let n=0;n<950;n++)assert.equal(r.lookup(400000+n,BASE+0x490000),0);
  assert.equal(r.lookup(11001,BASE+0x470000),BASE+0x470000);
  assert.equal(r.lastLookupLocal,1);
  assert.equal(r.lookup(524019,BASE+0x480000),BASE+0x480000);
  assert.equal(r.lastLookupLocal,2);
  r.loopEnd();
  return r.api.status().completedRun;
 }
 const first=fullPass();
 assert.equal(first.run,1);
 assert.equal(first.attempts,954);
 assert.equal(first.starter,1);
 assert.equal(first.accepted,2);
 assert.equal(first.exactOriginalSourceShape,true);
 const second=fullPass();
 assert.equal(second.run,2);
 assert.equal(second.attempts,954);
 assert.equal(second.starter,1);
 assert.equal(second.accepted,2);
 assert.equal(second.expectedAuthenticatedOwnedCount,2);
 assert.equal(second.localWriteFailures,0);
 assert.equal(second.wantedMissing,0);
 assert.equal(second.exactOriginalSourceShape,true);
});
