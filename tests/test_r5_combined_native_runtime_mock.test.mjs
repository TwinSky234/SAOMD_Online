import {test} from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import {assembleR5NativeSource} from '../tools/build_r5_integrated_source.mjs';

const UUID='5f81231a-1111-4444-8888-822248423537';
const CODE='SAO-0A3A7E7FB70EE041F5A9';
const PROFILE_URL='https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api/v1/owned-profile';
const profile=(extra=false,leader=11001,favourite=11001)=>({
 version:1,build:555,scope:'registered-owned-profile',complete:true,
 player:{id:UUID,player_code:CODE,display_name:'Adventurer',rank:1,rank_exp:0,diamonds:0},
 formation_revision:1,
 inventory:[{character_id:11001,backend_owned_id:68996,name:'Kirito',rarity:1,
   level:1,copies:1,sprite_image:'1_kirito_11001'},
  ...(extra?[{character_id:12001,backend_owned_id:68997,name:'Asuna',rarity:4,
    level:7,copies:1,sprite_image:'asu_12001'}]:[])],
 party:[{slot:1,character_id:leader,backend_owned_id:leader===11001?68996:68997}],
 favorite_character_id:favourite
});
class Ptr{
 constructor(addr,d){this.addr=addr;this.d=d;}
 add(n){return new Ptr(this.addr+n,this.d);}
 sub(other){return new Ptr(this.addr-other.addr,this.d);}
 compare(other){return Math.sign(this.addr-other.addr);}
 toUInt32(){return this.addr>>>0;}
 isNull(){return this.addr===0;}
 equals(other){return this.addr===other.addr;}
 toString(){return '0x'+this.addr.toString(16);}
 readPointer(){return this.d.mem.get(this.addr)||new Ptr(0,this.d);}
 writePointer(p){
  if(this.addr<0x70000000)throw Error('attempt to rewrite original native memory');
  this.d.mem.set(this.addr,p);
 }
 readU32(){return this.d.words.get(this.addr)??0;}
 readS32(){return this.d.chars.get(this.addr-0x10)?.local??-1;}
}
const signatures=[
 [0xdda7f0,0x91038000],[0xdda7f4,0xd65f03c0],
 [0x11abc4c,0xa9ba6ffc],[0x11abc8c,0xaa0103f4],
 [0x11abcd4,0xa9402688],[0x11abd00,0xf8797908],
 [0x11abd04,0xb9401116],[0x11abec4,0xd63f0100],
 [0x11abf00,0xd65f03c0],[0x11ac6cc,0xf9400268],
 [0x11ac6d0,0xf943b108],[0x11ac6d4,0x910003e1],
 [0x11ac6d8,0xaa1303e0],[0x11ac6dc,0xd63f0100],
 [0x11aed2c,0x9101c2c0],[0x11aed30,0x97e5f93d],
 [0x11aed34,0x2a0003e1],[0x11aed38,0x2a1f03e2],
 [0x11aed3c,0xaa1303e0],[0x11aed40,0x97f9c7d1],
 [0x11af8d0,0x9101c320],[0x11af8d4,0x97e5f654],
 [0x11af8d8,0x2a0003e1],[0x11af8dc,0x2a1f03e2],
 [0x11af8e0,0xaa1303e0],[0x11af8e4,0x97f9c4e8],
 // Distinct original direct local-vector caller at 0x11B9DB4,
 // found in original R5 one-time manifest + focused 1,937-line evidence.
 [0x11b9d94,0x97f08297],[0x11b9d98,0xaa0003e1],
 [0x11b9d9c,0x910003e0],[0x11b9da0,0x97ebda1b],
 [0x11b9da4,0x910003e0],[0x11b9da8,0x97f7b2f5],
 [0x11b9dac,0x910003e1],[0x11b9db0,0xaa1303e0],
 [0x11b9db4,0x97ffc7a6]
];
function makeHarness({hasBackend=true,extra=false,leader=11001,favourite=11001,corruptDirectSource=false}={}){
 const d={mem:new Map(),chars:new Map(),words:new Map(),handles:[],next:0x70000000,logs:[]};
 const ptr=x=>new Ptr(x,d),base=ptr(0x10000000);
 const kirito=ptr(0x500000),asuna=ptr(0x510000);
 d.chars.set(kirito.addr,{local:71,master:11001});
 d.chars.set(asuna.addr,{local:72,master:12001});
 const begin=ptr(0x600000),end=begin.add(16);
 const header=ptr(0x610000),gameApi=ptr(header.addr-0xe0);
 d.mem.set(begin.addr,kirito);d.mem.set(begin.addr+8,asuna);
 d.mem.set(header.addr,begin);d.mem.set(header.addr+8,end);d.mem.set(header.addr+16,end);
 for(const [rva,word] of signatures)d.words.set(base.addr+rva,word);
 if(corruptDirectSource)d.words.set(base.addr+0x11b9da8,0);
 const fullSource=(...pointers)=>{
  const arr=ptr(0x620000),header=ptr(0x630000);
  pointers.forEach((p,i)=>d.mem.set(arr.addr+i*8,p));
  d.mem.set(header.addr,arr);d.mem.set(header.addr+8,arr.add(pointers.length*8));
  d.mem.set(header.addr+16,arr.add(pointers.length*8));
  return header;
 };
 const GET={implementation:null,call(){return {toString:()=>JSON.stringify(profile(extra,leader,favourite))};}};
 const LOG={implementation:null,call(){}};
 const VERIFY={implementation:null,call(_self,me,code,secret,prior){
  if(hasBackend){
   GET.implementation.call(this,PROFILE_URL,secret,131072);
   LOG.implementation.call(this,
    'v0.5a owned-profile-verified inventoryCount='+(extra?2:1)+' partyCount=1 native-save-unchanged');
  }
 }};
 const ctx={
  console:{log:s=>d.logs.push(s)},rpc:{exports:{}},ptr,
  Memory:{
   alloc:len=>{const addr=d.next;d.next+=Math.max(8,len)+32;return ptr(addr);},
   allocUtf8String:()=>ptr(0x75000000)},
  Module:{getGlobalExportByName:()=>ptr(0x90000000)},
  NativeFunction:function(address){
   if(address.addr===0x90000000)throw Error('mock Android log is not available');
   if(address.addr===base.addr+0xb2c9d0)
    return argument=>{
     if(typeof d.onMasterRead==='function')d.onMasterRead(argument);
     return d.chars.get(argument.addr-0x18)?.master??0;
    };
   return ()=>0;
  },
  Process:{arch:'arm64',pointerSize:8,
   attachModuleObserver({onAdded}){
    onAdded({name:'libcocos2dcpp.so',base,size:40330480});
    return {detach(){}};
   }},
  Instruction:{parse:p=>{
   const descriptors={
    [0x11aa360]:['ldp','x21, x22, [x0]'],
    [0x11aa3e8]:['sub','x8, x22, x21'],
    [0x11aa3ec]:['asr','x8, x8, #3'],
    [0x11aa3f0]:['stur','x8, [x29, #-0x80]']
   };
   const [mnemonic,opStr]=descriptors[p.addr-base.addr]||['unknown',''];
   return {mnemonic,opStr};
  }},
  Interceptor:{attach(address,callbacks){
   const h={address:address.addr,callbacks,detached:false,detach(){this.detached=true;}};
   d.handles.push(h);return h;
  }},
  Java:{perform:fn=>fn(),use:name=>{
   if(name==='java.lang.Thread')return {
    currentThread:()=>({getId:()=>({toString:()=> '111'})})};
   if(name==='org.cocos2dx.lib.SaomdStandaloneProfile')
    return {getJson:{overload:()=>GET}};
   if(name==='org.cocos2dx.lib.SaomdStandaloneOwnedProfile')
    return {readOnly:{overload:()=>VERIFY},log:{overload:()=>LOG}};
   throw Error('unexpected original Java class');
  }}
 };
 vm.runInNewContext(assembleR5NativeSource().bundle,ctx,
  {filename:'r5_combined_mock.js'});
 const runProfile=()=>VERIFY.implementation.call({},{
  getString:key=>key==='id'?UUID:''
 },CODE,'unlogged-token',extra?2:1);
 ctx.rpc.exports.init('test');
 const hook=rva=>d.handles.find(h=>h.address===base.addr+rva);
 const emitAccessor=()=>{
  const getter=hook(0xdda7f0);
  assert.ok(getter,'pinned original GameApi+0xe0 accessor attached');
  const state={};getter.callbacks.onEnter.call(state,[gameApi]);
  getter.callbacks.onLeave.call(state,header);
 };
 return {ctx,d,base,kirito,asuna,begin,end,header,gameApi,fullSource,runProfile,emitAccessor,hook,ptr,
  setMasterReadObserver:fn=>{d.onMasterRead=fn;}};
}
test('combined original verifier remains source-only; guarded native hooks attach together',()=>{
 const h=makeHarness();
 assert.equal(h.d.handles.length,4); // 2 Level sites + original getter observer + scoped receiver
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().readyForUserApkInstall,false);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().signedOrInstalled,false);
});
test('verified Kirito local71/master11001 owner index comes from ORIGINAL read-only roster getter, no count mutation',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const gates=h.ctx.SAOMDR5CombinedSource.releaseGates();
 assert.equal(gates.originalGlobalAccessorObserved,true);
 assert.equal(gates.originalOwnedPointerIndexReady,true,JSON.stringify(h.d.logs));
 assert.equal(gates.unverifiedNativeCountMutationDisabled,true);
 assert.equal(gates.authenticatedInventoryCountRenderingComplete,false);
 assert.equal(h.hook(0x11aa3ec),undefined,'unverified count arithmetic is NOT intercepted');
 assert.equal(h.end.sub(h.begin).toUInt32(),16,'global source span never rewritten');
});

