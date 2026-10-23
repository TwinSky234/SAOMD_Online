import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import {planOwnedNativeRoster} from '../client/r5_owned_native_roster_plan.mjs';

// This is an OFF-DEVICE model of the exact pinned original C++ entrypoints.
// It exercises actual addon hook control flow, constructor, protected readback,
// authenticated epoch, and original vector append. It is NOT ARM64 execution.
const SOURCE=fs.readFileSync('client/r5_owned_native_append_source.js','utf8');
const BASE=0x50000000,SIZE=40330480,STARTER=11001;
const bl=(site,target)=>(0x94000000|(((target-site)/4)&0x03ffffff))>>>0;
function model(){
 const mem=new Map(),ints=new Map(),bytes=new Map(),characters=new Map();
 const hooks=new Map(),events=[],readbacks=[],knownMasters=new Set([11001,12001,13001]);
 const wordMap=new Map();
 const pinned=SOURCE.slice(SOURCE.indexOf('const PIN='),SOURCE.indexOf('const TAG='));
 for(const match of pinned.matchAll(/\[(0x[\da-f]+),(0x[\da-f]+)\]/g))
  wordMap.set(Number(match[1]),Number(match[2])>>>0);
 const CHARACTER_READERS=[
  0x00b5853c,0x00b59460,0x00cb0154,0x00da8cc4,0x00dac434,
  0x00e90df0,0x00e90fa0,0x00e91590,
  0x011218c0,0x0112c7dc,0x011a7f04,0x011a91fc,0x011aa35c,
  0x011ac684,0x011b4c40,0x011b8d88,0x011b8e70,0x011b9d94,
  0x013b709c,0x013b8930,0x013ba120
 ];
 for(const at of CHARACTER_READERS)wordMap.set(at,bl(at,0xdda7f0));
 for(const [at,target] of [
  [0xe24f58,0x96eb50],[0xe24f68,0xb94afc],
  [0xe25044,0xc83084],[0xe250d8,0xc6f510],[0xe250e4,0xc70dd4]
 ])wordMap.set(at,bl(at,target));
 const HEADER=BASE+0x3200000,DATA=BASE+0x3300000,ONE=BASE+0x3100000;
 const HEADER2=BASE+0x3240000,DATA2=BASE+0x3340000,ONE2=BASE+0x3140000;
 const allowedHeaders=new Set([HEADER,HEADER2]);
 const SCOUT_VTABLE=BASE+0x21dce98,DUMMY_VTABLE=BASE+0x21dc850;
 const SETTER=BASE+0x1777000,MAP=BASE+0x4100000;
 let nextChar=BASE+0x3110000,nextAlloc=BASE+0x4600000,nativeWrites=0,currentThread=10179;
 const ptrs=new Map([[HEADER,DATA],[HEADER+8,DATA+8],
  [DATA,ONE],[ONE,DUMMY_VTABLE],
  [BASE+0x2489528,BASE+0x21dce88],
  [BASE+0x2487900,BASE+0x1d5c034],
  [SCOUT_VTABLE+0x10,SETTER]]);
 characters.set(ONE,{localId:1,masterId:STARTER,level:70,
  owner:[1,2,3,4,0,0,0,0],vtable:DUMMY_VTABLE});
 bytes.set(ONE+0x68,[1,2,3,4,0,0,0,0]);
 class P{
  constructor(n){this.n=n;}
  toString(){return '0x'+this.n.toString(16);}
  add(n){return new P(this.n+n);}
  sub(x){return new P(this.n-x.n);}
  equals(x){return x instanceof P&&this.n===x.n;}
  compare(x){return Math.sign(this.n-x.n);}
  isNull(){return this.n===0;}
  toUInt32(){return this.n>>>0;}
  readU32(){return wordMap.get(this.n-BASE)??ints.get(this.n)??0;}
  readS32(){return characters.get(this.n-0x10)?.localId??ints.get(this.n)??0;}
  writeS32(n){const c=characters.get(this.n-0x10);if(c)c.localId=n;else ints.set(this.n,n);}
  readPointer(){return new P(ptrs.get(this.n)??0);}
  writePointer(p){ptrs.set(this.n,p.n);}
  readByteArray(len){return Uint8Array.from(bytes.get(this.n)??Array(len).fill(0)).buffer;}
  writeByteArray(buffer){bytes.set(this.n,Array.from(new Uint8Array(buffer)));}
 }
 const ptr=n=>new P(n instanceof P?n.n:n);
 const bridge={armed:false,disposed:false,frame:null,onInvalidated:null,onEvent:null,seq:0,
  install(invalidate,log){this.armed=true;this.onInvalidated=invalidate;this.onEvent=log;},
  current(){return this.frame;},
  publish(snapshot){
   if(this.onInvalidated)this.onInvalidated();
   this.frame={epoch:++this.seq,snapshot};
   if(this.onEvent)this.onEvent('validated-original-owned-snapshot',{});
  },
  dispose(){this.disposed=true;this.armed=false;this.frame=null;}
 };
 const env={
  planOwnedNativeRoster,validateR5Snapshot(){},SAOMDR5OriginalVerifierBridge:bridge,
  SAOMDR5ScoutNativeReadbackConsumer(value){readbacks.push(value);return true;},
  SAOMDR5ScoutRecoveryNativeReadbackConsumer(value){readbacks.push(value);return true;},
  Process:{arch:'arm64',pointerSize:8,getCurrentThreadId:()=>currentThread,attachModuleObserver({onAdded}){
   onAdded({name:'libcocos2dcpp.so',size:SIZE,base:ptr(BASE)});
   return {detach(){}};
  }},
  Module:{getGlobalExportByName:()=>ptr(BASE+0x4500000)},
  Memory:{
   allocUtf8String:s=>s,
   alloc(n){const address=nextAlloc;nextAlloc+=n+16;return ptr(address);}
  },
  NativeFunction:function(address){
   const va=address.n-BASE;
   switch(va){
    case 0x4500000:return (_priority,_tag,message)=>{
     const body=message.slice(message.indexOf('{'));
     events.push(JSON.parse(body));return 0;};
    case 0x96eb50:return (_size,_nothrow)=>{
     const p=nextChar;nextChar+=0x2000;
     characters.set(p,{localId:0,masterId:0,level:1,
      vtable:0,owner:[0,0,0,0,0,0,0,0]});
     return ptr(p);
    };
    case 0xb94afc:return p=>{
     characters.get(p.n).vtable=SCOUT_VTABLE;
     ptrs.set(p.n,SCOUT_VTABLE);
    };
    case 0xba2194:return ()=>ptr(BASE+0x100000);
    case 0xb31cf4:return (_db,master)=>ptr(
     knownMasters.has(master)?BASE+0x200000+master:0);
    case 0xb2c9d0:return field=>characters.get(field.n-0x18)?.masterId??0;
    case 0xb2d224:return field=>characters.get(field.n-0x70)?.level??0;
    case 0xc6f510:return (character,level)=>{
     characters.get(character.n).level=level;nativeWrites++;
    };
    case 0xc70dd4:return (character,mapPtr)=>{
     const body=mem.get(mapPtr.n);
     if(!body)throw Error('hydrator received no original map');
     const row=characters.get(character.n);
     row.localId=body.id;row.masterId=body.master_character_id;
     row.level=body.level;nativeWrites++;
    };
    case 0xc83084:return (header,holder)=>{
     assert.ok(allowedHeaders.has(header.n),'original GameApi header scope');
     const baseData=ptrs.get(header.n);
     const count=(ptrs.get(header.n+8)-baseData)/8;
     const candidate=ptrs.get(holder.n);
     assert.ok(characters.has(candidate),'append original constructed character');
     ptrs.set(baseData+count*8,candidate);
     ptrs.set(header.n+8,baseData+(count+1)*8);
     nativeWrites++;
    };
    default:
     if(address.n===SETTER)return (character,master)=>{
      characters.get(character.n).masterId=master;
     };
     throw Error('unexpected native RVA 0x'+va.toString(16));
   }
  },
  Interceptor:{attach(address,callbacks){
   hooks.set(address.n,callbacks);
   return {detach(){hooks.delete(address.n);}};
  }},
  SAOMDNativeCodec:{create(){return {withMap(body,fn){
   mem.set(MAP,body);return fn(ptr(MAP));
  }};}},
  ptr,console:{log(msg){events.push({text:msg});}}
 };
 env.globalThis=env;
 const context=vm.createContext(env);
 vm.runInContext('let base=ptr('+BASE+'); let lastComplete={run:1,exactOriginalSourceShape:true,starter:1};',context);
 vm.runInContext(SOURCE,context);
 const addon=env.SAOMDR5OwnedNativeHydrator;
 addon.armNative();addon.armBridge();
 function visitOriginalGetter(siteRva=0x11ac684,whichHeader=HEADER){
  assert.ok(CHARACTER_READERS.includes(siteRva));
  assert.ok(allowedHeaders.has(whichHeader));
  const h=hooks.get(BASE+0xdda7f0);
  assert.ok(h,'original getter observer attached');
  const state={returnAddress:ptr(BASE+siteRva+4)};
  h.onEnter.call(state);
  h.onLeave.call(state,ptr(whichHeader));
 }
 const visitMemberSelection=()=>visitOriginalGetter(0x11ac684);
 const roster=(whichHeader=HEADER)=>{
  const baseData=ptrs.get(whichHeader);
  return Array.from({length:(ptrs.get(whichHeader+8)-baseData)/8},(_,i)=>{
   const address=ptrs.get(baseData+i*8);
   return {address,...characters.get(address)};
  });
 };
 function simulateSecondOriginalDummyDriverPass(){
  // A separate original GameApi, still in the SAME process/verified epoch,
  // generates Kirito local1/Level70 from its own second 954-row K1 pass.
  ptrs.set(HEADER2,DATA2);ptrs.set(HEADER2+8,DATA2+8);
  ptrs.set(DATA2,ONE2);ptrs.set(ONE2,DUMMY_VTABLE);
  characters.set(ONE2,{localId:1,masterId:STARTER,level:70,
   owner:[1,2,3,4,0,0,0,0],vtable:DUMMY_VTABLE});
  bytes.set(ONE2+0x68,[1,2,3,4,0,0,0,0]);
  vm.runInContext('lastComplete={...lastComplete,run:lastComplete.run+1};',context);
  return HEADER2;
 }
 function simulateOriginalScoutAppend(localId,masterId,level){
  const baseData=ptrs.get(HEADER);
  const count=(ptrs.get(HEADER+8)-baseData)/8;
  const address=nextChar;nextChar+=0x2000;
  characters.set(address,{localId,masterId,level,
   owner:[1,2,3,4,0,0,0,0],vtable:SCOUT_VTABLE});
  bytes.set(address+0x68,[1,2,3,4,0,0,0,0]);
  ptrs.set(address,SCOUT_VTABLE);
  ptrs.set(baseData+count*8,address);
  ptrs.set(HEADER+8,baseData+(count+1)*8);
  return ptr(address);
 }
 function mirrorCurrentRosterToUnobservedScoutApi(){
  const rows=roster(HEADER);
  ptrs.set(HEADER2,DATA2);ptrs.set(HEADER2+8,DATA2+rows.length*8);
  rows.forEach((row,i)=>ptrs.set(DATA2+i*8,row.address));
  return HEADER2;
 }
 return {bridge,addon,roster,visitMemberSelection,visitOriginalGetter,
  scoutApi:ptr(HEADER-0xe0),unobservedApi:ptr(HEADER2-0xe0),
  setThread(n){currentThread=n;},
  simulateSecondOriginalDummyDriverPass,mirrorCurrentRosterToUnobservedScoutApi,
  simulateOriginalScoutAppend,events,readbacks,characters,ptrs,
  setReadbackConsumer(fn){env.SAOMDR5ScoutNativeReadbackConsumer=fn;},
  setDeferredRecoveryProvider(fn){
   env.SAOMDR5ScoutDeferredRecoveryProvider=fn;
   env.SAOMDR5ScoutDeferredRecoveryPending=()=>true;
  },
  setNativeLevel(id,level){
   for(const row of characters.values())if(row.localId===id)row.level=level;
  },
  get writes(){return nativeWrites;}
 };
}
function profile(includeNew=false){
 const entries=[
  {masterId:11001,backendOwnedId:4,authoritativeLevel:1,rarity:1,copies:1},
  {masterId:12001,backendOwnedId:9,authoritativeLevel:7,rarity:4,copies:1}
 ];
 if(includeNew)entries.push(
  {masterId:13001,backendOwnedId:10,authoritativeLevel:12,rarity:5,copies:1});
 return {scope:'r5-validated-in-process-owned-snapshot',build:555,
  originalV05aVerifierPassed:true,count:entries.length,formationRevision:includeNew?3:2,
  entries,party:[{slot:1,masterId:12001},{slot:2,masterId:11001}],
  favoriteMasterId:12001};
}
test('P4.2 cached authenticated profile restores owned roster on a later fresh process',()=>{
 const m=model();
 const cached={
  version:1,build:555,scope:'registered-owned-profile',complete:true,
  player:{id:'00000000-0000-4000-8000-000000000001',
   player_code:'SAO-AAAAAAAAAAAAAAAAAAAA'},
  inventory:[
   {character_id:11001,backend_owned_id:4,level:1,copies:1,rarity:1},
   {character_id:12001,backend_owned_id:9,level:7,copies:1,rarity:4}
  ]
 };
 assert.equal(m.addon.publishCachedOwnedProfile(cached),true);
 assert.equal(m.addon.status().cachedOwnedRestoreReady,true);
 m.visitOriginalGetter(0xe91590);
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId,r.level]),
  [[1,11001,70],[2,12001,7]]);
 assert.ok(m.events.some(e=>e.event==='cached-owned-restore-plan-ready'));
 assert.ok(m.events.some(e=>e.event==='cached-owned-restore-native-readback-pass'));
});

