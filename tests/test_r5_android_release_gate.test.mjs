import {test} from 'node:test';
import assert from 'node:assert/strict';
import {assessR5AndroidAcceptance as assess,
 R5_PINNED_ORIGINAL as pinned,R5_REQUIRED_GAME_SURFACES as surfaces}
 from '../client/r5_android_release_gate.mjs';

const state=()=>({
 originalV05aVerifierIntegrated:true,
 completeOwnedNativeInventoryHydration:true,
 authoritativePlayableNativeCharacterLevel:true,
 originalCharacterStatCatalogueProvenanceVerified:true,
 actualNativeLevel1StatFormulaVerified:true,
 authoritativeAllSurfaceCountRenderer:true,
 nativeDummyRosterFallbackDisabledAcrossAllSurfaces:true,
 nativePartyFavouriteClickCallbacksIntegrated:true,
 oneAuthorizedPutThenFreshVerifiedProfile:true,
 noOriginalGlobalVectorMutation:true,
 noNativeSaveMutation:true,
 scoutEnabled:false,chargedDrawsEnabled:false
});
const runtime=()=>({
 package:pinned.package,build:pinned.build,
 baseSha256:pinned.baseSha256,originalElfSha256:pinned.originalElfSha256,
 previousR44Arm64Sha256:pinned.installedR44Arm64Sha256,
 signingCertificateSha256:pinned.signingCertificateSha256,
 originalCharacterCatalogueSha256:pinned.originalCharacterCatalogueSha256,
 originalPlayableKiritoHpAttackDefenseObserved:true,
 candidateArm64Sha256:'a'.repeat(64),candidateBaseSha256:'b'.repeat(64),
 actualDeviceSerial:'127.0.0.1:5595',installedSplitCount:9,
 readOnlyDevicePreflightPassed:true,
 nativePlayableLevel1Observed:true,oneOwnedStarterKiritoObserved:true,
 restartPersistenceVerified:true,realPartyFavouriteChangeRoundTripVerified:true,
 surfaces:surfaces.map((scene,i)=>({
  scene,nativeEntryRva:0x11ac000+i*4,
  originalElfSha256:pinned.originalElfSha256,
  pinnedOpcodeWindowSha256:'c'.repeat(64),
  actualAndroidScreenObserved:true,
  ownedOnlyOriginalCharacterObjectsVerified:true,
  serverCharacterLevelVisibleVerified:true,
  authoritativeScreenCountVerified:true,
  noGeneratedRosterFallbackObserved:true
 }))
});
test('current SOURCE-ONLY R5 checkpoint fails final Android acceptance; offline models are not runtime proof',()=>{
 const a=assess();
 assert.equal(a.androidAcceptanceVerified,false);
 assert.equal(a.readyForInstallation,false);
 assert.ok(a.issues.some(x=>x.includes('Town')||x.includes('town')));
 assert.ok(a.issues.some(x=>x.includes('native gameplay/stat Level1')));
 assert.equal(a.scoutEnabled,false);assert.equal(a.chargedDrawsEnabled,false);
});
test('the six distinct actual game surfaces include Town; MemberSelection alone never proves full inventory',()=>{
 assert.deepEqual(surfaces,['town','inventory','party','member-selection',
  'character-detail','favourite']);
 const only=runtime();
 only.surfaces=only.surfaces.filter(x=>x.scene==='member-selection');
 const a=assess(state(),only);
 assert.equal(a.androidAcceptanceVerified,false);
 assert.ok(a.issues.some(x=>x.includes('missing actual Android UI surface: inventory')));
 assert.ok(a.issues.some(x=>x.includes('missing actual Android UI surface: town')));
});
test('candidate provenance, one-authorized-write-refresh and backend server native Level1 cannot be guessed',()=>{
 const s=state(),r=runtime();
 s.authoritativePlayableNativeCharacterLevel=false;
 s.oneAuthorizedPutThenFreshVerifiedProfile=false;
 r.signingCertificateSha256='0'.repeat(64);
 r.nativePlayableLevel1Observed=false;
 const a=assess(s,r);
 assert.equal(a.androidAcceptanceVerified,false);
 assert.ok(a.issues.some(x=>x.includes('label overlay insufficient')));
 assert.ok(a.issues.some(x=>x.includes('one authorized formation write')));
 assert.ok(a.issues.some(x=>x.includes('certificate provenance mismatch')));
});
test('duplicated, unobserved and mismatched original native screen bindings fail closed',()=>{
 const r=runtime();r.surfaces[0]={
  ...r.surfaces[0],pinnedOpcodeWindowSha256:'not-a-hash',
  actualAndroidScreenObserved:false};
 r.surfaces[1]={...r.surfaces[1],scene:'town'};
 const a=assess(state(),r);
 assert.equal(a.androidAcceptanceVerified,false);
 assert.ok(a.issues.some(x=>x.includes('unverified native UI binding')));
 assert.ok(a.issues.some(x=>x.includes('duplicate')));
 assert.ok(a.issues.some(x=>x.includes('missing actual Android UI surface: inventory')));
});
test('a hypothetically complete, independently recorded six-screen acceptance still grants NO installation permission',()=>{
 const a=assess(state(),runtime());
 assert.equal(a.androidAcceptanceVerified,true);
 assert.equal(a.readyForInstallation,false);
 assert.equal(a.canOverrideUserInstallAuthorization,false);
 assert.deepEqual(a.issues,[]);
 assert.ok(Object.isFrozen(a));assert.ok(Object.isFrozen(a.issues));
});
test('incorrect actual device, split count, or Scout charged draw activity fails acceptance',()=>{
 const r=runtime(),s=state();
 r.actualDeviceSerial='127.0.0.1:5575';r.installedSplitCount=8;
 s.scoutEnabled=true;s.chargedDrawsEnabled=true;
 const a=assess(s,r);
 assert.equal(a.androidAcceptanceVerified,false);
 assert.ok(a.issues.some(x=>x.includes('5595 nine-split')));
 assert.ok(a.issues.some(x=>x.includes('Scout and charged')));
});