test('specific Member Selection receiver displays only owned Kirito in original eligible order',()=>{
 const h=makeHarness();h.runProfile();
 h.emitAccessor();
 const src=h.fullSource(h.kirito,h.asuna),state={returnAddress:h.base.add(0x11ac6e0)};
 const args=[h.ptr(0),src];
 h.hook(0x11abc4c).callbacks.onEnter.call(state,args);
 assert.notEqual(args[1].addr,src.addr);
 const selectedBegin=args[1].readPointer(),selectedEnd=args[1].add(8).readPointer();
 assert.equal(selectedEnd.addr-selectedBegin.addr,8);
 assert.equal(selectedBegin.readPointer().addr,h.kirito.addr);
 assert.equal(state.r5Storage.array.addr,selectedBegin.addr);
 h.hook(0x11abc4c).callbacks.onLeave.call(state);
 assert.equal(state.r5Storage,null);
});
test('already-assigned starter remains inventory ONE even if Member Selection eligible ZERO',()=>{
 const h=makeHarness();h.runProfile();
 h.emitAccessor();
 const src=h.fullSource(h.asuna);
 const state={returnAddress:h.base.add(0x11ac6e0)},args=[h.ptr(0),src];
 h.hook(0x11abc4c).callbacks.onEnter.call(state,args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
});
test('missing original successful verification makes scoped selector EMPTY, never 952 fallback',()=>{
 const h=makeHarness({hasBackend:false});h.runProfile();h.emitAccessor();
 const args=[h.ptr(0),h.fullSource(h.kirito,h.asuna)];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11ac6e0)
 },args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().readyForUserApkInstall,false);
});
test('Level display override changes only authenticated pointer/register, not native object storage',()=>{
 const h=makeHarness();h.runProfile();
 h.emitAccessor();
 const context={context:{x22:h.kirito,x0:h.ptr(70)}};
 h.hook(0x11aed34).callbacks.onEnter.call(context);
 assert.equal(context.context.x0.addr,1);
 assert.equal(h.d.chars.get(h.kirito.addr).local,71);
 const unowned={context:{x22:h.asuna,x0:h.ptr(80)}};
 h.hook(0x11aed34).callbacks.onEnter.call(unowned);
 assert.equal(unowned.context.x0.addr,80);
});
test('receiver from a different original call site remains untouched',()=>{
 const h=makeHarness();h.runProfile();
 const src=h.fullSource(h.kirito,h.asuna),args=[h.ptr(0),src];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11abc00)
 },args);
 assert.equal(args[1].addr,src.addr);
});
test('second legitimately earned character maps to master12001/backend level7',()=>{
 const h=makeHarness({extra:true});h.runProfile();
 h.emitAccessor();
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,true);
 const level={context:{x25:h.asuna,x0:h.ptr(80)}};
 h.hook(0x11af8d8).callbacks.onEnter.call(level);
 assert.equal(level.context.x0.addr,7);
});

