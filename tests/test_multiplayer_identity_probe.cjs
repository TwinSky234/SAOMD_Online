'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict');
const {validateMultiplayerMapping,publishStaticTownMapping}=require('../client/multiplayer_identity_probe.js');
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
  constructor(n){this.n=n;}add(n){return new P(this.n+n);}compare(p){return Math.sign(this.n-p.n);}
  equals(p){return this.n===p.n;}writePointer(p){cells.set(this.n,p);writes.push([this.n,p.n]);}
  writeU64(v){cells.set(this.n,v);writes.push([this.n,v]);}
  readPointer(){return cells.get(this.n);}readU64(){return {toString:()=>failRead?'bad':cells.get(this.n)};}
 }
 const game={base:new P(0x10000000),size:0x3000000};
 const profile={version:1,patchedSha256:'482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58',townVtableRva:0x2278c58,recordRva:0x269b480};
 const env={Process:{findRangeByAddress:()=>({base:game.base.add(profile.recordRva),size,protection})}};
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
