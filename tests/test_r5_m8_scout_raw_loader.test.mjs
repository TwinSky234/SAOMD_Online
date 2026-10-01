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
  ('dollar$&middle$$back$'+String.fromCharCode(39)+'post$'+String.fromCharCode(96)).repeat(110)+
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
test('Scout entry arms before optional owned Java bridge and retains native recovery if bridge is unavailable',()=>{
 const source=assembleM8ScoutRawSource(java).source;
 const scout=source.indexOf('if(globalThis.SAOMDM8ScoutInstaller)globalThis.SAOMDM8ScoutInstaller.arm();');
 const bridgeEvent=source.indexOf("report('owned-java-bridge-arm-enter');");
 const bridgeCall=source.indexOf('addon.armBridge();');
 const retained=source.indexOf("report('owned-java-bridge-unavailable-native-recovery-retained');");
 assert.ok(scout>=0,'Scout bootstrap call exists');
 assert.ok(bridgeEvent>scout,'Scout entry arms before bridge-enter diagnostic');
 assert.ok(bridgeCall>bridgeEvent,'owned Java bridge runs only after Scout entry arm');
 assert.ok(retained>bridgeCall,'failed optional Java bridge retains native recovery hydrator');
});
test('R2 early Java.perform throw keeps native Scout hooks and defers readiness to menu open',()=>{
 const raw=assembleM8ScoutRawSource(java).source;
 const optional=JSON.parse([...raw.matchAll(/eval\(("(?:[^"\\]|\\.)*")\);/g)][0][1]);
 const installer=optional.slice(optional.indexOf('globalThis.SAOMDM8ScoutInstaller=(()=>{'));
 const events=[];let installs=0;
 const sandbox={base:{},Java:{perform(){throw Error('too early');},use(){return {};}},
  SAOMDScoutPreview:{install(){installs++;return {dispose(){}};}},
  Module:{getGlobalExportByName(){return 1;}},Memory:{allocUtf8String(s){return s;}},
  NativeFunction:function(){return (_level,_tag,payload)=>events.push(JSON.parse(payload).event);}};
 vm.runInNewContext(installer,sandbox);
 sandbox.SAOMDM8ScoutInstaller.arm();
 assert.equal(installs,1);
 assert.equal(sandbox.SAOMDM8ScoutInstaller.status().nativeArmed,true);
 assert.equal(sandbox.SAOMDM8ScoutInstaller.status().gatewayReady,false);
 assert.ok(events.includes('scout-java-startup-probe-deferred-to-menu-open'));
 sandbox.SAOMDM8ScoutGatewayReady();
 assert.equal(sandbox.SAOMDM8ScoutInstaller.status().gatewayReady,true);
 assert.ok(events.includes('scout-gateway-ready-on-menu-open'));
});
test('R5.20 prefers one dynamic first-list delivery and keeps placeholder only as fallback',()=>{
 const source=assembleM8ScoutRawSource(java).source;
 assert.ok(source.includes("diag('scout-list-hook-enter')"));
 assert.ok(source.includes("diag('scout-r4-readonly-placeholder-delivered')"));
 assert.ok(source.includes("live.refreshAsync(api,(err)=>"));
 assert.ok(source.includes("diag('scout-r4-live-preview-scheduled')"));
 assert.ok(source.includes("diag('scout-r520-live-list-primary-delivered')"));
 assert.ok(source.includes("diag('scout-r520-live-list-count-'+dynamic.length)"));
 assert.ok(source.includes("diag('scout-r520-live-banner-'+entry.info.id)"));
 assert.ok(source.includes("if(!callbackFired||!liveDelivered)"));
 assert.ok(source.includes("m8diag('scout-r44-jni-cache-path-enter')"));
 assert.ok(source.includes("scout-r44-cache-hit"));
 assert.ok(source.includes("scout-r44-cache-miss"));
 assert.ok(source.includes("scout-r44-cache-refresh-started"));
 assert.ok(source.includes("m8diag('scout-r44-cached-preview-verified')"));
 assert.ok(source.includes("jniAwaitCachedPreview(1500)"));
 assert.ok(source.includes("restoreCachedOwnedProofEpochFromNative"));
 assert.ok(source.includes("primeReadiness"));
 assert.ok(source.includes("scout-r5-jni-draw-methods-ready"));
 assert.ok(source.includes("scout-r5-authenticated-owned-proof-epoch-zero"));
 assert.ok(source.includes("scout-r5-original-verifier-probe-started"));
 assert.ok(source.includes("scout-r5-authenticated-owned-proof-epoch-observed"));
 assert.ok(source.includes("authenticatedOwnedProofEpochFromNative"));
 assert.ok(source.includes("scout-r5-jni-single-draw-enter"));
 assert.ok(source.includes("scout-r5-jni-native-delivery-claimed"));
 assert.ok(source.includes("scout-r5-jni-native-readback-acknowledged"));
 assert.ok(source.includes("scout-r5-pending-recovery-detected"));
 assert.ok(source.includes("scout-r5-native-recovery-plan-published"));
 assert.ok(source.includes("scout-r5-cached-owned-restore-plan-published"));
 assert.ok(source.includes("cached-owned-restore-plan-ready"));
 assert.ok(source.includes("scout-r5-jni-recovery-acknowledged"));
 assert.ok(source.includes("scout-r53-town-readiness-prime"));
 assert.ok(source.includes("scout-r53-first-open-bounded-wait-hit"));
 assert.ok(source.includes("scout-r513-original-result-event-enter"));
 assert.ok(source.includes("scout-r513-async-original-result-event-enter"));
 assert.ok(source.includes("scout-r513-original-result-identities-preserved"));
 assert.ok(source.includes("scout-r514-original-result-finished-recovery-deferred"));
 assert.ok(source.includes("scout-r514-async-original-result-finished-recovery-deferred"));
 assert.ok(source.includes("deferNativeRecoveryUntilMemberSelection"));
 assert.ok(source.includes("SAOMDR5ScoutDeferredRecoveryProvider"));
 assert.ok(source.includes("siteRva!==0x11ac684"));
 assert.ok(source.includes("scoutGameApiHeaderRequired:false"));
 assert.ok(source.includes("compactHydrationBeforeEvent:false"));
 assert.ok(!source.includes("scout-r5-native-animation-suppressed-recovery-hydration"));
 assert.ok(!source.includes("scout-r5-async-native-animation-suppressed-recovery-hydration"));
 assert.ok(source.includes("owned-java-bridge-unavailable-native-recovery-retained"));
 assert.ok(source.includes("globalThis.SAOMDDreamStageImage='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/personal-scout/dream_stage_default.jpg'"));
 assert.ok(source.includes("globalThis.SAOMDHistoricalBannerImages"));
 assert.ok(source.includes("scout-preview-banner-image-routed"));
 assert.ok(source.indexOf("globalThis.SAOMDDreamStageImage=")<
  source.indexOf("globalThis.SAOMDHistoricalBannerImages"));
 assert.ok(source.includes("scout-r44-cache-prime-started"));
 assert.ok(source.includes("Module.getGlobalExportByName('JNI_GetCreatedJavaVMs')"));
 assert.ok(source.includes("'refreshPreviewCacheAsync','()Z'"));
 assert.ok(source.includes("'cachedPreview','()Ljava/lang/String;'"));
 assert.ok(source.includes("Java.perform(()=>"));
 assert.ok(!source.includes("diag('scout-sync-default-list-delivered')"));
});

test('Scout Java startup failure reaches Android logcat without console logging',()=>{
 const mockJava='var SAOMDM7Java={default:{'+
  'perform(callback){callback();},performNow(callback){callback();},use(){throw Error("mock missing gateway");}'+
  '}};/*'+('mock-bridge-arm64-'.repeat(90))+'*/';
 const m=frida(assembleM8ScoutRawSource(mockJava).source);
 for(const event of ['owned-native-arm-returned','owned-java-bridge-arm-enter',
  'scout-native-hooks-unavailable-k1-retained']){
  assert.ok(m.logs.some(entry=>entry.event===event),event+' reaches native logger');
 }
 assert.equal(m.api.status().k1.filterHookAttached,true);
 assert.equal(m.api.status().scout.armed,false);
 m.api.dispose();
});

function installerHarness({missingGateway=false,nativeFailure=false}={}){
 const raw=assembleM8ScoutRawSource(java).source;
 const optional=JSON.parse([...raw.matchAll(/eval\(("(?:[^"\\]|\\.)*")\);/g)][0][1]);
 const installer=optional.slice(optional.indexOf('globalThis.SAOMDM8ScoutInstaller=(()=>{'));
 const queued=[],events=[];let installs=0,disposals=0;
 const sandbox={base:{},Java:{perform(fn){queued.push(fn);},use(){
  if(missingGateway)throw Error('missing gateway');return {};
 }},SAOMDScoutPreview:{install(){installs++;if(nativeFailure)throw Error('native failure');
  return {dispose(){disposals++;}};
 }},Module:{getGlobalExportByName(){return 1;}},Memory:{allocUtf8String(s){return s;}},
 NativeFunction:function(){return (_level,_tag,payload)=>events.push(JSON.parse(payload).event);}};
 vm.runInNewContext(installer,sandbox);
 return {api:sandbox.SAOMDM8ScoutInstaller,queued,events,
  counts(){return {installs,disposals};}};
}
test('native Scout hooks attach before deferred Java callback and install only once',()=>{
 const h=installerHarness();h.api.arm();h.api.arm();
 assert.equal(h.counts().installs,1);
 assert.equal(h.api.status().nativeArmed,true);
 assert.equal(h.api.status().gatewayReady,false);
 assert.equal(h.queued.length,1);
 assert.ok(h.events.includes('scout-native-hooks-installed-before-java-wait'));
 h.queued[0]();assert.equal(h.api.status().armed,true);
 assert.equal(h.api.status().gatewayReady,false);
 assert.ok(h.events.includes('scout-gateway-class-found'));
 assert.ok(!h.events.includes('scout-gateway-ready-on-menu-open'));
 h.api.dispose();assert.equal(h.counts().disposals,1);
});
test('absent Java gateway keeps menu hooks; native failure never schedules Java',()=>{
 const h=installerHarness({missingGateway:true});h.api.arm();h.queued[0]();
 assert.equal(h.api.status().nativeArmed,true);
 assert.equal(h.api.status().armed,false);
 assert.equal(h.counts().disposals,0);
 h.api.dispose();assert.equal(h.counts().disposals,1);
 const failed=installerHarness({nativeFailure:true});failed.api.arm();
 assert.equal(failed.api.status().nativeArmed,false);
 assert.equal(failed.queued.length,0);
});