test('P4.2 pending Scout recovery hydrates owned roster without Frida snapshot publication',()=>{
 const m=model();
 const plan={
  scope:'r5-original-native-scout-delivery-plan',
  requestKey:'scout_RECOVERY1234567890123456',drawId:'draw-recovery',
  beforeOwnedCount:1,expectedNativeCount:2,newMasterIds:[12001],
  expectedNativeRows:[
   {masterId:11001,localId:1,backendOwnedId:4,expectedBackendLevel:1,starterNativeLevelExempt:true},
   {masterId:12001,localId:2,backendOwnedId:9,expectedBackendLevel:7,starterNativeLevelExempt:false}
  ],items:[],balance:75,nativeHydrationProven:false,chargeAcknowledged:false
 };
 assert.equal(m.addon.publishScoutRecovery(plan),true);
 assert.equal(m.addon.status().recoveryPlanReady,true);
 m.visitOriginalGetter(0x11b4c40);
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId,r.level]),
  [[1,11001,70],[2,12001,7]]);
 assert.ok(m.events.some(e=>e.event==='scout-recovery-plan-ready'));
 assert.ok(m.events.some(e=>e.event==='scout-recovery-native-readback-offered'));
 assert.equal(m.readbacks.at(-1).nativeOwnedCount,2);
});

