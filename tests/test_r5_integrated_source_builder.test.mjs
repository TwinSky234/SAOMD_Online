import {test} from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import fs from 'node:fs';
import {assembleR5NativeSource} from '../tools/build_r5_integrated_source.mjs';

const UUID='5f81231a-1111-4444-8888-822248423537';
const CODE='SAO-0A3A7E7FB70EE041F5A9';
const OWNED_URL='https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api/v1/owned-profile';
const owned=()=>({
 version:1,build:555,scope:'registered-owned-profile',complete:true,
 player:{id:UUID,player_code:CODE,display_name:'Adventurer',rank:1,rank_exp:0,diamonds:0},
 formation_revision:1,
 inventory:[{character_id:11001,backend_owned_id:68996,name:'Kirito',rarity:1,
  level:1,copies:1,sprite_image:'1_kirito_11001'}],
 party:[{slot:1,character_id:11001,backend_owned_id:68996}],
 favorite_character_id:11001
});

function makeBridgeHarness(options={}){
 const artifact=assembleR5NativeSource(),trace=[],originalCalls=[];
 let profile=options.profile||owned();
 const handler=(fn)=>({implementation:null,
  call:function(self,...args){originalCalls.push(fn.name);return fn.apply(self,args);}});
 const get=handler(function getJson(){return {toString:()=>JSON.stringify(profile)};});
 const log=handler(function log(){});
 const check=handler(function readOnly(me,code,secret,prior){
  const response=get.implementation.call(this,options.wrongURL?'bad-url':OWNED_URL,secret,131072);
  assert.ok(response);
  if(!options.skipSuccess){
   log.implementation.call(this,'v0.5a owned-profile-verified inventoryCount=1 partyCount=1 native-save-unchanged');
  }
 });
 const ctx={
   rpc:{exports:{}},
   Memory:{allocUtf8String:x=>x},
   console:{log:(s)=>trace.push(String(s))},
   Java:{perform:fn=>fn(),use(name){
    if(name==='java.lang.Thread')return {currentThread:()=>({getId:()=>({toString:()=> '111'})})};
    if(name==='org.cocos2dx.lib.SaomdStandaloneProfile')
     return {getJson:{overload:()=>get}};
    if(name==='org.cocos2dx.lib.SaomdStandaloneOwnedProfile')
     return {readOnly:{overload:()=>check},log:{overload:()=>log}};
    throw Error('unrecognized Java class '+name);
   }}
 };
 vm.runInNewContext(artifact.bundle,ctx,{filename:'R5-source-only.js'});
 const bridge=ctx.SAOMDR5OriginalVerifierBridge;
 bridge.install(()=>trace.push('invalidated'),(event)=>trace.push(event));
 return {
  bridge,trace,originalCalls,
  run:(secret='private-token')=>check.implementation.call({},{
   getString:key=>key==='id'?UUID:''
  },CODE,secret,1),
  setProfile:v=>{profile=v;}
 };
}

