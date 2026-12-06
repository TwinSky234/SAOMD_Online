/* R5 K2: pure, fail-closed new-account Kirito Level1 authorisation.
 * This does NOT fetch profile, carry credentials, or modify the game.
 * The frame MUST originate from existing original-v0.5a in-process verifier
 * SAOMDR5OriginalVerifierBridge.current(), not a master BIN or DummyDriver.
 */
'use strict';
export function resolveK2SingleStarter(frame){
  if(!frame||!Number.isSafeInteger(frame.epoch)||frame.epoch<1||
     !frame.snapshot||typeof frame.snapshot!=='object')return null;
  const s=frame.snapshot;
  if(s.scope!=='r5-validated-in-process-owned-snapshot'||
     s.originalV05aVerifierPassed!==true||s.build!==555||
     s.count!==1||!Array.isArray(s.entries)||s.entries.length!==1||
     !Array.isArray(s.party)||s.party.length!==1||
     !Number.isSafeInteger(s.formationRevision)||s.formationRevision<1)
    return null;
  const c=s.entries[0],p=s.party[0];
  if(!c||c.masterId!==11001||c.rarity!==1||c.authoritativeLevel!==1||
     !Number.isSafeInteger(c.backendOwnedId)||c.backendOwnedId<1||
     !Number.isSafeInteger(c.copies)||c.copies<1||
     !p||p.slot!==1||p.masterId!==11001)return null;
  return Object.freeze({
    scope:'r5-k2-current-verified-single-kirito-level1',
    epoch:frame.epoch,snapshot:s,level:1,masterId:11001,
    backendOwnedId:c.backendOwnedId,
    originalV05aVerifierRequired:true,
    onlyInitialStarter:true
  });
}