test('a getter observed before the authenticated profile cannot silently authorize a later receiver',()=>{
 const h=makeHarness();
 h.emitAccessor(); // no account verification yet
 h.runProfile(); // bridge invalidates previous observed header
 const state={returnAddress:h.base.add(0x11ac6e0)};
 const args=[h.ptr(0),h.fullSource(h.kirito,h.asuna)];
 h.hook(0x11abc4c).callbacks.onEnter.call(state,args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,false);
 h.emitAccessor(); // a FRESH original getter after profile verification
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,true);
});
test('member receiver owner index is established from original accessor without count-site execution',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 assert.equal(h.hook(0x11aa3ec),undefined);
 const args=[h.ptr(0),h.fullSource(h.kirito,h.asuna)];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11ac6e0)
 },args);
 const begin=args[1].readPointer(),end=args[1].add(8).readPointer();
 assert.equal(end.sub(begin).toUInt32(),8);
 assert.equal(begin.readPointer().addr,h.kirito.addr);
});

test('native global vector relocation invalidates current R5 owner index before card selection',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,true);
 h.d.mem.set(h.header.addr,h.ptr(0x660000)); // source header changed after verification
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,false);
 const args=[h.ptr(0),h.fullSource(h.kirito)];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11ac6e0)
 },args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
});
test('subsequent original account verification invalidates old R5 native pointers until a fresh original getter',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,true);
 h.runProfile(); // same-account refresh still changes the verification epoch
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,false);
 const args=[h.ptr(0),h.fullSource(h.kirito,h.asuna)];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11ac6e0)
 },args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
 h.emitAccessor();
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,true);
});
test('malformed original full source cannot authorize owned-only Member Selection',()=>{
 const h=makeHarness();h.runProfile();
 h.d.mem.set(h.begin.addr,h.ptr(0)); // null source object invalidates provenance
 h.emitAccessor();
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,false);
 const args=[h.ptr(0),h.fullSource(h.kirito)];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11ac6e0)
 },args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
});