test('P4.14 deferred recovery stays inert until original Member Selection getter',()=>{
 const m=model(),plan=scoutPlan(),sites=[];
 m.setDeferredRecoveryProvider(site=>{
  sites.push(site);
  if(site!==0x11ac684)return false;
  return m.addon.publishScoutRecovery(plan);
 });
 m.visitOriginalGetter(0xe91590);
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId]),[[1,11001]]);
 assert.deepEqual(sites,[0xe91590]);
 assert.equal(m.addon.status().recoveryPlanReady,false);
 m.visitMemberSelection();
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId]),
  [[1,11001],[2,12001]]);
 assert.deepEqual(sites,[0xe91590,0x11ac684]);
 assert.equal(m.addon.status().recoveryPlanReady,true);
 assert.ok(m.events.some(e=>e.event==='scout-deferred-recovery-activated'&&
  e.siteRva==='0x11ac684'));
 assert.ok(m.events.some(e=>e.event==='scout-recovery-native-readback-offered'));
});

test('late Scout receipt gets freshly scanned cached roster without repeating native writes',()=>{
 const m=model();let ready=false;const offers=[];
 m.setReadbackConsumer(value=>{offers.push(value);return ready;});
 m.bridge.publish(profile());m.visitMemberSelection();
 assert.equal(offers.length,1);
 const writes=m.writes,created=m.addon.status().nativeCreated;
 ready=true;m.setNativeLevel(2,8);m.visitMemberSelection();
 assert.equal(offers.length,2);
 assert.equal(offers[1].nativeRows.find(x=>x.localId===2).protectedNativeLevel,8);
 assert.equal(m.writes,writes);
 assert.equal(m.addon.status().nativeCreated,created);
 m.visitMemberSelection();assert.equal(offers.length,2);
});
test('late Scout readback refuses cached roster with changed original native identity',()=>{
 const m=model();let calls=0;
 m.setReadbackConsumer(()=>{calls++;return false;});
 m.bridge.publish(profile());m.visitMemberSelection();
 const writes=m.writes;
 m.characters.get(m.roster()[1].address).localId=99;
 m.visitMemberSelection();
 assert.equal(calls,1);
 assert.equal(m.writes,writes);
 assert.ok(m.events.some(x=>x.event==='cached-scout-native-readback-blocked'));
});
test('native mock: preserve playable native Kirito70, construct real original Scout Asuna, no offline 952',()=>{
 const m=model();m.bridge.publish(profile());m.visitMemberSelection();
 assert.equal(m.addon.status().nativeFactoryPinned,true);
 assert.equal(m.addon.status().completedCount,2);
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId,r.level]),
  [[1,11001,70],[2,12001,7]]);
 assert.notEqual(m.roster()[0].vtable,m.roster()[1].vtable,
  'original DummyDriver starter and original Scout class differ');
 assert.ok(m.events.some(e=>e.event==='complete-native-owned-roster-readback-pass'&&
  e.kiritoProtectedNativeLevel===70&&e.authenticatedStarterBackendLevel===1&&e.nativeOwnedCount===2));
 assert.equal(m.events.filter(e=>e.event==='native-owned-character-readback-pass').length,2);
 assert.equal(m.readbacks.length,1);
 assert.equal(m.readbacks[0].scope,'r5-original-native-owned-vector-readback');
 assert.equal(m.readbacks[0].originalV05aVerifierPassed,true);
 assert.equal(m.readbacks[0].authenticatedOwnedCount,2);
 assert.equal(m.readbacks[0].nativeOwnedCount,2);
 assert.deepEqual(JSON.parse(JSON.stringify(m.readbacks[0].nativeRows)),[
  {masterId:11001,localId:1,protectedNativeLevel:70},
  {masterId:12001,localId:2,protectedNativeLevel:7}
 ]);
});
test('native mock: one subsequent authenticated acquisition appended without resurrecting offline roster',()=>{
 const m=model();m.bridge.publish(profile());m.visitMemberSelection();
 m.bridge.publish(profile(true));m.visitMemberSelection();
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId,r.level]),
  [[1,11001,70],[2,12001,7],[3,13001,12]]);
 assert.equal(m.addon.status().completedCount,3);
});
test('native mock: native starter level changes remain independent of backend Level1',()=>{
 const m=model();m.bridge.publish(profile());m.visitMemberSelection();
 m.setNativeLevel(1,2);
 const oldWrites=m.writes;
 m.bridge.publish({...profile(),formationRevision:4});m.visitMemberSelection();
 assert.equal(m.roster()[0].level,2);
 assert.equal(m.writes,oldWrites);
 assert.ok(m.events.some(e=>e.event==='complete-native-owned-roster-readback-pass'));
});
test('native mock: changing account starter ownership refuses another account in one process',()=>{
 const m=model();m.bridge.publish(profile());m.visitMemberSelection();
 const other=profile();other.entries[0].backendOwnedId=99;
 m.bridge.publish(other);m.visitMemberSelection();
 assert.equal(m.roster().length,2);
 assert.ok(m.events.some(e=>e.event==='owned-plan-unavailable'));
});

