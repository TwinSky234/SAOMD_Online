'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');

const root=path.join(__dirname,'..');
const bridge=fs.readFileSync(path.join(root,'client','r5_compact_formation_bridge.js'),'utf8');
const builder=fs.readFileSync(path.join(root,'tools','build_r5_m8_scout_raw_agent.mjs'),'utf8');
const provider=fs.readFileSync(path.join(root,'client','r5_boot_authenticated_owned_provider.js'),'utf8');
const append=fs.readFileSync(path.join(root,'client','r5_owned_native_append_source.js'),'utf8');

test('formation bridge covers central lookup plus all six formation character ID fields',()=>{
 assert.match(bridge,/lookup:0x00ddac2c/);
 assert.match(bridge,/get100:0x00ddac90/);
 assert.match(bridge,/get200:0x00ddadb0/);
 assert.match(bridge,/vectorF8:0x00ddaed0/);
 for(const offset of ['0x10','0x14','0x18','0x1c','0x20','0x24'])
  assert.ok(bridge.includes(offset),'missing formation field '+offset);
 assert.match(bridge,/centralLookupDirectCallers:24/);
 assert.match(bridge,/get100DirectCallers:5/);
 assert.match(bridge,/get200DirectCallers:5/);
 assert.match(bridge,/formationVectorDirectCallers:21/);
 assert.match(bridge,/gameApiFormationVectors/);
 assert.match(bridge,/exactOriginalOpcodePins:PIN\.length/);
 assert.match(bridge,/\[0x00ddac2c,0xa94fa809\]/);
 assert.match(bridge,/\[0x00ddaed0,0x9103e000\]/);
 assert.match(bridge,/gameApi\.add\(0xf8\)/);
 assert.match(bridge,/gameApi\.add\(0x110\)/);
 assert.match(bridge,/genericFutureOwners:true/);
 assert.match(bridge,/registry\.translate\(value\)/);
 assert.doesNotMatch(bridge,/68997\s*=>|524019\s*=>/);
});

test('boot, restore and Scout paths republish one compact registry',()=>{
 assert.match(provider,/registry\.publish\(frozenRows,'authenticated-boot-cache'\)/);
 assert.match(append,/publishCompactRegistry\(plan\.entries,'verified-owned-profile'\)/);
 assert.match(append,/publishCompactRegistry\(entries,'scout-recovery'\)/);
 assert.match(append,/publishCompactRegistry\(entries,'cached-owned-restore'\)/);
});

test('M8 final agent loads registry before boot provider and arms formation bridge',()=>{
 const registryAt=builder.indexOf("read('client/r5_compact_native_registry.js')");
 const providerAt=builder.indexOf("read('client/r5_boot_authenticated_owned_provider.js')");
 assert.ok(registryAt>=0&&providerAt>registryAt);
 assert.match(builder,/SAOMDR5CompactFormationBridge\.arm\(\)/);
 assert.match(builder,/SAOMDR5CompactFormationBridge\.dispose\(\)/);
 assert.doesNotMatch(builder,/read\('client\/r5_party_local_id_trace\.js'\)/);
 assert.match(builder,/!source\.includes\('SAOMDR5CompactNativeRegistry'\)/);
 assert.match(builder,/!source\.includes\('SAOMDR5CompactFormationBridge'\)/);
});
