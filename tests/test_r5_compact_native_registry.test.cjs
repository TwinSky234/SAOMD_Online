'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const vm=require('node:vm');

function loadRegistry(){
 const source=fs.readFileSync(path.join(__dirname,'..','client',
  'r5_compact_native_registry.js'),'utf8');
 const context=vm.createContext({});
 new vm.Script(source,{filename:'r5_compact_native_registry.js'}).runInContext(context);
 return context.SAOMDR5CompactNativeRegistry;
}
const rows=(extra=[])=>[
 {masterId:11001,backendOwnedId:68996,localId:1},
 {masterId:524019,backendOwnedId:68997,localId:2},
 ...extra
];

test('compact registry translates legacy backend IDs but preserves compact IDs',()=>{
 const r=loadRegistry();
 assert.equal(r.publish(rows(),'boot'),1);
 assert.deepEqual(JSON.parse(JSON.stringify(r.translate(68997))),
  {value:2,changed:true,kind:'legacy-backend-id',masterId:524019,backendOwnedId:68997});
 assert.deepEqual(JSON.parse(JSON.stringify(r.translate(2))),
  {value:2,changed:false,kind:'compact',masterId:524019});
 assert.equal(r.translate(0).value,0);
 assert.equal(r.translate(123456).kind,'unknown');
});

test('future owners append compact IDs independent of inventory order',()=>{
 const r=loadRegistry();
 r.publish(rows(),'boot');
 const grown=[
  {masterId:777003,backendOwnedId:70010,localId:4},
  {masterId:11001,backendOwnedId:68996,localId:1},
  {masterId:777002,backendOwnedId:70005,localId:3},
  {masterId:524019,backendOwnedId:68997,localId:2}
 ];
 r.publish(grown,'scout-recovery');
 assert.equal(r.translate(70005).value,3);
 assert.equal(r.translate(70010).value,4);
 assert.equal(r.translate(3).changed,false);
 assert.equal(r.status().count,4);
});

test('registry fails closed if a preexisting owner is renumbered',()=>{
 const r=loadRegistry();
 r.publish(rows(),'boot');
 assert.throws(()=>r.publish([
  {masterId:11001,backendOwnedId:68996,localId:1},
  {masterId:524019,backendOwnedId:68997,localId:3}
 ],'bad'),/canonical|changed/);
});

test('registry rejects a backend/native namespace collision',()=>{
 const r=loadRegistry();
 assert.throws(()=>r.publish([
  {masterId:11001,backendOwnedId:68996,localId:1},
  {masterId:20002,backendOwnedId:3,localId:2},
  {masterId:20003,backendOwnedId:70000,localId:3}
 ],'bad'),/namespace numeric collision/);
});


test('100-owner append-only growth keeps every prior compact ID stable',()=>{
 const r=loadRegistry();
 const all=[{masterId:11001,backendOwnedId:68996,localId:1}];
 for(let i=2;i<=100;i++){
  all.push({masterId:600000+i,backendOwnedId:68995+i,localId:i});
  // Deliberately scramble JSON/inventory order on every publish.
  const current=all.slice().sort((a,b)=>((a.masterId*17)%101)-((b.masterId*17)%101));
  r.publish(current,'growth-'+i);
  assert.equal(r.status().count,i);
  for(const row of all){
   assert.equal(r.translate(row.backendOwnedId).value,row.localId);
   assert.equal(r.translate(row.localId).value,row.localId);
  }
 }
 assert.equal(r.snapshot().count,100);
});