test('native mock: earliest actual original getter can append acquired owners without changing Kirito LV70',()=>{
 const m=model();
 m.bridge.publish(profile());
 m.visitOriginalGetter(0xe91590);
 assert.equal(m.addon.status().lastSyncCaller,'0xe91590');
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId,r.level]),
  [[1,11001,70],[2,12001,7]]);
 const prior=m.writes;
 m.visitOriginalGetter(0x11b4c40);
 m.visitMemberSelection();
 assert.equal(m.writes,prior,'same verifier epoch must not duplicate original UserCharacter construction');
});
test('native mock: delayed backend verifier leaves Kirito LV70 and appends owned only after receipt',()=>{
 const m=model();
 m.visitOriginalGetter(0xe91590);
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId,r.level]),[[1,11001,70]]);
 assert.equal(m.writes,0);
 m.bridge.publish(profile());
 m.visitOriginalGetter(0x11b4c40);
 assert.equal(m.roster()[0].level,70);
 assert.equal(m.addon.status().lastSyncCaller,'0x11b4c40');
});

test('native mock: second K1 bootstrap gets independent verified ownership and preserves each native starter70',()=>{
 const m=model(),s=profile();
 m.bridge.publish(s);m.visitOriginalGetter(0xe91590);
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId,r.level]),
  [[1,11001,70],[2,12001,7]]);
 const writesBefore=m.writes;
 const secondHeader=m.simulateSecondOriginalDummyDriverPass();
 assert.deepEqual(m.roster(secondHeader).map(r=>[r.localId,r.masterId,r.level]),
  [[1,11001,70]]);
 m.visitOriginalGetter(0xe91590,secondHeader);
 assert.deepEqual(m.roster(secondHeader).map(r=>[r.localId,r.masterId,r.level]),
  [[1,11001,70],[2,12001,7]]);
 assert.equal(m.addon.status().verifiedNativeVectorCount,2);
 const writesAfter=m.writes;
 assert.ok(writesAfter>writesBefore);
 m.visitOriginalGetter(0x11ac684,secondHeader);
 assert.equal(m.writes,writesAfter,'same verified K1 generation must not inject twice');
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId,r.level]),
  [[1,11001,70],[2,12001,7]],'first GameApi remains intact');
});
test('native mock: already progressed Kirito in older GameApi is never mistaken for a new K1 bootstrap',()=>{
 const m=model();m.bridge.publish(profile());m.visitMemberSelection();
 m.setNativeLevel(1,3);
 const prior=m.writes;
 m.bridge.publish({...profile(),formationRevision:5});
 m.visitOriginalGetter(0x11ac684);
 assert.equal(m.roster()[0].level,3);
 assert.equal(m.writes,prior);
});