test('in-place mutation of ORIGINAL native pointer entries invalidates index even when header/begin/end unchanged',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,true);
 const originalBegin=h.header.readPointer(),originalEnd=h.header.add(8).readPointer();
 h.d.mem.set(h.begin.addr,h.asuna); // same array allocation and count, changed actual pointer
 assert.equal(h.header.readPointer().addr,originalBegin.addr);
 assert.equal(h.header.add(8).readPointer().addr,originalEnd.addr);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,false);
 const args=[h.ptr(0),h.fullSource(h.kirito,h.asuna)];
 h.hook(0x11abc4c).callbacks.onEnter.call({returnAddress:h.base.add(0x11ac6e0)},args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
 assert.equal(h.hook(0x11aa3ec),undefined,'the unsafe count hook remains disabled');
});
test('in-place native vector mutation stops server-Level1 overlay for a stale local object',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 h.d.mem.set(h.begin.addr,h.asuna);
 const call={context:{x22:h.kirito,x0:h.ptr(70)}};
 h.hook(0x11aed34).callbacks.onEnter.call(call);
 assert.equal(call.context.x0.addr,70,'original native display register remains unchanged');
});
test('profile re-verification mid Member Selection scan rejects previous account pointer projection',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 h.setMasterReadObserver(()=>{
  h.setMasterReadObserver(null); // ensure exactly one artificial reentrancy
  h.runProfile(); // original v0.5a verifier invalidates owner epoch during scan
 });
 const args=[h.ptr(0),h.fullSource(h.kirito,h.asuna)];
 const state={returnAddress:h.base.add(0x11ac6e0)};
 h.hook(0x11abc4c).callbacks.onEnter.call(state,args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,false);
 assert.equal(h.hook(0x11aa3ec),undefined);
});

test('R5 maps starter Party1 and Favourite to ORIGINAL Kirito native local71 without creating a native save',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const formation=h.ctx.SAOMDR5CombinedSource.resolveReadOnlyFormation();
 assert.ok(formation);assert.equal(formation.formationRevision,1);
 assert.equal(formation.ownedInventoryCount,1);
 assert.equal(formation.party.length,1);
 assert.equal(formation.party[0].slot,1);
 assert.equal(formation.party[0].masterId,11001);
 assert.equal(formation.party[0].localOwnedId,71);
 assert.equal(formation.party[0].originalPointer.addr,h.kirito.addr);
 assert.equal(formation.party[0].serverCharacterLevel,1);
 assert.equal(formation.favorite.originalPointer.addr,h.kirito.addr);
 assert.equal(formation.localNativeSaveWritten,false);
 assert.equal(formation.nativeTownOrPartyHookInstalled,false);
});
test('R5 resolves later USER-chosen Asuna Party1/Favourite dynamically; Kirito stays owned and is not forced into Party',()=>{
 const h=makeHarness({extra:true,leader:12001,favourite:12001});
 h.runProfile();h.emitAccessor();
 const f=h.ctx.SAOMDR5CombinedSource.resolveReadOnlyFormation();
 assert.ok(f);assert.equal(f.ownedInventoryCount,2);
 assert.equal(f.party[0].masterId,12001);
 assert.equal(f.party[0].localOwnedId,72);
 assert.equal(f.party[0].originalPointer.addr,h.asuna.addr);
 assert.equal(f.party[0].serverCharacterLevel,7);
 assert.equal(f.favorite.originalPointer.addr,h.asuna.addr);
 assert.equal(f.party.some(x=>x.masterId===11001),false);
});
test('the Favourite can be explicitly cleared and does not get silently reset to Kirito',()=>{
 const h=makeHarness({favourite:null});h.runProfile();h.emitAccessor();
 const f=h.ctx.SAOMDR5CombinedSource.resolveReadOnlyFormation();
 assert.ok(f);assert.equal(f.favorite,null);
 assert.equal(f.party[0].masterId,11001);
});
test('missing original account verification, refreshed epoch and in-place native roster change disable Party pointer references',()=>{
 const h=makeHarness();assert.equal(h.ctx.SAOMDR5CombinedSource.resolveReadOnlyFormation(),null);
 h.runProfile();assert.equal(h.ctx.SAOMDR5CombinedSource.resolveReadOnlyFormation(),null);
 h.emitAccessor();assert.ok(h.ctx.SAOMDR5CombinedSource.resolveReadOnlyFormation());
 h.d.mem.set(h.begin.addr,h.asuna); // same original vector address but altered contents
 assert.equal(h.ctx.SAOMDR5CombinedSource.resolveReadOnlyFormation(),null);
 h.runProfile();assert.equal(h.ctx.SAOMDR5CombinedSource.resolveReadOnlyFormation(),null);
});
test('a reused native local-ID with a different original master cannot borrow Kirito Party/Favourite OR Level1',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 h.d.chars.set(h.kirito.addr,{local:71,master:12001});
 assert.equal(h.ctx.SAOMDR5CombinedSource.resolveReadOnlyFormation(),null);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,false);
 const lv={context:{x22:h.kirito,x0:h.ptr(70)}};
 h.hook(0x11aed34).callbacks.onEnter.call(lv);
 assert.equal(lv.context.x0.addr,70,'master mutated in place: refuse server Level1 overlay');
});

