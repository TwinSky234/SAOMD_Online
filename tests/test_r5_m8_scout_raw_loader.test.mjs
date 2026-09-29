import test from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import vm from 'node:vm';
import {assembleM8ScoutRawSource} from '../tools/build_r5_m8_scout_raw_agent.mjs';
import {K1_SHA} from '../tools/build_r5_owned_raw_agent.mjs';
import {frida} from './helpers/r5_k1_fixture.cjs';

const java='var SAOMDM7Java={default:{}};/*'+('locked-test-iife-'.repeat(80))+'*/';
test('M8 standalone Scout is one raw executable, original proven K1 prefix byte-identical',()=>{
 const r=assembleM8ScoutRawSource(java);
 const k1=fs.readFileSync('client/r5_kirito_only_dummy_bootstrap_pilot.js','utf8');
 assert.equal(crypto.createHash('sha256').update(k1).digest('hex'),K1_SHA);
 assert.ok(r.source.startsWith(k1));
 assert.equal(r.originalK1PrefixSHA256,K1_SHA);
 assert.equal(r.defaultClientBannerId,555001);
 assert.equal(r.originalMasterCount,JSON.parse(
  fs.readFileSync('client/client555_roster.json','utf8')).masters.length);
 assert.equal(r.newGatewayDexRequired,true);
 assert.equal(r.serverBannerUpdatesDoNotRequireNewApk,true);
 assert.equal(r.doesNotInstallOrSign,true);
 assert.equal(r.androidGameplayVerified,false);
 assert.ok(!r.source.startsWith('📦'));
 new vm.Script(r.source);
});
test('compiled Java IIFE dollar metacharacters survive literal raw builder replacement unchanged',()=>{
 const tricky='var SAOMDM7Java={default:{}};/*'+
  ('dollartest('M8 includes native result/one-time Java transport/default-first Scout list without legacy 952 merge',()=>{middle$back
 const r=assembleM8ScoutRawSource(java);
 for(const match of [
  'globalThis.SAOMDR5OriginalMasterIds=Object.freeze(',
  'globalThis.SAOMDR5ScoutTransport',
  'globalThis.SAOMDScoutLive',
  'globalThis.SAOMDScoutPreview',
  'SAOMDM8ScoutInstaller',
  'org.cocos2dx.lib.SaomdStandaloneScoutGateway',
  'function validateInGameScoutPreview(',
  'function reconcileInGameScoutDraw(',
  'function prepareR5ScoutNativeDelivery(',
  'original-scout-default-list-installed-server-charged-switch',
  'scout-gateway-absent-or-native-hooks-unavailable-k1-retained'
 ])assert.ok(r.source.includes(match),match);
 for(const forbidden of ['scout-live-reply-','/v1/player-state/merge-local',
  'nativeLevel=1-on-start','classes.dex-overwrite'])assert.ok(!r.source.includes(forbidden),forbidden);
});
test('x86/failed optional/absent new Java class never disables already verified Kirito-only K1',()=>{
 const m=frida(assembleM8ScoutRawSource(java).source);
 assert.equal(m.api.status().k1.filterHookAttached,true);
 for(let i=0;i<953;i++)assert.equal(m.lookup(36011+i,12345),0);
 assert.equal(m.lookup(11001,12345),12345);
 m.loopEnd();m.sampleAccessor();
 assert.equal(m.api.status().k1.completedRun.exactOriginalSourceShape,true);
 assert.equal(m.logs.find(x=>x.event==='shared-original-character-vector-read').globalNativeCount,1);
 assert.equal(m.api.status().scout,null);
 m.api.dispose();
});
test('repeat build deterministic, source has only one optional direct eval and only one original native init',()=>{
 const a=assembleM8ScoutRawSource(java);
 const b=assembleM8ScoutRawSource(java);
 assert.equal(a.sha256,b.sha256);
 assert.equal(a.source,b.source);
 assert.equal((a.source.match(/original\.init\(stage\);/g)||[]).length,1);
 assert.equal((a.source.match(/SAOMDM8ScoutInstaller\.arm\(\)/g)||[]).length,1);
});
+String.fromCharCode(39)+'post
 const r=assembleM8ScoutRawSource(java);
 for(const match of [
  'globalThis.SAOMDR5OriginalMasterIds=Object.freeze(',
  'globalThis.SAOMDR5ScoutTransport',
  'globalThis.SAOMDScoutLive',
  'globalThis.SAOMDScoutPreview',
  'SAOMDM8ScoutInstaller',
  'org.cocos2dx.lib.SaomdStandaloneScoutGateway',
  'function validateInGameScoutPreview(',
  'function reconcileInGameScoutDraw(',
  'function prepareR5ScoutNativeDelivery(',
  'original-scout-default-list-installed-server-charged-switch',
  'scout-gateway-absent-or-native-hooks-unavailable-k1-retained'
 ])assert.ok(r.source.includes(match),match);
 for(const forbidden of ['scout-live-reply-','/v1/player-state/merge-local',
  'nativeLevel=1-on-start','classes.dex-overwrite'])assert.ok(!r.source.includes(forbidden),forbidden);
});
test('x86/failed optional/absent new Java class never disables already verified Kirito-only K1',()=>{
 const m=frida(assembleM8ScoutRawSource(java).source);
 assert.equal(m.api.status().k1.filterHookAttached,true);
 for(let i=0;i<953;i++)assert.equal(m.lookup(36011+i,12345),0);
 assert.equal(m.lookup(11001,12345),12345);
 m.loopEnd();m.sampleAccessor();
 assert.equal(m.api.status().k1.completedRun.exactOriginalSourceShape,true);
 assert.equal(m.logs.find(x=>x.event==='shared-original-character-vector-read').globalNativeCount,1);
 assert.equal(m.api.status().scout,null);
 m.api.dispose();
});
test('repeat build deterministic, source has only one optional direct eval and only one original native init',()=>{
 const a=assembleM8ScoutRawSource(java);
 const b=assembleM8ScoutRawSource(java);
 assert.equal(a.sha256,b.sha256);
 assert.equal(a.source,b.source);
 assert.equal((a.source.match(/original\.init\(stage\);/g)||[]).length,1);
 assert.equal((a.source.match(/SAOMDM8ScoutInstaller\.arm\(\)/g)||[]).length,1);
});
+String.fromCharCode(96)).repeat(110)+
  '*/';
 const script=assembleM8ScoutRawSource(tricky).source;
 const embedded=[...script.matchAll(/eval\(("(?:[^"\\]|\\.)*")\);/g)];
 assert.equal(embedded.length,1);
 const optional=JSON.parse(embedded[0][1]);
 assert.ok(optional.startsWith(tricky),'exact reviewed Frida Java dependency preserved');
 new vm.Script(script);
});
test('M8 includes native result/one-time Java transport/default-first Scout list without legacy 952 merge',()=>{
 const r=assembleM8ScoutRawSource(java);
 for(const match of [
  'globalThis.SAOMDR5OriginalMasterIds=Object.freeze(',
  'globalThis.SAOMDR5ScoutTransport',
  'globalThis.SAOMDScoutLive',
  'globalThis.SAOMDScoutPreview',
  'SAOMDM8ScoutInstaller',
  'org.cocos2dx.lib.SaomdStandaloneScoutGateway',
  'function validateInGameScoutPreview(',
  'function reconcileInGameScoutDraw(',
  'function prepareR5ScoutNativeDelivery(',
  'original-scout-default-list-installed-server-charged-switch',
  'scout-gateway-absent-or-native-hooks-unavailable-k1-retained'
 ])assert.ok(r.source.includes(match),match);
 for(const forbidden of ['scout-live-reply-','/v1/player-state/merge-local',
  'nativeLevel=1-on-start','classes.dex-overwrite'])assert.ok(!r.source.includes(forbidden),forbidden);
});
test('x86/failed optional/absent new Java class never disables already verified Kirito-only K1',()=>{
 const m=frida(assembleM8ScoutRawSource(java).source);
 assert.equal(m.api.status().k1.filterHookAttached,true);
 for(let i=0;i<953;i++)assert.equal(m.lookup(36011+i,12345),0);
 assert.equal(m.lookup(11001,12345),12345);
 m.loopEnd();m.sampleAccessor();
 assert.equal(m.api.status().k1.completedRun.exactOriginalSourceShape,true);
 assert.equal(m.logs.find(x=>x.event==='shared-original-character-vector-read').globalNativeCount,1);
 assert.equal(m.api.status().scout,null);
 m.api.dispose();
});
test('repeat build deterministic, source has only one optional direct eval and only one original native init',()=>{
 const a=assembleM8ScoutRawSource(java);
 const b=assembleM8ScoutRawSource(java);
 assert.equal(a.sha256,b.sha256);
 assert.equal(a.source,b.source);
 assert.equal((a.source.match(/original\.init\(stage\);/g)||[]).length,1);
 assert.equal((a.source.match(/SAOMDM8ScoutInstaller\.arm\(\)/g)||[]).length,1);
});