test('native mock: preserve acquired original native gameplay Level even if backend level lags',()=>{
 const m=model();m.bridge.publish(profile());m.visitMemberSelection();
 m.setNativeLevel(2,8);
 const oldWrites=m.writes;
 const stale={...profile(),formationRevision:6};
 m.bridge.publish(stale);m.visitMemberSelection();
 assert.equal(m.roster().find(x=>x.masterId===12001).level,8);
 assert.equal(m.roster().find(x=>x.masterId===11001).level,70);
 assert.equal(m.writes,oldWrites);
 assert.ok(m.events.some(e=>e.event==='complete-native-owned-roster-readback-pass'&&
  e.allExistingNativeLevelsPreserved===true));
});


test('native mock: future owner can hydrate first through device-observed battle reader',()=>{
 const m=model();
 m.bridge.publish(profile());m.visitOriginalGetter(0xe91590);
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId]),
  [[1,11001],[2,12001]]);
 m.bridge.publish(profile(true));
 m.visitOriginalGetter(0x00dac434);
 assert.equal(m.addon.status().lastSyncCaller,'0xdac434');
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId]),
  [[1,11001],[2,12001],[3,13001]]);
});

test('native mock: every one of 21 original character readers is accepted as a sync boundary',()=>{
 const callers=[
  0x00b5853c,0x00b59460,0x00cb0154,0x00da8cc4,0x00dac434,
  0x00e90df0,0x00e90fa0,0x00e91590,
  0x011218c0,0x0112c7dc,0x011a7f04,0x011a91fc,0x011aa35c,
  0x011ac684,0x011b4c40,0x011b8d88,0x011b8e70,0x011b9d94,
  0x013b709c,0x013b8930,0x013ba120
 ];
 for(const caller of callers){
  const m=model();m.bridge.publish(profile());
  m.visitOriginalGetter(caller);
  assert.equal(m.addon.status().lastSyncCaller,'0x'+caller.toString(16));
  assert.equal(m.roster().length,2);
 }
});


