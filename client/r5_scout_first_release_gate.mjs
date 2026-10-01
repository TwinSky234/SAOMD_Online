/* R5 Scout-first milestone release gate; NOT the full Level1 feature gate.
 *
 * Level 70 is the USER-APPROVED original K1 temporary gameplay baseline.
 * No positive report can be produced by source/mock tests alone: each Android
 * flag must be grounded by actual fresh same-install log/scene/receipt tests.
 */
'use strict';
export function assessR5ScoutFirstAcceptance(evidence){
 const failed=[];
 const need=(key,msg)=>{if(evidence?.[key]!==true)failed.push(msg);};
 const valid=n=>Number.isSafeInteger(n)&&n>=1&&n<=4096;
 need('signedPinnedAndroidInstallVerified','same-signer/unchanged BASE Android install');
 need('originalK1OneCharacterObserved','original one-Kirito K1 construction');
 need('noOffline952Observed','offline 952 never enter owned vector');
 need('scoutFooterAndPersonalBannerObserved','actual Scout menu/banner');
 need('originalRegisteredAccountVerified','actual original registered owned-profile');
 need('nativeConfirmedSingleDrawObserved','actual player-confirmed single draw');
 need('atomicServerDrawAndLedgerReadback','one committed wallet/inventory/ledger receipt');
 need('durableRequestKeyAndRetryProven','durable idempotency/no second charge');
 need('crashSafeNativeHydrationObserved','post-draw owned roster hydrated without replaying crashing result animation');
 need('nativeReadbackJournalAckObserved','verified native owned readback ACK clears the exact durable request');
 need('newOwnerOriginalNativeModelObserved','new acquired original UserCharacter appended');
 need('fullOwnedCountEqualsServerAfterDraw','native roster count equals authenticated Supabase');
 need('characterShownInInventoryAndSelection','visible acquired character in native UI');
 need('restartOwnershipPersists','after force-stop/relaunch server and client still own it');
 need('noChargedDrawOnLaunchOrRefresh','no draw on Scout preview/launch');
 need('noNativeSaveClearOrOfflineMerge','original native save preserved');
 need('nativeResultAnimationSuppressed','known crashing native Scout result animation remained suppressed');
 if(!valid(evidence?.serverOwnedCountBefore)||!valid(evidence?.serverOwnedCountAfter)||
    evidence.serverOwnedCountAfter!==evidence.serverOwnedCountBefore+1)
  failed.push('one truly new acquired character changes authenticated owned count by one');
 if(evidence?.starterNativeLevelObserved!==70 &&
    evidence?.starterNativeLevelObserved!==1)
  failed.push('record original Kirito baseline native Level; LV70 is acceptable');
 if(evidence?.newlyAcquiredNativeLevelObserved!==null &&
    evidence?.newlyAcquiredNativeLevelObserved!==undefined &&
    !valid(evidence.newlyAcquiredNativeLevelObserved))
  failed.push('new character original native level must be positive/bounded');
 return Object.freeze({
  scope:'r5-scout-first-android-acceptance',
  accepted:failed.length===0,
  originalKiritoLevel1Required:false,
  originalKiritoLevel70BaselinePermitted:true,
  mainGachaLoopAndroidProven:failed.length===0,
  failures:Object.freeze(failed)
 });
}
