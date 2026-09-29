/**
 * R5 account-owned Party/Favourite mutation workflow, with injected privileged
 * transport. No native hooks, no credentials, no background writes, no Scout.
 *
 * Port contract: getSessionEpoch() returns a positive monotonically updated
 * installation/session generation; getVerifiedSnapshot() returns already
 * authenticated v0.5a + server profile validation result for that generation;
 * authorizedPut() is provided ONLY by the existing credential owner; and
 * refreshAndVerify() MUST do a new authenticated GET and the FULL original
 * same-installation/server receipt/ownership validation before returning.
 *
 * This module never calls the network on its own and is NOT hooked to the
 * game's Party UI until native button/event mapping is established.
 */
'use strict';
import {planR5PartyChange,planR5FavoriteChange} from './r5_formation_action_plan.mjs';
const fail=s=>{throw Error('R5 formation controller STOP: '+s);};
const validEpoch=x=>Number.isSafeInteger(x)&&x>0;
const entryMaster=x=>x&&Number.isSafeInteger(x.masterId)&&x.masterId>0;
function assertSnapshot(s){
 if(!s||s.scope!=='r5-validated-in-process-owned-snapshot'||s.build!==555||
    s.originalV05aVerifierPassed!==true||!Array.isArray(s.entries)||
    s.count!==s.entries.length||s.count<1||s.count>4096||
    !s.entries.every(entryMaster)||new Set(s.entries.map(e=>e.masterId)).size!==s.count||
    !Array.isArray(s.party)||!s.party.some(e=>e.slot===1)||
    !Number.isSafeInteger(s.formationRevision)||s.formationRevision<1||
    s.nativeSaveModified!==false||s.backendWritten!==false||s.scoutEnabled!==false)
   fail('no complete verified account snapshot');
}
function equalParty(a,b){
 return a.length===b.length&&a.every((row,i)=>row.slot===b[i].slot&&
   row.masterId===b[i].masterId);
}
export function createR5FormationController(ports){
 const {getVerifiedSnapshot,getSessionEpoch,authorizedPut,refreshAndVerify}=ports||{};
 if([getVerifiedSnapshot,getSessionEpoch,authorizedPut,refreshAndVerify].some(x=>typeof x!=='function'))
   fail('explicit authenticated transport ports required');
 let busy=false,recovery=false;
 const status=()=>Object.freeze({busy,recoveryRequired:recovery,nativeUiWired:false});
 async function perform(type,choice){
  if(busy)fail('a previous formation request remains active');
  if(recovery)fail('authoritative refresh required before another change');
  busy=true;
  try{
   const epoch=getSessionEpoch(),previous=getVerifiedSnapshot();
   if(!validEpoch(epoch))fail('invalid session epoch');
   assertSnapshot(previous);
   const plan=type==='party'?
     planR5PartyChange(previous,previous.formationRevision,choice):
     planR5FavoriteChange(previous,previous.formationRevision,choice);
   // A controller MUST be invoked after an actual player UI action, never
   // automatically when a new profile/starter is first initialized.
   if(getSessionEpoch()!==epoch||getVerifiedSnapshot()!==previous)
     fail('owner/session snapshot changed before dispatch');
   recovery=true; // A timeout can be an ambiguous committed write; never auto-retry.
   const reply=await authorizedPut(Object.freeze({method:plan.method,path:plan.path,
     body:plan.body,expectedSessionEpoch:epoch,intent:plan.intent}));
   if(!reply||reply.ok!==true)
     fail('transaction not confirmed; authoritative refresh required');
   if(getSessionEpoch()!==epoch)
     fail('session changed after backend response');
   const fresh=await refreshAndVerify(epoch); // FULL same-account receipt verification.
   assertSnapshot(fresh);
   if(getSessionEpoch()!==epoch||getVerifiedSnapshot()!==fresh||
      fresh.formationRevision!==previous.formationRevision+1)
     fail('refresh is stale or belongs to a different installation epoch');
   if(type==='party'){
    const expected=plan.body.slots.map(row=>({slot:row.slot,masterId:row.character_id}));
    if(!equalParty(fresh.party,expected))fail('refreshed Party differs from user selection');
   }else if(fresh.favoriteMasterId!==plan.body.character_id)
     fail('refreshed Favourite differs from user selection');
   // The fresh snapshot is authoritative; no local native save/profile patch.
   recovery=false;
   return Object.freeze({committed:true,source:'freshly-verified-owned-profile',
     priorFormationRevision:previous.formationRevision,
     currentFormationRevision:fresh.formationRevision,
     snapshot:fresh,nativeSaveModified:false,scoutEnabled:false});
  }finally{busy=false;}
 }
 async function recoverFromUncertainOutcome(){
  if(busy)fail('cannot recover during an in-flight request');
  if(!recovery)return status();
  busy=true;
  try{
   const epoch=getSessionEpoch();
   if(!validEpoch(epoch))fail('invalid session epoch');
   // This MUST issue a new authenticated GET + original receipt verifier.
   const fresh=await refreshAndVerify(epoch);
   assertSnapshot(fresh);
   if(getSessionEpoch()!==epoch||getVerifiedSnapshot()!==fresh)
     fail('recovery snapshot not the latest verified current session');
   recovery=false;
   return status();
  }finally{busy=false;}
 }
 return Object.freeze({status,submitExplicitPartyChoice:slots=>perform('party',slots),
  submitExplicitFavouriteChoice:id=>perform('favourite',id),
  recoverFromUncertainOutcome});
}