function scoutPlan(){return {
 scope:'r5-original-native-scout-delivery-plan',
 requestKey:'scout_CALLBACK1234567890123456',drawId:'draw-callback',
 beforeOwnedCount:1,expectedNativeCount:2,newMasterIds:[12001],
 expectedNativeRows:[
  {masterId:11001,localId:1,backendOwnedId:4,expectedBackendLevel:1},
  {masterId:12001,localId:2,backendOwnedId:9,expectedBackendLevel:7}
 ],items:[],balance:0
};}
test('P4.17 pre-result preparation constructs real compact owner but does not ACK journal',()=>{
 const m=model();m.bridge.publish(profile());m.visitOriginalGetter(0xe91590);
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId]),
  [[1,11001],[2,12001]]);
 const plan={
  scope:'r5-original-native-scout-delivery-plan',
  requestKey:'scout_P417PRERESULT12345678901',drawId:'draw-p417',
  beforeOwnedCount:2,expectedNativeCount:3,newMasterIds:[13001],
  expectedNativeRows:[
   {masterId:11001,localId:1,backendOwnedId:4,expectedBackendLevel:1},
   {masterId:12001,localId:2,backendOwnedId:9,expectedBackendLevel:7},
   {masterId:13001,localId:3,backendOwnedId:10,expectedBackendLevel:12}
  ],items:[],balance:0
 };
 const beforeReadbacks=m.readbacks.length;
 assert.equal(m.addon.prepareScoutResultOwner(m.scoutApi,plan),true);
 assert.deepEqual(m.roster().map(r=>[r.localId,r.masterId]),
  [[1,11001],[2,12001],[3,13001]]);
 assert.equal(m.readbacks.length,beforeReadbacks,
  'pre-result owner construction must not consume durable recovery ACK');
 assert.ok(m.events.some(e=>e.event==='scout-preresult-native-owner-ready'&&
  e.nativeOwnedCount===3));
});

