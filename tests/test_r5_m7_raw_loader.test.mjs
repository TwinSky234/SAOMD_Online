import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import {assembleRawAgent,optionalSource,K1_SHA} from '../tools/build_r5_m7_raw_agent.mjs';
import {frida} from './helpers/r5_k1_fixture.cjs';
import crypto from 'node:crypto';

function assertOneKirito(m){
  assert.equal(m.api.status().k1.filterHookAttached,true);
  for(let i=0;i<953;i++)assert.equal(m.lookup(36011+i,i<2?0:12345),0);
  assert.equal(m.lookup(11001,12345),12345);
  m.loopEnd();m.sampleAccessor();
  assert.equal(m.api.status().k1.completedRun.exactOriginalSourceShape,true);
  assert.equal(m.logs.find(x=>x.event==='shared-original-character-vector-read').globalNativeCount,1);
}
for(const [name,optional] of [
  ['dependency evaluation exception',"throw Error('simulated Java import failure');"],
  ['optional syntax error','const = invalid;'],
  ['missing native addon','void 0;'],
  ['native initialization exception',`globalThis.SAOMDR5K2StarterLevel={armNative(){throw Error('native unavailable');},status(){return {};},dispose(){}};`],
  ['bridge initialization exception',`globalThis.SAOMDR5K2StarterLevel={armNative(){},armBridge(){throw Error('Java unavailable');},status(){return {};},dispose(){}};`]
])test(name+' cannot stop or detach K1',()=>{
  const m=frida(assembleRawAgent(optional).source);
  assert.equal(m.api.status().loader.optionalState,'unavailable-k1-retained');
  assertOneKirito(m);
  const count=m.logs.filter(x=>x.event==='pilot-init').length;
  m.api.init('again');assert.equal(m.logs.filter(x=>x.event==='pilot-init').length,count);
  m.api.dispose();assert.equal(m.hooks.size,0);
});
test('optional code executes after K1 is attached and can read its lexical state',()=>{
  const source=assembleRawAgent(`
    if(!base||!masterHook||disposed)throw Error('K1 must already be armed');
    globalThis.SAOMDR5K2StarterLevel={armNative(){},armBridge(){},
      status(){return {starter:STARTER,attached:!!masterHook};},dispose(){}};
  `).source;
  const m=frida(source);
  assert.equal(m.api.status().loader.optionalState,'evaluated');
  assert.equal(m.api.status().k2.starter,11001);
  assertOneKirito(m);
});
test('original opcode failure prevents optional native work',()=>{
  const m=frida(assembleRawAgent("throw Error('must not evaluate');").source,{[0x012be10c]:0});
  assert.equal(m.api.status().loader.optionalState,'k1-unavailable');
  assert.equal(m.hooks.size,0);
});
test('production optional composition loads existing gate and fails safely without Java',()=>{
  const optional=optionalSource('var SAOMDM7Java={default:{}};');
  const m=frida(assembleRawAgent(optional).source);
  assert.equal(m.api.status().loader.optionalState,'evaluated');
  assert.equal(m.api.status().k2.originalVerifierArmed,false);
  assert.equal(m.api.status().k2.verifiedWrites,0);
  assertOneKirito(m);
});
test('parent has exact proven K1 prefix, plain JS syntax and no installation claim',()=>{
  const k1=fs.readFileSync('client/r5_kirito_only_dummy_bootstrap_pilot.js');
  assert.equal(crypto.createHash('sha256').update(k1).digest('hex'),K1_SHA);
  const r=assembleRawAgent('');
  assert.equal(r.source.slice(0,k1.length),k1.toString());
  new vm.Script(r.source);
  assert.equal(r.deviceVerified,false);
  assert.equal(r.fullOwnedRosterImplemented,false);
});
