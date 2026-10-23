'use strict';
const test=require('node:test'),assert=require('node:assert/strict');
const {installQuestCoopDirectory,coopTranslateIdentity}=require('../client/quest_coop_directory.js');
const PROFILE=require('../analysis/p44869-multiplayer/party-uid-reader-v63.json');
function fixture(wire){
 const base=0x10000000,heap=0x50000000,buffer=Buffer.alloc(0x20000),hooks=new Map(),replacements=new Map();let cursor=heap;
 const pins=new Map([[0xde7060,0xa9bc5ff8],[0xde74e4,0xa9bd57f6],[0xde7794,0xa9bd57f6],[0xe2f488,0xa9bb67fa],[0xe2ef58,0xa9bb67fa],[0x13463f8,0xa9ba6ffc],[0x15323f0,0xa9bf7bfd],[0xdd3c48,0xa9bc5ff8],[0xde584c,0xa9bb67fa],[0x1346c14,0xa9bd57f6],[0xe30004,0xa9bd57f6],[0xd5e3b8,0xa9bd57f6],[0xc8a854,0xa9bd57f6],[0xc9becc,0xa9bd57f6],[0xc9a154,0xa9ba6ffc],[0x16ec128,0xaa0003e1],[0xdd8968,0xa9be4ff4],[0xde69e4,0xa9bc5ff8],[0xe2fb70,0xa9bb67fa],[0x1347988,0xa9bd57f6]]);
 class P{
  constructor(n){this.n=n;}add(n){return new P(this.n+n);}sub(p){return new P(this.n-p.n);}toInt32(){return this.n|0;}
  compare(p){return Math.sign(this.n-p.n);}equals(p){return this.n===p.n;}isNull(){return this.n===0;}replace(p){this.n=p.n;}
  readU32(){return pins.has(this.n-base)?pins.get(this.n-base):buffer.readUInt32LE(this.n-heap);}writeU32(n){buffer.writeUInt32LE(n,this.n-heap);return this;}
  readU8(){return buffer.readUInt8(this.n-heap);}writeU8(n){buffer.writeUInt8(n,this.n-heap);return this;}
  readU64(){return buffer.readBigUInt64LE(this.n-heap);}writeU64(n){buffer.writeBigUInt64LE(BigInt(n),this.n-heap);return this;}
  readPointer(){return new P(Number(this.readU64()));}writePointer(p){return this.writeU64(p.n);}
  writeByteArray(v){Buffer.from(v).copy(buffer,this.n-heap);return this;}readByteArray(n){if(this.n===base+PROFILE.wrapperRva)return Buffer.from(PROFILE.wrapperHex,'hex');const site=PROFILE.sites.find(s=>base+s.rva===this.n);if(site)return Buffer.from(site.patchedHex,'hex');return buffer.subarray(this.n-heap,this.n-heap+n);}
 }
 const alloc=n=>{const p=new P(cursor);cursor+=(n+7)&~7;return p;},api=alloc(0x100),owner=alloc(0x500);
 api.add(0x80).writeU64(1);owner.writePointer(new P(base+0x2278718));
 const env={SAOMDQuestUidReadPatch:PROFILE,Memory:{alloc},Process:{arch:'arm64',id:42,findRangeByAddress:p=>p.n>=heap&&p.n<heap+buffer.length?{base:new P(heap),size:buffer.length,protection:'rw-'}:null},
  NativeFunction:function(p){return ()=>p.n===base+0xdce210?api:undefined;},NativeCallback:function(f){return f;},
  File:function(){this.write=()=>{};this.flush=()=>{};this.close=()=>{};},
  Interceptor:{replace(p,c){replacements.set(p.n-base,c);},attach(p,c){hooks.set(p.n-base,c);return {detach(){}};}},
  SAOMDMultiplayerIdentityProbe:{mapping:()=>({native_user_id:wire,local_native_user_id:'1'})},uint64:BigInt,ptr:n=>new P(n)};
 const addon=installQuestCoopDirectory({name:'libcocos2dcpp.so',size:40330504,base:new P(base)},env);
 let resumed;addon.deferPartyStart(owner,()=>{},v=>{resumed=v;});hooks.get(0x15323f0).onLeave();assert.equal(resumed,'create');
 return {base,P,alloc,api,owner,env,hooks,addon,replacements};
}
test('both accounts publish different co-op wire IDs without editing account or input scalars',()=>{
 for(const wire of ['100000000','100000001']){
  const f=fixture(wire),{base,P,alloc,owner,hooks,api}=f;
  const hook=hooks.get(0xc8a854),key=alloc(8).writePointer(new P(base+0x1c074d9)),value=alloc(8).writeU64(1);
  for(const [caller,property,context]of [[0xc8a370,key,{x19:owner}],[0xc9928c,new P(base+0x248e3e0),{x19:owner}],[0xc9bbc0,new P(base+0x248e3e8),{x21:owner}]]){
   const args=[alloc(8),property,value];hook.onEnter.call({returnAddress:new P(base+caller),context},args);
   assert.equal(args[2].readU64().toString(),wire);assert.equal(value.readU64(),1n);assert.equal(api.add(0x80).readU64(),1n);
  }
  for(const [caller,property,context]of [[0xc8a374,key,{x19:owner}],[0xc8a370,alloc(8).writePointer(new P(base+1)),{x19:owner}],[0xc8a370,key,{x19:alloc(8)}]]){
   const args=[alloc(8),property,value];hook.onEnter.call({returnAddress:new P(base+caller),context},args);assert.equal(args[2],value);
  }
 }
});
test('native reader replaces the shared getter and incoming-frame runtime hooks',()=>{
 const {hooks}=fixture('100000000');
 for(const site of [0x16ec128,0xc9a154,0xc9becc,0xc9a274,0xc9bfa0])assert.equal(hooks.has(site),false);
 assert.equal(hooks.has(0xc8a854),true);
});
test('party roster aliases only its own actor; remote mapped player and account ownership stay intact',()=>{
 const {alloc,owner,addon,api}=fixture('100000000'),rows=alloc(32);
 rows.writeU64(100000000);rows.add(8).writeU32(2);rows.add(16).writeU64(100000001);rows.add(24).writeU32(1);
 owner.add(0x318).writeU32(2);owner.add(0x2d0).writePointer(rows);owner.add(0x2d8).writePointer(rows.add(32));
 addon.aliasPartyRoster(owner);assert.equal(rows.readU64(),1n);assert.equal(rows.add(16).readU64(),100000001n);assert.equal(api.add(0x80).readU64(),1n);
});
test('identity translation rejects invalid mapping and preserves zero, peer and 64-bit unrelated IDs',()=>{
 const id={local_native_user_id:'1',native_user_id:'100000000'};
 for(const uid of ['0','100000001','4294967297'])assert.equal(coopTranslateIdentity(uid,id,'out'),uid);
 assert.throws(()=>coopTranslateIdentity('1',{...id,native_user_id:'1'},'out'));
});
test('profile requests are limited to distinct actors in the current joined Party',()=>{
 const {alloc,owner,addon}=fixture('100000000'),rows=alloc(48);
 rows.writeU64(1);rows.add(8).writeU32(1);rows.add(16).writeU64(100000001);rows.add(24).writeU32(2);
 rows.add(32).writeU64(100000002);rows.add(40).writeU32(3);
 owner.add(0x318).writeU32(1);owner.add(0x2d0).writePointer(rows);owner.add(0x2d8).writePointer(rows.add(48));
 owner.add(0x298).writeU8(5);owner.add(8+0x1b0).writeU32(15);
 assert.equal(addon.profileOwnerForPeer('100000001').equals(owner),true);
 assert.equal(addon.profileOwnerForPeer('100000002').equals(owner),true);
 for(const uid of ['1','100000000','100000003'])assert.equal(addon.profileOwnerForPeer(uid),null);
 owner.add(0x298).writeU8(6);assert.equal(addon.profileOwnerForPeer('100000001'),null);
});