test('an in-place local-ID change with SAME native pointer/MASTER also invalidates the index',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const oldPointer=h.begin.readPointer();
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,true);
 h.d.chars.set(h.kirito.addr,{local:999,master:11001});
 assert.equal(h.begin.readPointer().addr,oldPointer.addr,'global pointer itself did not move');
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,false);
 const args=[h.ptr(0),h.fullSource(h.kirito,h.asuna)];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11ac6e0)
 },args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
});

test('ACTUAL combined Frida source returns one backend-owned original Kirito across Inventory, Party, Favourite and Detail model',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const core=h.ctx.SAOMDR5CombinedSource,view=core.readAuthenticatedScenes();
 assert.ok(view);assert.equal(view.ownedInventoryCount,1);
 assert.equal(view.originalDummyDriverSourceCount,2);
 assert.equal(view.ownedInventory[0].masterCharacterId,11001);
 assert.equal(view.ownedInventory[0].localNativeOwnedId,71);
 assert.equal(view.ownedInventory[0].serverLevel,1);
 assert.equal(view.party[0].masterCharacterId,11001);
 assert.equal(view.favourite.masterCharacterId,11001);
 const details=core.readAuthenticatedCharacterDetail({
  originalPointerKey:h.kirito.toString(),localNativeOwnedId:71
 });
 assert.ok(details);assert.equal(details.name,'Kirito');
 assert.equal(details.serverLevel,1);
 assert.equal(core.readAuthenticatedCharacterDetail({
  originalPointerKey:h.asuna.toString(),localNativeOwnedId:72
 }),null);
 const gates=core.releaseGates();
 assert.equal(gates.authenticatedNativeSceneModelReady,true);
 assert.equal(gates.completeNativeInventoryScreens,false);
 assert.equal(gates.actualPartyAndFavouriteActionCallbacks,false);
});
test('actually connected scene model follows authenticated user-selected Asuna without losing Kirito ownership',()=>{
 const h=makeHarness({extra:true,leader:12001,favourite:12001});
 h.runProfile();h.emitAccessor();
 const core=h.ctx.SAOMDR5CombinedSource,view=core.readAuthenticatedScenes();
 assert.ok(view);assert.equal(view.ownedInventoryCount,2);
 assert.deepEqual(Array.from(view.ownedInventory,x=>x.masterCharacterId),[11001,12001]);
 assert.equal(view.party[0].masterCharacterId,12001);
 assert.equal(view.party[0].serverLevel,7);
 assert.equal(view.favourite.masterCharacterId,12001);
 assert.equal(core.readAuthenticatedCharacterDetail({
  originalPointerKey:h.kirito.toString(),localNativeOwnedId:71
 }).serverLevel,1);
});
test('native scene model stays unavailable before authentication, after a refresh without new scan, and after pointer identity mutation',()=>{
 const h=makeHarness(),core=h.ctx.SAOMDR5CombinedSource;
 assert.equal(core.readAuthenticatedScenes(),null);
 h.runProfile();assert.equal(core.readAuthenticatedScenes(),null);
 h.emitAccessor();assert.ok(core.readAuthenticatedScenes());
 h.runProfile();assert.equal(core.readAuthenticatedScenes(),null);
 h.emitAccessor();assert.ok(core.readAuthenticatedScenes());
 h.d.chars.set(h.kirito.addr,{local:999,master:11001});
 assert.equal(core.readAuthenticatedScenes(),null);
 assert.equal(core.readAuthenticatedCharacterDetail({
  originalPointerKey:h.kirito.toString(),localNativeOwnedId:71
 }),null);
});
test('original global roster source and generated native objects remain unchanged after repeated model reads',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const oldBegin=h.header.readPointer(),oldEnd=h.header.add(8).readPointer();
 for(let n=0;n<5;n++){
  assert.ok(h.ctx.SAOMDR5CombinedSource.readAuthenticatedScenes());
  assert.ok(h.ctx.SAOMDR5CombinedSource.resolveReadOnlyFormation());
 }
 assert.equal(h.header.readPointer().addr,oldBegin.addr);
 assert.equal(h.header.add(8).readPointer().addr,oldEnd.addr);
 assert.equal(h.begin.readPointer().addr,h.kirito.addr);
 assert.equal(h.d.chars.get(h.kirito.addr).local,71);
 assert.equal(h.hook(0x11aa3ec),undefined);
});

