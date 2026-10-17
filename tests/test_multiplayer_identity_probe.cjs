'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict');
const {validateMultiplayerMapping,publishStaticTownMapping,installMultiplayerIdentityProbe}=require('../client/multiplayer_identity_probe.js');
const good={ready:true,version:1,build:555,scope:'registered-multiplayer-identity',complete:true,
  player_id:'11111111-1111-4111-8111-111111111111',player_code:'SAO-'+'A'.repeat(20),native_user_id:'100000000'};
test('accept fresh mapping using complete exact contract',()=>assert.equal(validateMultiplayerMapping(good),good));
test('reject incomplete, stale version, malformed account or unsafe numeric mapping',()=>{
  for(const x of [null,{...good,ready:false},{...good,complete:false},{...good,build:554},
    {...good,scope:'offline'}, {...good,player_id:'1'}, {...good,player_code:'other'},
    ...['1','0','2147483648','100000000.0',100000000].map(native_user_id=>({...good,native_user_id}))])
    assert.throws(()=>validateMultiplayerMapping(x));
});
function recordFixture(protection='rw-',size=24,failRead=false){
 const cells=new Map(),writes=[];
 class P {
  constructor(n){this.n=n;}add(n){return new P(this.n+n);}compare(p){return Math.sign(this.n-p.n);}isNull(){return this.n===0;}
  equals(p){return this.n===p.n;}writePointer(p){cells.set(this.n,p);writes.push([this.n,p.n]);}
  writeU64(v){assert.notEqual(typeof v,'string');cells.set(this.n,String(v));writes.push([this.n,String(v)]);}
  readPointer(){return cells.get(this.n);}readU64(){return {toString:()=>failRead?'bad':cells.get(this.n)};}
 }
 const game={base:new P(0x10000000),size:0x3000000};
 const profile={version:1,patchedSha256:'482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58',townVtableRva:0x2278c58,recordRva:0x269b480};
 const env={uint64:v=>({toString:()=>String(v)}),Process:{findRangeByAddress:()=>({base:game.base.add(profile.recordRva),size,protection})}};
 return {game,profile,env,cells,writes,slot:game.base.n+profile.recordRva};
}
test('publish only guarded mapping record, invalidate wire first and commit wire last',()=>{
 const f=recordFixture();publishStaticTownMapping(f.profile,good,'1',f.game,f.env);
 assert.deepEqual(f.writes,[[f.slot+16,'0'],[f.slot,f.game.base.n+0x2278c58],[f.slot+8,'1'],[f.slot+16,'100000000']]);
});
test('reject nonwritable or undersized slot and invalid profile without writes',()=>{
 for(const f of [recordFixture('r--'),recordFixture('rw-',23)]){
  assert.throws(()=>publishStaticTownMapping(f.profile,good,'1',f.game,f.env));assert.equal(f.writes.length,0);
 }
 const f=recordFixture();f.profile.recordRva=f.game.size-23;
 assert.throws(()=>publishStaticTownMapping(f.profile,good,'1',f.game,f.env));assert.equal(f.writes.length,0);
});
test('failed mapping readback leaves native bridge disabled',()=>{
 const f=recordFixture('rw-',24,true);
 assert.throws(()=>publishStaticTownMapping(f.profile,good,'1',f.game,f.env));assert.equal(f.cells.get(f.slot+16),'0');
});
test('JNI callback handoff requires native scene readiness and exact slot/source readback',()=>{
 const f=recordFixture();f.profile.recordRva=40330480;f.slot=f.game.base.n+f.profile.recordRva;
 const api=f.game.base.add(0x40000000);let stage=1,numeric='100000000';
 f.cells.set(f.game.base.n+0x24abf60,api);f.cells.set(api.n+0x80,'1');
 f.env.Process.findRangeByAddress=p=>({base:p,size:0x1000,protection:'rw-'});
 f.env.Module={getGlobalExportByName(){throw Error('No JNI polling allowed');}};
 f.env.NativeFunction=function(symbol){return (...args)=>{
  if(symbol==='st_configure_identity'){assert.equal(args[0].n,f.slot);return 1;}
  if(symbol==='st_identity_status')return stage;
  if(symbol==='st_identity_numeric')return {toString:()=>numeric};
  throw Error('Unexpected native method');
 };};
 const probe=installMultiplayerIdentityProbe(f.game,f.env,()=>{},f.profile);
 probe.bindNativeBridge({getExportByName:n=>n});
 for(let i=0;i<100;i++)probe.poll(); // Native callback path does not call Java from Town.
 assert.throws(()=>probe.mapping(),/not ready/);
 f.cells.set(f.slot,f.game.base.add(0x2278c58));f.cells.set(f.slot+8,'1');f.cells.set(f.slot+16,numeric);stage=5;
 assert.deepEqual(probe.mapping(),{native_user_id:numeric,local_native_user_id:'1'});
 f.cells.set(api.n+0x80,'2');assert.throws(()=>probe.mapping(),/drift/);
 f.cells.set(api.n+0x80,'1');numeric='2147483648';assert.throws(()=>probe.mapping(),/rejected/);
});