test('real original Kirito11001 stat source hash and gameplay HP/ATK/DEF proof are separate from a label-only Level1',()=>{
 const src=state(),runtimeReceipt=runtime();
 src.originalCharacterStatCatalogueProvenanceVerified=false;
 src.actualNativeLevel1StatFormulaVerified=false;
 runtimeReceipt.originalCharacterCatalogueSha256='0'.repeat(64);
 runtimeReceipt.originalPlayableKiritoHpAttackDefenseObserved=false;
 const verdict=assess(src,runtimeReceipt);
 assert.equal(verdict.androidAcceptanceVerified,false);
 assert.ok(verdict.issues.some(x=>x.includes('955-record character.bin')));
 assert.ok(verdict.issues.some(x=>x.includes('base_value alone is not sufficient')));
 assert.ok(verdict.issues.some(x=>x.includes('stat source hash mismatch')));
 assert.ok(verdict.issues.some(x=>x.includes('HP ATK DEF')));
 assert.equal(verdict.readyForInstallation,false);
});

test('pinned original Scout factory may append an authenticated UserCharacter; arbitrary vector surgery remains blocked',()=>{
 const s=state(),r=runtime();
 s.noOriginalGlobalVectorMutation=false;
 s.originalGlobalVectorOnlyMutatedViaPinnedNativeFactory=true;
 let result=assess(s,r);
 assert.equal(result.androidAcceptanceVerified,true);
 assert.equal(result.readyForInstallation,false);
 s.originalGlobalVectorOnlyMutatedViaPinnedNativeFactory=false;
 result=assess(s,r);
 assert.equal(result.androidAcceptanceVerified,false);
 assert.ok(result.issues.some(x=>x.includes('safe native vector lifecycle')));
});
