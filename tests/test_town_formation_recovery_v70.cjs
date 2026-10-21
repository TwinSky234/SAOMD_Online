const test=require('node:test'),assert=require('node:assert/strict');
const {chooseTownFormationRecovery}=require('../client/experimental/coop_peer_profile_v65.js');
const {installCoopPeerProfiles}=require('../client/experimental/coop_peer_profile_v65.js');
test('recover an existing owned current formation before an explicitly confirmed recovery choice',()=>{
 const fs=[{id:2,owner:'1',leader:20},{id:200,owner:'1',leader:8}],cs=[{id:20,owner:'1'},{id:8,owner:'1'}];
 assert.equal(chooseTownFormationRecovery('1',200,fs,cs,2),200);
 assert.equal(chooseTownFormationRecovery('1',0,fs,cs),null);
 assert.equal(chooseTownFormationRecovery('1',0,[...fs,{id:1,owner:'1',leader:20}],cs),null);
 assert.equal(chooseTownFormationRecovery('1',0,fs,cs,2),2);
 assert.equal(chooseTownFormationRecovery('1',99999,fs,cs,2),2);
});
test('early Town recovery works while scene identity is unavailable, without modifying inventory',()=>{
 const base=0x10000000,heap=0x50000000,b=Buffer.alloc(65536),pins=new Map([[0x12c0514,0xa9ba6ffc],[0x134973c,0xa9ba6ffc],
  [0x1596498,0xf9406ab4],[0x15a44ec,0x9100a000],[0x16ec128,0xaa0003e1],[0xe835a8,0xa9bd57f6]]);let cursor=heap,hook,identityCalls=0;
 class P{
  constructor(n){this.n=n;}add(n){return new P(this.n+n);}sub(p){return new P(this.n-p.n);}isNull(){return !this.n;}
  compare(p){return Math.sign(this.n-p.n);}equals(p){return this.n===p.n;}toInt32(){return this.n|0;}
  readU32(){return pins.has(this.n-base)?pins.get(this.n-base):b.readUInt32LE(this.n-heap);}writeU32(v){b.writeUInt32LE(v,this.n-heap);return this;}
  readU64(){return b.readBigUInt64LE(this.n-heap);}writeU64(v){b.writeBigUInt64LE(BigInt(v),this.n-heap);return this;}
  readPointer(){return new P(Number(this.readU64()));}writePointer(p){return this.writeU64(p.n);}
  writeByteArray(v){Buffer.from(v).copy(b,this.n-heap);return this;}
 }
 const alloc=n=>{const p=new P(cursor);cursor+=(n+7)&~7;return p;};
 const api=alloc(0x1000),user=alloc(0x100),formation=alloc(0x28),character=alloc(0x100),forms=alloc(8),chars=alloc(8);
 api.add(0x60).writePointer(user);api.add(0x80).writeU64(1);user.add(0x90).writeU32(999);
 formation.writeU32(2);formation.add(8).writeU64(1);formation.add(0x10).writeU32(20);
 character.add(0x10).writeU32(20);character.add(0x68).writeU64(1);forms.writePointer(formation);chars.writePointer(character);
 api.add(0xf8).writePointer(forms);api.add(0x100).writePointer(forms.add(8));api.add(0xe0).writePointer(chars);api.add(0xe8).writePointer(chars.add(8));
 const oldCharacter=Buffer.from(b.subarray(character.n-heap,character.n-heap+0x100));
 const env={SAOMDTownFormationRecoveryId:2,Process:{arch:'arm64',findRangeByAddress:p=>p.n>=heap&&p.n<heap+b.length?{base:new P(heap),size:b.length,protection:'rw-'}:null},
  Memory:{alloc,allocUtf8String:s=>{const p=alloc(s.length+1);p.writeByteArray(Buffer.from(s+'\0'));return p;}},ptr:n=>new P(n),
  NativeFunction:function(p){return (...args)=>p.n===base+0xdce210?api:p.n===base+0xddac2c?(args[1]===2?formation:new P(0)):p.n===base+0xd71a6c?200:new P(0);},
  NativeCallback:function(f){return f;},Interceptor:{replace(){},attach(p,cb){assert.equal(p.n-base,0xe835a8);hook=cb;return {detach(){}};}},
  SAOMDMultiplayerIdentityProbe:{mapping(){identityCalls++;throw Error('Native scene identity not ready');}}};
 const candidate=installCoopPeerProfiles({base:new P(base),name:'libcocos2dcpp.so',size:40330504},env,{});candidate.enable();hook.onEnter();
 assert.equal(identityCalls,0);assert.equal(user.add(0x90).readU32(),2);assert.equal(api.add(0x80).readU64(),1n);
 assert.deepEqual(b.subarray(character.n-heap,character.n-heap+0x100),oldCharacter);
 // Once selection is valid it stays untouched, even if the context differs.
 hook.onEnter();assert.equal(user.add(0x90).readU32(),2);
});
test('reject absent, ambiguous, foreign or empty formations and non-owned leaders',()=>{
 const f={id:2,owner:'1',leader:20},c={id:20,owner:'1'};
 for(const [local,fs,cs]of [['100000001',[f],[c]],['1',[],[c]],['1',[f,f],[c]],
  ['1',[{...f,owner:'2'}],[c]],['1',[{...f,leader:0}],[c]],['1',[f],[]],['1',[f],[{...c,owner:'2'}]],['1',[f],[c,c]]])
  assert.equal(chooseTownFormationRecovery(local,0,fs,cs,2),null);
});
