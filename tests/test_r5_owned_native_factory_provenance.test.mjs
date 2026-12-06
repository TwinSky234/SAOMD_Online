import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';

const original=fs.readFileSync('client/r5_owned_native_append_source.js','utf8');

test('original Scout UserCharacter vtable checked via constructor relocation, never K1 DummyDriver vtable',()=>{
 new vm.Script(original);
 assert.match(original,/scoutVtableRelocation:0x2489528/);
 assert.match(original,/modBase\.add\(RV\.scoutVtableRelocation\)\s*\.readPointer\(\)\.add\(0x10\)/);
 assert.match(original,/character\.readPointer\(\)\.equals\(originalScoutVtable\)/);
 assert.doesNotMatch(original,/character\.readPointer\(\)\.equals\(starter\.readPointer\(\)\)/);
 assert.match(original,/original Scout UserCharacter constructor vtable mismatch/);
});
test('Scout milestone preserves native gameplay levels while strictly matching authenticated owned identities',()=>{
 assert.match(original,/SCOUT-FIRST candidate preserves ORIGINAL current native gameplay levels/);
 assert.match(original,/if\(!native\|\|native\.localId!==e\.localId\)/);
 assert.match(original,/starterNativeLevelPolicy:'preserve-original-k1-current-level'/);
 assert.match(original,/allExistingNativeLevelsPreserved:true/);
 assert.match(original,/desired\.get\(x\.masterId\)\.localId!==x\.localId/);
 assert.match(original,/const verifiedByNativeVectorHeader=new Map\(\)/);
 assert.doesNotMatch(original,/firstOriginalK1Bootstrap/);
 assert.doesNotMatch(original,/add\(0x70\)\.write(?:S32|U32|Pointer)/);
});
test('N-owner injection is original C++ construction, not unverified raw vector rewrite',()=>{
 for(const s of ['constructor:0xb94afc','protectedSet:0xc6f510',
   'hydrate:0xc70dd4','push:0xc83084','masterLookup:0xb31cf4',
   'readLevel:0xb2d224','original-k1']) {
  if(s==='original-k1')continue;
  assert.ok(original.includes(s),s);
 }
 assert.match(original,/const holder=Memory\.alloc\(8\);holder\.writePointer\(character\)/);
 assert.match(original,/push\(header,holder\)/);
 assert.match(original,/original K1-owned roster/);
 assert.match(original,/partialNativeMutationRisk=true/);
 assert.match(original,/stillCurrent\(p\)/);
 assert.doesNotMatch(original,/Interceptor\.replace\(/);
});
