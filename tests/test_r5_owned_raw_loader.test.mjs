import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import crypto from 'node:crypto';
import {assembleOwnedRawSource,K1_SHA} from '../tools/build_r5_owned_raw_agent.mjs';
import {frida} from './helpers/r5_k1_fixture.cjs';

// Pure local build fixture; the actual locked Java IIFE is built by CI separately.
const java='var SAOMDM7Java={default:{}};/*'+('locked-test-iife-'.repeat(80))+'*/';
test('raw final application begins with exact Android-proven K1; it is not entry.mjs VFS',()=>{
 const result=assembleOwnedRawSource(java);
 const original=fs.readFileSync('client/r5_kirito_only_dummy_bootstrap_pilot.js','utf8');
 assert.equal(crypto.createHash('sha256').update(original).digest('hex'),K1_SHA);
 assert.equal(result.source.slice(0,original.length),original);
 assert.equal(result.executableType,'raw-js-not-frida-compiled-vfs');
 assert.equal(result.notAnApk,true);
 assert.equal(result.androidVerified,false);
 assert.ok(!result.source.startsWith('📦'));
 new vm.Script(result.source);
 assert.ok(result.source.includes('SAOMDR5OwnedNativeHydrator'));
 assert.ok(result.source.indexOf('original.init(stage);')<
   result.source.lastIndexOf('eval('));
});
test('production-owned N roster addon error never disables original K1',()=>{
 const m=frida(assembleOwnedRawSource(java).source);
 // Fixture lacks Android Java/runtime factory pins, so optional initialization
 // MUST fail closed without impacting the original verified singleton filter.
 assert.equal(m.api.status().loader.optionalState,'unavailable-k1-retained');
 assert.equal(m.api.status().k1.filterHookAttached,true);
 for(let i=0;i<953;i++)assert.equal(m.lookup(36011+i,12345),0);
 assert.equal(m.lookup(11001,12345),12345);
 m.loopEnd();m.sampleAccessor();
 assert.equal(m.api.status().k1.completedRun.exactOriginalSourceShape,true);
 assert.equal(m.logs.find(x=>x.event==='shared-original-character-vector-read').globalNativeCount,1);
 m.api.dispose();assert.equal(m.hooks.size,0);
});
test('missing Java IIFE or malicious executable change rejected',()=>{
 assert.throws(()=>assembleOwnedRawSource(''),/locked Frida 17/);
 assert.throws(()=>assembleOwnedRawSource('var SAOMDM7Java={default:{}};'),/locked Frida 17/);
});