test('R5 assembled deterministic source is syntactically valid and release-blocked',()=>{
 const a=assembleR5NativeSource(),b=assembleR5NativeSource();
 assert.equal(a.sha256,b.sha256);
 assert.equal(a.bundle,b.bundle);
 assert.equal(a.components.length,10);
 new vm.Script(a.bundle);
 assert.equal(a.signed,false);assert.equal(a.installed,false);
 assert.equal(a.nativeAllScreensVerified,false);
 assert.match(a.bundle,/actualNativeUiCoverageVerified:false/);
 assert.match(a.bundle,/server level|authoritativeLevel/i);
});
test('source bundle has ONE validator, correctly ordered before the original Java bridge',()=>{
 const {bundle}=assembleR5NativeSource();
 assert.equal((bundle.match(/function validateR5Snapshot\(/g)||[]).length,1);
 assert.ok(bundle.indexOf('function validateR5Snapshot')<
   bundle.indexOf('SAOMDR5OriginalVerifierBridge='));
 assert.ok(bundle.indexOf('SAOMDR5OriginalNativeReader=')<
   bundle.indexOf('SAOMDR5CombinedSource='));
 assert.ok(bundle.indexOf('SAOMDR5NativeIdentityContract=')<
   bundle.indexOf('SAOMDR5NativeSceneProjection='));
 assert.ok(bundle.indexOf('SAOMDR5NativeSceneProjection=')<
   bundle.indexOf('SAOMDR5CombinedSource='));
 assert.ok(bundle.indexOf('SAOMDR5NativeIdentityContract=')<
   bundle.indexOf('SAOMDR5NativeFormationIntent='));
 assert.ok(bundle.indexOf('SAOMDR5FormationActionPlan=')<
   bundle.indexOf('SAOMDR5NativeFormationIntent='));
 assert.ok(bundle.indexOf('SAOMDR5NativeFormationIntent=')<
   bundle.indexOf('SAOMDR5CombinedSource='));
 assert.ok(bundle.indexOf('SAOMDR5OriginalKiritoStats=')<
   bundle.indexOf('SAOMDR5CombinedSource='));
});
test('combined receiver reads true master through native readMaster(+0x18), not local+0x10',()=>{
 const {bundle}=assembleR5NativeSource();
 assert.match(bundle,/readMaster\(original\.add\(0x18\)\)/);
 assert.match(bundle,/localOwnedId=original\.add\(0x10\)\.readS32\(\)/);
 assert.match(bundle,/Number\(originalMaster\(object\.add\(0x18\)\)\)/);
 assert.doesNotMatch(bundle,/master\s*:\s*p\.add\(0x10\)/);
});
test('Frida original Java wrapper calls original verifier and validates Kirito once on SAME thread',()=>{
 const h=makeBridgeHarness();
 assert.equal(h.bridge.current(),null);
 h.run();
 const current=h.bridge.current();
 assert.ok(current);assert.equal(current.snapshot.count,1);
 assert.equal(current.snapshot.entries[0].masterId,11001);
 assert.equal(current.snapshot.entries[0].authoritativeLevel,1);
 assert.equal(current.snapshot.party[0].masterId,11001);
 assert.ok(h.originalCalls.includes('getJson'));
 assert.ok(h.originalCalls.includes('readOnly'));
 assert.ok(h.originalCalls.includes('log'));
 assert.equal(JSON.stringify(current).includes('private-token'),false);
});
test('missing original success log cannot be treated as authenticated UI-ready state',()=>{
 const h=makeBridgeHarness({skipSuccess:true});
 h.run();
 assert.equal(h.bridge.current(),null);
 assert.ok(h.trace.includes('owned-snapshot-blocked'));
});
test('wrong ORIGINAL native URL cannot be substituted with an unverified unrelated JSON response',()=>{
 const h=makeBridgeHarness({wrongURL:true});
 h.run();assert.equal(h.bridge.current(),null);
});
test('failed verifier refresh invalidates previously accepted owned list, never uses stale Kirito fallback',()=>{
 const h=makeBridgeHarness();
 h.run();assert.equal(h.bridge.current().snapshot.count,1);
 h.setProfile({...owned(),inventory:[]});
 h.run();assert.equal(h.bridge.current(),null);
});
test('runtime exposes no installed/live native UI readiness and no network method outside ORIGINAL verifier',()=>{
 const h=makeBridgeHarness();
 const artifact=assembleR5NativeSource();
 assert.equal(h.bridge.armed,true);
 assert.equal(h.bridge.current(),null);
 const ctx={rpc:{exports:{}},Memory:{allocUtf8String:x=>x}};
 vm.runInNewContext(artifact.bundle,ctx);
 const release=ctx.SAOMDR5CombinedSource.releaseGates();
 assert.equal(release.readyForUserApkInstall,false);
 assert.equal(release.actualPartyAndFavouriteActionCallbacks,false);
 assert.equal(release.nativeLevelAcrossAllScenesVerified,false);
 assert.equal(release.signedOrInstalled,false);
});

/* Simulated different Java threads, with old verification completing AFTER a
 * newer same-installation snapshot. Original API requests remain mocked.
 * No network, backend write or credential disclosure occurs in this test. */
function interleavedVerifier({oldThrows=false,newSuccess=true}={}){
 const trace=[],originalCalls=[],a=owned(),b={...owned(),formation_revision:2};
 let active='A', nested=false;
 const method=(fn)=>({implementation:null,call(self,...args){
  originalCalls.push(fn.name+'-'+active);
  return fn.apply(self,args);
 }});
 const GET=method(function getJson(){
  const row=active==='A'?a:b;
  return {toString:()=>JSON.stringify(row)};
 });
 const LOG=method(function log(){});
 const VERIFY=method(function readOnly(me,code,secret,prior){
  GET.implementation.call(this,OWNED_URL,secret,131072);
  if(active==='A'&&!nested){
   nested=true;
   active='B';
   VERIFY.implementation.call(this,me,code,secret,prior);
   active='A';
  }
  if((active==='B'&&newSuccess)||active==='A'&&!oldThrows)
   LOG.implementation.call(this,
    'v0.5a owned-profile-verified inventoryCount=1 partyCount=1 native-save-unchanged');
  if(active==='A'&&oldThrows)throw Error('original old verification failed after newer success');
 });
 const ctx={rpc:{exports:{}},Memory:{allocUtf8String:x=>x},
  console:{log:x=>trace.push(String(x))},
  Java:{perform:fn=>fn(),use(name){
   if(name==='java.lang.Thread')return {
    currentThread:()=>({getId:()=>({toString:()=>active})})};
   if(name==='org.cocos2dx.lib.SaomdStandaloneProfile')
    return {getJson:{overload:()=>GET}};
   if(name==='org.cocos2dx.lib.SaomdStandaloneOwnedProfile')
    return {readOnly:{overload:()=>VERIFY},log:{overload:()=>LOG}};
   throw Error('unrecognized mock original Java class');
  }}
 };
 vm.runInNewContext(assembleR5NativeSource().bundle,ctx);
 const bridge=ctx.SAOMDR5OriginalVerifierBridge;
 bridge.install(()=>trace.push('invalidated'),event=>trace.push(event));
 const run=()=>VERIFY.implementation.call({},{
  getString:key=>key==='id'?UUID:''
 },CODE,'private-old-new-token',1);
 return {bridge,run,trace,originalCalls};
}
test('older successful verification cannot overwrite newer authenticated Party revision',()=>{
 const h=interleavedVerifier();
 h.run();
 const current=h.bridge.current();
 assert.ok(current);
 assert.equal(current.epoch,2);
 assert.equal(current.snapshot.formationRevision,2);
 assert.equal(h.trace.filter(x=>x==='validated-original-owned-snapshot').length,1);
 assert.equal(JSON.stringify(current).includes('private-old-new-token'),false);
});
test('older FAILED verification cannot erase newer complete authenticated owned-profile',()=>{
 const h=interleavedVerifier({oldThrows:true});
 assert.throws(()=>h.run(),/original old verification failed/);
 const current=h.bridge.current();
 assert.ok(current);
 assert.equal(current.epoch,2);
 assert.equal(current.snapshot.formationRevision,2);
 assert.equal(h.trace.filter(x=>x==='validated-original-owned-snapshot').length,1);
 assert.equal(h.trace.includes('owned-snapshot-blocked'),false);
});
test('newer failure blocks old successful profile instead of resurrecting obsolete inventory',()=>{
 const h=interleavedVerifier({newSuccess:false});
 h.run();
 assert.equal(h.bridge.epoch,2);
 assert.equal(h.bridge.current(),null,'an older success is no license to resurrect stale ownership');
});

test('assembled Frida source includes a working dynamic Inventory/Party/Favourite/Detail projection, not only disconnected modules',()=>{
 const bundled=assembleR5NativeSource();
 const ctx={rpc:{exports:{}},Memory:{allocUtf8String:x=>x}};
 vm.runInNewContext(bundled.bundle,ctx);
 const projection=ctx.SAOMDR5NativeSceneProjection;
 assert.equal(typeof projection.buildR5NativeSceneView,'function');
 assert.equal(typeof projection.resolveR5OwnedCharacterDetail,'function');
 const s={scope:'r5-validated-in-process-owned-snapshot',build:555,
  originalV05aVerifierPassed:true,count:1,formationRevision:1,
  entries:[{masterId:11001,backendOwnedId:68996,authoritativeLevel:1,
   rarity:1,copies:1,name:'Kirito',sprite_image:'original_kirito'}],
  party:[{slot:1,masterId:11001}],favoriteMasterId:11001,
  nativeSaveModified:false,backendWritten:false,scoutEnabled:false};
 const f={epoch:10,snapshot:s};
 const c={scope:'r5-original-native-complete-identity-scan',build:555,
  derivation:'local=object+0x10;master=readMaster(object+0x18)',
  complete:true,count:2,rows:[
   {masterCharacterId:11001,localOwnedId:71,pointerKey:'k',
    pointerHandle:{key:'k'}},
   {masterCharacterId:12001,localOwnedId:72,pointerKey:'a',
    pointerHandle:{key:'a'}}
  ]};
 const model=projection.buildR5NativeSceneView(f,c,()=>f);
 assert.equal(model.ownedInventoryCount,1);
 assert.equal(model.ownedInventory[0].serverLevel,1);
 assert.equal(model.party[0].localNativeOwnedId,71);
 assert.equal(model.favourite.masterCharacterId,11001);
 const details=projection.resolveR5OwnedCharacterDetail(model,
  {originalPointerKey:'k',localNativeOwnedId:71});
 assert.equal(details.serverLevel,1);
 assert.throws(()=>projection.resolveR5OwnedCharacterDetail(model,
  {originalPointerKey:'a',localNativeOwnedId:72}),/not actually backend-owned/);
 assert.equal(model.nativeInventoryScreenHooked,false);
 assert.equal(model.nativeTownScreenHooked,false);
});

test('native formation confirmation planner is really embedded in final Frida source and produces server master, never native local ID',()=>{
 const ctx={rpc:{exports:{}},Memory:{allocUtf8String:x=>x}};
 vm.runInNewContext(assembleR5NativeSource().bundle,ctx);
 const f=ctx.SAOMDR5NativeFormationIntent;
 assert.equal(typeof f.planR5NativePartyConfirmation,'function');
 assert.equal(typeof f.planR5NativeFavouriteConfirmation,'function');
 const s={scope:'r5-validated-in-process-owned-snapshot',build:555,
  originalV05aVerifierPassed:true,count:1,formationRevision:1,
  entries:[{masterId:11001,backendOwnedId:68996,authoritativeLevel:1}],
  party:[{slot:1,masterId:11001}],favoriteMasterId:11001,
  nativeSaveModified:false,backendWritten:false,scoutEnabled:false};
 const verified={epoch:7,snapshot:s};
 const capture={scope:'r5-original-native-complete-identity-scan',
  build:555,complete:true,
  derivation:'local=object+0x10;master=readMaster(object+0x18)',
  count:2,rows:[
   {masterCharacterId:11001,localOwnedId:71,pointerKey:'k',pointerHandle:{}},
   {masterCharacterId:12001,localOwnedId:72,pointerKey:'unowned',pointerHandle:{}}
  ]};
 const req=f.planR5NativePartyConfirmation(verified,capture,{
  kind:'explicit-native-party-confirm',epoch:7,revision:1,
  slots:[{slot:1,pointerKey:'k',localOwnedId:71}]
 },()=>verified);
 assert.equal(req.method,'PUT');assert.equal(req.path,'/v1/party');
 assert.equal(req.body.slots[0].character_id,11001);
 assert.equal(req.authorizedPutDispatched,false);
 assert.equal(req.actualAndroidButtonHookInstalled,false);
 assert.throws(()=>f.planR5NativePartyConfirmation(verified,capture,{
  kind:'explicit-native-party-confirm',epoch:7,revision:1,
  slots:[{slot:1,pointerKey:'unowned',localOwnedId:72}]
 },()=>verified),/does not match this account/);
});

test('disposed original-v0.5a Java wrappers still call real game methods, but never republish R5 ownership',()=>{
 const h=makeBridgeHarness();
 h.run();
 assert.equal(h.bridge.current().snapshot.count,1);
 const priorEpoch=h.bridge.epoch;
 h.bridge.dispose();
 assert.equal(h.bridge.disposed,true);
 assert.equal(h.bridge.armed,false);
 assert.equal(h.bridge.current(),null);
 assert.equal(h.bridge.epoch,priorEpoch+1);
 const verifiedCount=h.trace.filter(x=>x==='validated-original-owned-snapshot').length;
 h.run(); // original game may refresh without R5 being active
 assert.equal(h.bridge.current(),null);
 assert.equal(h.trace.filter(x=>x==='validated-original-owned-snapshot').length,verifiedCount);
 assert.ok(h.originalCalls.includes('readOnly'));
 assert.ok(h.originalCalls.includes('getJson'));
 assert.ok(h.originalCalls.includes('log'));
 h.bridge.dispose(); // idempotent; no duplicate profile generation invalidation
 assert.equal(h.bridge.epoch,priorEpoch+1);
 assert.throws(()=>h.bridge.install(()=>{},()=>{}),/disposed/);
});

test('assembled R5 native source contains exactly pinned original 955-character Kirito stat evidence but no playable hydration',()=>{
 const {bundle,components}=assembleR5NativeSource();
 assert.equal(components.length,10);
 assert.ok(components.some(x=>x.path==='client/r5_original_kirito_stat_reference.mjs'));
 assert.ok(components.some(x=>x.path==='docs/R5_R14_ORIGINAL_KIRITO11001_CATALOGUE_REFERENCE.json'));
 const ctx={rpc:{exports:{}},Memory:{allocUtf8String:x=>x}};
 vm.runInNewContext(bundle,ctx);
 const reference=ctx.SAOMDR5OriginalKiritoStats.source();
 assert.equal(reference.masterId,11001);
 assert.equal(reference.rarity,1);
 assert.equal(reference.statStructs.hp.base_value,1090);
 assert.equal(reference.statStructs.attack.base_value,263);
 assert.equal(reference.statStructs.defense.base_value,211);
 assert.equal(reference.playableLevel1FormulaVerified,false);
 assert.equal(reference.nativeGameplayWritesAuthorized,false);
 assert.equal(ctx.SAOMDR5CombinedSource.releaseGates().originalKiritoStatSourceConnected,true);
 assert.equal(ctx.SAOMDR5CombinedSource.releaseGates().actualPlayableNativeLevel1StatFormulaVerified,false);
 assert.equal(ctx.SAOMDR5CombinedSource.releaseGates().readyForUserApkInstall,false);
});
test('deterministic R5 source builder refuses silently modified original Kirito stat proof',()=>{
 assert.throws(()=>assembleR5NativeSource(relative=>{
  const input=fs.readFileSync(new URL('../'+relative,import.meta.url),'utf8');
  if(relative!=='docs/R5_R14_ORIGINAL_KIRITO11001_CATALOGUE_REFERENCE.json')
   return input;
  const proof=JSON.parse(input);
  proof.original_stat_structs.hp.base_value=9999;
  return JSON.stringify(proof);
 }),/pinned original Kirito11001 CI source proof changed/);
});