test('combined Frida-native Party/Favourite preview is connected to ORIGINAL authenticated v0.5a snapshot/master mapping',()=>{
 const h=makeHarness({extra:true,leader:11001,favourite:11001});
 h.runProfile();h.emitAccessor();
 const core=h.ctx.SAOMDR5CombinedSource;
 const state=h.ctx.SAOMDR5OriginalVerifierBridge.current();
 const party=core.previewNativePartyConfirmation({
  kind:'explicit-native-party-confirm',epoch:state.epoch,
  revision:state.snapshot.formationRevision,
  slots:[{slot:1,pointerKey:h.asuna.toString(),localOwnedId:72}]
 });
 assert.ok(party);assert.equal(party.path,'/v1/party');
 assert.equal(party.body.slots[0].character_id,12001);
 assert.equal(party.expected_revision,1);
 assert.equal(party.authorizedPutDispatched,false);
 assert.equal(party.backendWritten,false);
 const favourite=core.previewNativeFavouriteConfirmation({
  kind:'explicit-native-favourite-confirm',epoch:state.epoch,
  revision:state.snapshot.formationRevision,
  choice:{pointerKey:h.asuna.toString(),localOwnedId:72}
 });
 assert.ok(favourite);assert.equal(favourite.path,'/v1/favorite');
 assert.equal(favourite.body.character_id,12001);
 assert.equal(core.releaseGates().nativePartyFavouriteConfirmationPlannerConnected,true);
 assert.equal(core.releaseGates().actualPartyAndFavouriteActionCallbacks,false);
});
test('Frida-native confirmation rejects unowned DummyDriver candidate and locally forged catalogue ID',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const core=h.ctx.SAOMDR5CombinedSource;
 const frame=h.ctx.SAOMDR5OriginalVerifierBridge.current();
 assert.equal(core.previewNativePartyConfirmation({
  kind:'explicit-native-party-confirm',epoch:frame.epoch,
  revision:frame.snapshot.formationRevision,
  slots:[{slot:1,pointerKey:h.asuna.toString(),localOwnedId:72}]
 }),null);
 assert.equal(core.previewNativeFavouriteConfirmation({
  kind:'explicit-native-favourite-confirm',epoch:frame.epoch,
  revision:frame.snapshot.formationRevision,
  choice:{pointerKey:h.kirito.toString(),localOwnedId:11001}
 }),null);
});
test('Frida-native Party preview expires on fresh profile verification and on native model mutation',()=>{
 const h=makeHarness({extra:true});h.runProfile();h.emitAccessor();
 const core=h.ctx.SAOMDR5CombinedSource;
 const frame=h.ctx.SAOMDR5OriginalVerifierBridge.current();
 const choice={
  kind:'explicit-native-party-confirm',epoch:frame.epoch,
  revision:frame.snapshot.formationRevision,
  slots:[{slot:1,pointerKey:h.asuna.toString(),localOwnedId:72}]
 };
 assert.ok(core.previewNativePartyConfirmation(choice));
 h.runProfile();
 assert.equal(core.previewNativePartyConfirmation(choice),null);
 h.emitAccessor(); // still cannot use an event from the previous verifier epoch
 assert.equal(core.previewNativePartyConfirmation(choice),null);
 const fresh=h.ctx.SAOMDR5OriginalVerifierBridge.current();
 const current={...choice,epoch:fresh.epoch};
 assert.ok(core.previewNativePartyConfirmation(current));
 h.d.chars.set(h.asuna.addr,{local:72,master:99999});
 assert.equal(core.previewNativePartyConfirmation(current),null);
});