test('ended binding retirement preserves a pending new join rather than creating another party',()=>{
 const {api,owner,addon,hooks,replacements}=fixture('100000000');
 replacements.get(0xde74e4)(api,12345);
 addon.partyRetire(owner,{preserveJoinIntent:true});
 let resumed;
 addon.deferPartyStart(owner,()=>{},v=>{resumed=v;});hooks.get(0x15323f0).onLeave();
 assert.equal(resumed,undefined,'pending join must keep waiting instead of becoming a create');
 addon.partyRetire(owner);
 addon.deferPartyStart(owner,()=>{},v=>{resumed=v;});hooks.get(0x15323f0).onLeave();
 assert.equal(resumed,'create','ordinary retirement still clears old join state');
});


test('retirement drops the completed binding own join intent so a later host request is not blocked',()=>{
 const {api,owner,addon,hooks,replacements}=fixture('100000000');
 replacements.get(0xde74e4)(api,12345);
 addon.deferPartyStart(owner,()=>{},()=>{});
 addon.partyRetire(owner,{preserveJoinIntent:true});
 let resumed;addon.deferPartyStart(owner,()=>{},v=>{resumed=v;});hooks.get(0x15323f0).onLeave();
 assert.equal(resumed,'create','only a genuinely newer intent survives ended-session retirement');
});
