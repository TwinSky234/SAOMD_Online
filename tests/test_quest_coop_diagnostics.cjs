const test=require('node:test'),assert=require('node:assert/strict');
const {installQuestCoopDiagnostics}=require('../client/quest_coop_restore.js');
const pins=new Map([[0xde7060,0xa9bc5ff8],[0xde74e4,0xa9bd57f6],[0xde7794,0xa9bd57f6],
 [0xe2f488,0xa9bb67fa],[0xe2ef58,0xa9bb67fa],[0xc99860,0xa9bd57f6]]);
function harness(bad){
 const hooks=new Map(),events=[];
 const game={name:'libcocos2dcpp.so',size:40330504,base:{add(r){return {r,readU32:()=>r===bad?0:pins.get(r)};}}};
 const env={Process:{arch:'arm64'},Interceptor:{attach(p,cb){hooks.set(p.r,cb);return {detach(){}};}}};
 return {game,env,hooks,events,report:(event,data)=>events.push({event,...data})};
}
test('all native guards are checked before any quest hook is installed',()=>{
 for(const r of pins.keys()){
  const h=harness(r);assert.throws(()=>installQuestCoopDiagnostics(h.game,h.env,h.report));assert.equal(h.hooks.size,0);
 }
});
test('diagnostics report the actual number without replacing the request',()=>{
 const h=harness();installQuestCoopDiagnostics(h.game,h.env,h.report);
 h.hooks.get(0xde74e4).onEnter([null,{toInt32:()=>12345}]);
 assert.deepEqual(h.events.at(-1),{event:'quest-joinNumber-enter',number:12345});
 assert.equal(h.hooks.size,6);assert.equal(h.events[0].event,'quest-entry-diagnostics-ready');
});