test('connected Character Detail refuses to return a previous account card when v0.5a verification refreshes mid-lookup',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const original=h.ctx.SAOMDR5NativeSceneProjection;
 h.ctx.SAOMDR5NativeSceneProjection={
  ...original,
  resolveR5OwnedCharacterDetail:(...args)=>{
   const result=original.resolveR5OwnedCharacterDetail(...args);
   h.runProfile(); // original v0.5a verifier increments generation DURING lookup
   return result;
  }
 };
 const detail=h.ctx.SAOMDR5CombinedSource.readAuthenticatedCharacterDetail({
  originalPointerKey:h.kirito.toString(),localNativeOwnedId:71
 });
 assert.equal(detail,null,'old server Level1/detail must not escape into newer account epoch');
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().authenticatedNativeSceneModelReady,false);
});

test('combined R5 dispose detaches original native hooks and keeps v0.5a originals pass-through without stale Party/Inventory',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const core=h.ctx.SAOMDR5CombinedSource;
 assert.ok(core.readAuthenticatedScenes());
 assert.equal(core.releaseGates().scopedNativeSourceAttached,true);
 assert.equal(h.d.handles.filter(x=>!x.detached).length,4);
 h.ctx.rpc.exports.dispose();
 assert.equal(h.d.handles.filter(x=>!x.detached).length,0);
 const gates=core.releaseGates();
 assert.equal(gates.scopedNativeSourceAttached,false);
 assert.equal(gates.realOriginalVerifierHooked,false);
 assert.equal(gates.originalOwnedPointerIndexReady,false);
 assert.equal(gates.readyForUserApkInstall,false);
 assert.equal(h.ctx.SAOMDR5OriginalVerifierBridge.current(),null);
 assert.equal(core.readAuthenticatedScenes(),null);
 assert.equal(core.resolveReadOnlyFormation(),null);
 h.runProfile(); // legitimate original Java method can still execute
 assert.equal(h.ctx.SAOMDR5OriginalVerifierBridge.current(),null);
 assert.equal(core.readAuthenticatedScenes(),null);
 assert.throws(()=>h.ctx.rpc.exports.init('again'),/already initialized/);
});

test('second ORIGINAL 0x11B9DB4 direct-copy/filter path uses the SAME owned-only receiver, not the global native roster',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const gates=h.ctx.SAOMDR5CombinedSource.releaseGates();
 assert.equal(gates.originalSecondDirectReceiverCallerPinned,true);
 const input=h.fullSource(h.kirito,h.asuna);
 const state={returnAddress:h.base.add(0x11b9db8)},args=[h.ptr(0),input];
 h.hook(0x11abc4c).callbacks.onEnter.call(state,args);
 assert.notEqual(args[1].addr,input.addr,'only receiver x1 local view is substituted');
 const begin=args[1].readPointer(),end=args[1].add(8).readPointer();
 assert.equal(end.sub(begin).toUInt32(),8);
 assert.equal(begin.readPointer().addr,h.kirito.addr);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalSecondDirectReceiverHits,1);
 assert.equal(h.header.readPointer().addr,h.begin.addr,'original global vector untouched');
 h.hook(0x11abc4c).callbacks.onLeave.call(state);
 assert.equal(state.r5Storage,null,'temporary receiver vector lifetime ends on leave');
});
test('second direct original receiver is empty fail-closed if real v0.5a authentication did not succeed',()=>{
 const h=makeHarness({hasBackend:false});h.runProfile();h.emitAccessor();
 const source=h.fullSource(h.kirito,h.asuna);
 const args=[h.ptr(0),source];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11b9db8)
 },args);
 assert.notEqual(args[1].addr,source.addr);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
});
test('second receiver route stays inactive if ONE exact original direct-copy caller opcode mismatches',()=>{
 const h=makeHarness({corruptDirectSource:true});
 h.runProfile();h.emitAccessor();
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalSecondDirectReceiverCallerPinned,false);
 const source=h.fullSource(h.kirito,h.asuna),args=[h.ptr(0),source];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11b9db8)
 },args);
 assert.equal(args[1].addr,source.addr,'unverified original caller must never be intercepted');
 // The previously proven virtual Member Selection route remains available.
 const virtual=[h.ptr(0),source];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11ac6e0)
 },virtual);
 assert.notEqual(virtual[1].addr,source.addr);
 assert.equal(virtual[1].readPointer().readPointer().addr,h.kirito.addr);
});
test('other direct BL from original manifest 0x11B9EBC intentionally NOT scoped: x1 vector provenance unproven',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const source=h.fullSource(h.kirito,h.asuna),args=[h.ptr(0),source];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11b9ec0)
 },args);
 assert.equal(args[1].addr,source.addr);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().unprovenOtherDirectCallerIntercepted,false);
});