test('P4.10 confirmed Scout callback completes native readback without leaving Scout',()=>{
 const m=model(),plan=scoutPlan();
 m.visitOriginalGetter(0xe91590);
 m.addon.publishScoutRecovery(plan);
 assert.equal(m.roster().length,1,'publishing alone does not mutate');
 assert.equal(m.addon.hydrateScoutRecovery(m.scoutApi,plan.requestKey),true);
 assert.equal(m.roster().length,2);
 assert.equal(m.readbacks.length,1);
 assert.equal(m.addon.status().lastSyncCaller,'0xded2d8');
 const writes=m.writes;
 assert.equal(m.addon.hydrateScoutRecovery(m.scoutApi,plan.requestKey),true);
 assert.equal(m.writes,writes,'no second native append');
 assert.equal(m.readbacks.length,1,'no second ACK/presentation');
});
test('P4.10 callback rejects an unobserved GameApi, wrong thread or request key',()=>{
 const m=model(),plan=scoutPlan();m.visitOriginalGetter(0xe91590);
 m.addon.publishScoutRecovery(plan);
 assert.equal(m.addon.hydrateScoutRecovery(m.unobservedApi,plan.requestKey),false);
 assert.equal(m.addon.hydrateScoutRecovery(m.scoutApi,'wrong-key'),false);
 m.setThread(999);
 assert.equal(m.addon.hydrateScoutRecovery(m.scoutApi,plan.requestKey),false);
 assert.equal(m.writes,0);assert.equal(m.readbacks.length,0);
 m.setThread(10179);
 assert.equal(m.addon.hydrateScoutRecovery(m.scoutApi,plan.requestKey),true);
});
test('P4.10 missing or disposed recovery refuses callback hydration',()=>{
 const m=model();m.visitOriginalGetter(0xe91590);
 assert.equal(m.addon.hydrateScoutRecovery(m.scoutApi,'missing'),false);
 const plan=scoutPlan();m.addon.publishScoutRecovery(plan);m.addon.dispose();
 assert.equal(m.addon.hydrateScoutRecovery(m.scoutApi,plan.requestKey),false);
 assert.equal(m.writes,0);
});
test('P4.12 precharge can verify an exact Scout GameApi header before any charge',()=>{
 const m=model();
 m.bridge.publish(profile());m.visitOriginalGetter(0xe91590);
 const header=m.mirrorCurrentRosterToUnobservedScoutApi();
 assert.equal(m.addon.observeScoutApi(m.unobservedApi),true);
 assert.ok(m.events.some(e=>e.event==='scout-precharge-gameapi-header-verified'&&
  e.nativeOwnedCount===2));
 const plan={
  scope:'r5-original-native-scout-delivery-plan',
  requestKey:'scout_P412CALLBACK123456789012',drawId:'draw-p412',
  beforeOwnedCount:2,expectedNativeCount:3,newMasterIds:[13001],
  expectedNativeRows:[
   {masterId:11001,localId:1,backendOwnedId:4,expectedBackendLevel:1},
   {masterId:12001,localId:2,backendOwnedId:9,expectedBackendLevel:7},
   {masterId:13001,localId:3,backendOwnedId:10,expectedBackendLevel:12}
  ],items:[],balance:0
 };
 m.addon.publishScoutRecovery(plan);
 assert.equal(m.addon.hydrateScoutRecovery(m.unobservedApi,plan.requestKey),true);
 assert.deepEqual(m.roster(header).map(r=>[r.localId,r.masterId]),
  [[1,11001],[2,12001],[3,13001]]);
 assert.equal(m.readbacks.at(-1).nativeOwnedCount,3);
 assert.deepEqual(JSON.parse(JSON.stringify(m.readbacks.at(-1).nativeRows))
   .map(r=>[r.localId,r.masterId]),[[1,11001],[2,12001],[3,13001]]);
});

