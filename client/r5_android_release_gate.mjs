/**
 * R5 POST-INSTALL ACCEPTANCE CHECKER ONLY: never signs/installs an APK or executes Frida.
 * A successful Node unit test is NOT an original Android runtime receipt.
 * The 6 character-facing surfaces below must EACH have an ACTUALLY OBSERVED
 * native Android UI binding; source-only view models cannot satisfy this.
 */
'use strict';
export const R5_REQUIRED_GAME_SURFACES=Object.freeze([
 'town','inventory','party','member-selection','character-detail','favourite'
]);
export const R5_PINNED_ORIGINAL=Object.freeze({
 build:555,package:'com.bandainamcoent.saomdeu',
 baseSha256:'9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b',
 originalElfSha256:'71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952',
 originalCharacterCatalogueSha256:'9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf',
 installedR44Arm64Sha256:'538f2a792e7119919928d305c7a928401bcf5eceb53b2212dadbbd5dc4f3a3a1',
 signingCertificateSha256:'1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
});
const ok=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
const hex=x=>typeof x==='string'&&/^[0-9a-f]{64}$/.test(x);
const blocked=(issues,provenance)=>Object.freeze({
 scope:'r5-native-android-release-assessment',
 build:R5_PINNED_ORIGINAL.build,
 androidAcceptanceVerified:issues.length===0,
 readyForInstallation:false, // This report NEVER authorizes any new installation.
 canOverrideUserInstallAuthorization:false,
 issues:Object.freeze(issues),provenance,
 scoutEnabled:false,chargedDrawsEnabled:false
});
/**
 * POST-INSTALL ONLY: the user's separately consented candidate's FULL six-route
 * signed provenance and actual screen-specific Android observations.
 * Do not fill unavailable evidence with an assumption or fabricated row.
 * This cannot be used before signing/installing to grant install permission.
 */
export function assessR5AndroidAcceptance(state={},runtime={}){
 const issues=[],add=(msg)=>{issues.push(msg);};
 if(!ok(state)||!ok(runtime)){
  add('complete native release state and actual Android runtime receipts required');
  return blocked(issues,'missing');
 }
 if(state.originalV05aVerifierIntegrated!==true) add('original v0.5a account verifier not integrated');
 if(state.completeOwnedNativeInventoryHydration!==true)
  add('complete backend-owned native object hydration unverified');
 if(state.authoritativePlayableNativeCharacterLevel!==true)
  add('native gameplay/stat Level1 hydration unverified (label overlay insufficient)');
 if(state.originalCharacterStatCatalogueProvenanceVerified!==true)
  add('original 955-record character.bin / Kirito11001 HP ATK DEF stat reference not verified');
 if(state.actualNativeLevel1StatFormulaVerified!==true)
  add('actual original gameplay Level1 stat calculation and native readers unverified; original asset base_value alone is not sufficient');
 if(state.authoritativeAllSurfaceCountRenderer!==true)
  add('all character-facing surface count renderers unverified');
 if(state.nativeDummyRosterFallbackDisabledAcrossAllSurfaces!==true)
  add('unowned native DummyDriver fallback may remain on another original UI route');
 if(state.nativePartyFavouriteClickCallbacksIntegrated!==true)
  add('actual original native Party/Favourite confirmation callbacks unbound');
 if(state.oneAuthorizedPutThenFreshVerifiedProfile!==true)
  add('one authorized formation write then fresh same-account verification not proven');
 // An actual newly Scout-earned UserCharacter MUST be inserted into the
 // original GameApi+0xE0 vector through the original pinned C++ factory/push.
 // The old blanket no-vector-mutation requirement would reject the feature
 // we need to restore. Unsafe direct vector surgery and native save writes
 // remain prohibited; a verified original constructor append is permissible.
 if((state.noOriginalGlobalVectorMutation!==true&&
     state.originalGlobalVectorOnlyMutatedViaPinnedNativeFactory!==true)||
    state.noNativeSaveMutation!==true)
  add('safe native vector lifecycle (unchanged or pinned original factory only) and native-save preservation unverified');
 if(state.scoutEnabled!==false||state.chargedDrawsEnabled!==false)
  add('Scout and charged draws must stay OFF during initial R5 acceptance');
 if(runtime.package!==R5_PINNED_ORIGINAL.package||runtime.build!==555)
  add('original Android package/versionCode555 mismatch');
 if(runtime.baseSha256!==R5_PINNED_ORIGINAL.baseSha256||
    runtime.originalElfSha256!==R5_PINNED_ORIGINAL.originalElfSha256||
    runtime.previousR44Arm64Sha256!==R5_PINNED_ORIGINAL.installedR44Arm64Sha256||
    runtime.signingCertificateSha256!==R5_PINNED_ORIGINAL.signingCertificateSha256)
  add('original base, ELF, prior installed ARM64 or certificate provenance mismatch');
 if(runtime.originalCharacterCatalogueSha256!==
    R5_PINNED_ORIGINAL.originalCharacterCatalogueSha256)
  add('original master11001 game-character stat source hash mismatch');
 if(runtime.originalPlayableKiritoHpAttackDefenseObserved!==true)
  add('actual native Kirito Level1 HP ATK DEF values not yet verified from original game');
 if(!hex(runtime.candidateArm64Sha256)||!hex(runtime.candidateBaseSha256))
  add('exact signed candidate BASE and ARM64 SHA256 report missing');
 if(runtime.actualDeviceSerial!=='127.0.0.1:5595'||runtime.installedSplitCount!==9||
    runtime.readOnlyDevicePreflightPassed!==true)
  add('fresh read-only exact emulator5595 nine-split/device hash preflight missing');
 const seen=new Set();
 if(!Array.isArray(runtime.surfaces)){
  add('real per-screen native surface observations unavailable');
  for(const name of R5_REQUIRED_GAME_SURFACES)
   add('missing actual Android UI surface: '+name);
 }else{
  for(const item of runtime.surfaces){
   if(!ok(item)||!R5_REQUIRED_GAME_SURFACES.includes(item.scene)||
      seen.has(item.scene)){add('unknown, duplicate or malformed original game surface evidence');continue;}
   seen.add(item.scene);
   // Do not accept generic original getter observation or mock tests as
   // evidence that the user's real rendered screen actually uses owned N.
   if(!Number.isSafeInteger(item.nativeEntryRva)||item.nativeEntryRva<0||
      item.originalElfSha256!==R5_PINNED_ORIGINAL.originalElfSha256||
      !hex(item.pinnedOpcodeWindowSha256)||item.actualAndroidScreenObserved!==true||
      item.ownedOnlyOriginalCharacterObjectsVerified!==true||
      item.serverCharacterLevelVisibleVerified!==true||
      item.authoritativeScreenCountVerified!==true||
      item.noGeneratedRosterFallbackObserved!==true)
    add('unverified native UI binding for '+item.scene);
  }
  for(const name of R5_REQUIRED_GAME_SURFACES)
   if(!seen.has(name))add('missing actual Android UI surface: '+name);
 }
 if(runtime.nativePlayableLevel1Observed!==true||
    runtime.oneOwnedStarterKiritoObserved!==true||
    runtime.restartPersistenceVerified!==true)
  add('starter native playable Level1, one-owned-Kirito or restart persistence unverified');
 if(runtime.realPartyFavouriteChangeRoundTripVerified!==true)
  add('real Android Party/Favourite user-save/relaunch round trip unverified');
 return blocked(issues,'explicit pinned build555 original/native + actual device evidence required');
}
