import test from 'node:test';
import assert from 'node:assert/strict';
import {assessR5ScoutFirstAcceptance} from '../client/r5_scout_first_release_gate.mjs';
const trueKeys=['signedPinnedAndroidInstallVerified',
 'originalK1OneCharacterObserved','noOffline952Observed',
 'scoutFooterAndPersonalBannerObserved','originalRegisteredAccountVerified',
 'nativeConfirmedSingleDrawObserved','atomicServerDrawAndLedgerReadback',
 'durableRequestKeyAndRetryProven','crashSafeNativeHydrationObserved',
 'nativeReadbackJournalAckObserved','nativeResultAnimationSuppressed',
 'newOwnerOriginalNativeModelObserved','fullOwnedCountEqualsServerAfterDraw',
 'characterShownInInventoryAndSelection','restartOwnershipPersists',
 'noChargedDrawOnLaunchOrRefresh','noNativeSaveClearOrOfflineMerge'];
const scenario=()=>Object.fromEntries([...trueKeys.map(x=>[x,true]),
 ['serverOwnedCountBefore',2],['serverOwnedCountAfter',3],
 ['starterNativeLevelObserved',70],['newlyAcquiredNativeLevelObserved',70]]);
test('Scout core can be accepted with original playable Kirito LV70, not forced backend LV1',()=>{
 const x=assessR5ScoutFirstAcceptance(scenario());
 assert.equal(x.accepted,true);
 assert.equal(x.originalKiritoLevel1Required,false);
 assert.equal(x.originalKiritoLevel70BaselinePermitted,true);
});
test('pure mock/source CI cannot claim APK/Scout core pass',()=>{
 const x=assessR5ScoutFirstAcceptance({});
 assert.equal(x.accepted,false);
 assert.ok(x.failures.length>10);
});
test('missing newly acquired original model or restart persistence blocks rollout',()=>{
 for(const k of ['newOwnerOriginalNativeModelObserved','restartOwnershipPersists',
    'durableRequestKeyAndRetryProven','nativeReadbackJournalAckObserved',
    'crashSafeNativeHydrationObserved','originalRegisteredAccountVerified',
    'noOffline952Observed','noChargedDrawOnLaunchOrRefresh']){
  const e=scenario();e[k]=false;
  assert.equal(assessR5ScoutFirstAcceptance(e).accepted,false,k);
 }
});
test('native character count must increment by exactly one for first successful new draw',()=>{
 const e=scenario();e.serverOwnedCountAfter=952;
 assert.equal(assessR5ScoutFirstAcceptance(e).accepted,false);
});