test('P4.12 precharge Scout header is fail-closed for incomplete native ownership',()=>{
 const m=model();
 m.bridge.publish(profile());
 assert.equal(m.addon.observeScoutApi(m.scoutApi),false);
 assert.equal(m.writes,0);
});

test('P4.13 verifies an original Scout-created owner without compact pre-hydration',()=>{
 const m=model();
 m.bridge.publish(profile());m.visitOriginalGetter(0xe91590);
 assert.equal(m.addon.observeScoutApi(m.scoutApi),true);
 const writes=m.writes;
 m.simulateOriginalScoutAppend(3,13001,12);
 const plan={
  scope:'r5-original-native-scout-delivery-plan',
  requestKey:'scout_P413ORIGINAL123456789012',drawId:'draw-p413',
  beforeOwnedCount:2,expectedNativeCount:3,newMasterIds:[13001],
  expectedNativeRows:[
   {masterId:11001,localId:1,backendOwnedId:4,expectedBackendLevel:1},
   {masterId:12001,localId:2,backendOwnedId:9,expectedBackendLevel:7},
   {masterId:13001,localId:3,backendOwnedId:10,expectedBackendLevel:12}
  ],items:[],balance:0
 };
 assert.equal(m.addon.verifyOriginalScoutResult(m.scoutApi,plan),true);
 assert.equal(m.writes,writes,'P4.13 verification itself performs zero native writes');
 assert.equal(m.readbacks.at(-1).nativeOwnedCount,3);
 assert.deepEqual(JSON.parse(JSON.stringify(m.readbacks.at(-1).nativeRows))
  .map(r=>[r.localId,r.masterId]),[[1,11001],[2,12001],[3,13001]]);
 assert.ok(m.events.some(e=>e.event==='scout-original-result-native-readback-offered'));
});
test('duplicate-only restart recovery verifies the existing roster without appending another character',()=>{
 const m=model();m.bridge.publish(profile());m.visitOriginalGetter(0xe91590);
 const writes=m.writes;
 const plan={scope:'r5-original-native-scout-delivery-plan',requestKey:'scout_DUPLICATE12345678901234',
  drawId:'existing-duplicate-draw',beforeOwnedCount:2,expectedNativeCount:2,newMasterIds:[],
  expectedNativeRows:[{masterId:11001,localId:1,backendOwnedId:4,expectedBackendLevel:1},
   {masterId:12001,localId:2,backendOwnedId:9,expectedBackendLevel:7}],items:[],balance:0};
 assert.equal(m.addon.publishScoutRecovery(plan),true);
 assert.equal(m.addon.hydrateScoutRecovery(m.scoutApi,plan.requestKey),true);
 assert.equal(m.roster().length,2);assert.equal(m.writes,writes);
 assert.equal(m.readbacks.at(-1).nativeOwnedCount,2);
 assert.deepEqual(JSON.parse(JSON.stringify(m.readbacks.at(-1).nativeRows)).map(r=>r.masterId),[11001,12001]);
});


test('restart recovery verifies an already complete unobserved Scout roster without appending or replaying',()=>{
 const m=model();m.bridge.publish(profile());m.visitOriginalGetter(0xe91590);
 m.mirrorCurrentRosterToUnobservedScoutApi();
 const plan={scope:'r5-original-native-scout-delivery-plan',requestKey:'scout_RESTART1234567890123456',
  drawId:'restart-existing-draw',beforeOwnedCount:1,expectedNativeCount:2,newMasterIds:[12001],
  expectedNativeRows:[{masterId:11001,localId:1,backendOwnedId:4,expectedBackendLevel:1},
   {masterId:12001,localId:2,backendOwnedId:9,expectedBackendLevel:7}],items:[],balance:0};
 m.addon.publishScoutRecovery(plan);const writes=m.writes;
 assert.equal(m.addon.hydrateScoutRecovery(m.unobservedApi,plan.requestKey),true);
 assert.equal(m.writes,writes);assert.equal(m.roster().length,2);
 assert.equal(m.readbacks.at(-1).nativeOwnedCount,2);
 m.setThread(999);assert.equal(m.addon.hydrateScoutRecovery(m.unobservedApi,plan.requestKey),false);
});