test('exact original direct BL encodings independently resolve to accessor/copy/filter/SAME receiver addresses',()=>{
 const bl=(site,target)=>{
  const byteDelta=target-site;
  assert.ok(byteDelta%4===0,'signed ARM64 BL displacement must be 4-byte aligned');
  const words=byteDelta/4;
  assert.ok(words>=-(1<<25)&&words<(1<<25));
  return (0x94000000|(words&0x03ffffff))>>>0;
 };
 assert.equal(bl(0x11b9d94,0xdda7f0),0x97f08297);
 assert.equal(bl(0x11b9da0,0xcb060c),0x97ebda1b);
 assert.equal(bl(0x11b9da8,0xfa697c),0x97f7b2f5);
 assert.equal(bl(0x11b9db4,0x11abc4c),0x97ffc7a6);
 assert.equal(0x11b9db4+4,0x11b9db8);
});

test('combined R5 real original Kirito catalogue stat reference uses the current SAME-epoch genuine owned Level1 object',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 const core=h.ctx.SAOMDR5CombinedSource;
 const source=core.readAuthenticatedStarterStatReference();
 assert.ok(source,'current verified Kirito must have original static stat provenance');
 assert.equal(source.scope,'r5-owned-original-kirito-static-stat-research');
 assert.equal(source.masterId,11001);
 assert.equal(source.serverLevel,1);
 assert.equal(source.backendOwnedId,68996);
 assert.equal(source.originalNativeLocalId,71);
 assert.equal(source.statReference.statStructs.hp.base_value,1090);
 assert.equal(source.statReference.statStructs.attack.base_value,263);
 assert.equal(source.statReference.statStructs.defense.base_value,211);
 assert.equal(source.sourceStatBaseValueIsActualPlayableLevel1,false);
 assert.equal(source.completeNativeLevelHydrationImplemented,false);
 assert.equal(source.fullNativeStatGetterFormulaProven,false);
 assert.equal(source.originalGlobalVectorChanged,false);
 assert.equal(source.originalNativeSaveChanged,false);
 assert.equal(core.releaseGates().originalKiritoStatSourceConnected,true);
 assert.equal(core.releaseGates().actualPlayableNativeLevel1StatFormulaVerified,false);
 assert.equal(core.releaseGates().readyForUserApkInstall,false);
});
test('combined R5 original Kirito reference is independent of later authentically chosen Asuna Party1 or Favourite',()=>{
 const h=makeHarness({extra:true,leader:12001,favourite:12001});
 h.runProfile();h.emitAccessor();
 const core=h.ctx.SAOMDR5CombinedSource;
 const scene=core.readAuthenticatedScenes();
 assert.equal(scene.ownedInventoryCount,2);
 assert.equal(scene.party[0].masterCharacterId,12001);
 assert.equal(scene.favourite.masterCharacterId,12001);
 const stat=core.readAuthenticatedStarterStatReference();
 assert.ok(stat);
 assert.equal(stat.masterId,11001);
 assert.equal(stat.originalNativeLocalId,71);
 assert.equal(core.readAuthenticatedScenes().party[0].masterCharacterId,12001);
 assert.equal(h.ctx.SAOMDR5OriginalVerifierBridge.current().snapshot.formationRevision,1);
});
test('no original v0.5a verification, missing native index or changed original global vector blocks stat research',()=>{
 const h=makeHarness();
 assert.equal(h.ctx.SAOMDR5CombinedSource.readAuthenticatedStarterStatReference(),null);
 h.runProfile();
 assert.equal(h.ctx.SAOMDR5CombinedSource.readAuthenticatedStarterStatReference(),null);
 h.emitAccessor();
 assert.ok(h.ctx.SAOMDR5CombinedSource.readAuthenticatedStarterStatReference());
 h.d.mem.set(h.header.addr,h.ptr(0x660000));
 assert.equal(h.ctx.SAOMDR5CombinedSource.readAuthenticatedStarterStatReference(),null);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().readyForUserApkInstall,false);
});
test('original verifier refresh during native stat view lookup never returns earlier account reference',()=>{
 const h=makeHarness();h.runProfile();h.emitAccessor();
 h.setMasterReadObserver(()=>{
  h.setMasterReadObserver(null);
  h.runProfile(); // v0.5a increments generation mid native pointer revalidation
 });
 const result=h.ctx.SAOMDR5CombinedSource.readAuthenticatedStarterStatReference();
 assert.equal(result,null);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().originalOwnedPointerIndexReady,false);
 h.emitAccessor();
 assert.ok(h.ctx.SAOMDR5CombinedSource.readAuthenticatedStarterStatReference());
 h.ctx.rpc.exports.dispose();
 assert.equal(h.ctx.SAOMDR5CombinedSource.readAuthenticatedStarterStatReference(),null);
});
