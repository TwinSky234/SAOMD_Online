/**
 * R5 end-to-end SOURCE wiring, from an EXPLICIT native UI confirmation to the
 * EXISTING transactional, authorised /v1/party and /v1/favorite transport.
 * This module does NOT install an Android click hook or hold credentials.
 *
 * IMPORTANT: original v0.5a verifier generation INCREMENTS upon every new
 * /v1/owned-profile refresh. Installation-session epoch MUST be a separate
 * stable account/login generation: only switch it upon login/account change.
 * Never use the transient verification generation as getSessionEpoch().
 */
'use strict';
import {createR5FormationController} from './r5_formation_controller.mjs';
import {planR5NativePartyConfirmation,planR5NativeFavouriteConfirmation}
 from './r5_native_formation_intent.mjs';
const fail=reason=>{throw Error('R5 connected native formation STOP: '+reason);};
const valid=x=>Number.isSafeInteger(x)&&x>0;
export function createR5NativeFormationCommitAdapter(ports){
 const {getVerifiedFrame,getCompleteNativeCapture,getInstallationSessionEpoch,
  authorizedPut,refreshAndVerify}=ports||{};
 if([getVerifiedFrame,getCompleteNativeCapture,getInstallationSessionEpoch,
     authorizedPut,refreshAndVerify].some(f=>typeof f!=='function'))
  fail('trusted in-process native, original verifier and current-credential transport required');
 const controller=createR5FormationController({
  getSessionEpoch:getInstallationSessionEpoch,
  getVerifiedSnapshot:()=>getVerifiedFrame()?.snapshot??null,
  authorizedPut,refreshAndVerify
 });
 const preview=(type,event)=>{
  if(controller.status().busy||controller.status().recoveryRequired)
   fail('previous transaction active or requires authoritative recovery');
  const installEpoch=getInstallationSessionEpoch();
  const frame=getVerifiedFrame();
  if(!valid(installEpoch)||!frame||!valid(frame.epoch)||
     !frame.snapshot||frame.snapshot.originalV05aVerifierPassed!==true)
   fail('no complete current installation/profile verification');
  // Trusted port returns ONLY a complete, read-only original native scan.
  // A native screen selection is not ownership merely because it has a pointer.
  const capture=getCompleteNativeCapture();
  const plan=type==='party'?
    planR5NativePartyConfirmation(frame,capture,event,getVerifiedFrame):
    planR5NativeFavouriteConfirmation(frame,capture,event,getVerifiedFrame);
  const after=getVerifiedFrame();
  if(getInstallationSessionEpoch()!==installEpoch||!after||
     after.epoch!==frame.epoch||after.snapshot!==frame.snapshot)
   fail('account changed while mapping original native UI confirmation');
  return plan;
 };
 async function submitNativePartyConfirmation(event){
  // Only an actual user click callback may invoke this method. Never invoke
  // on initial registration, Town entry or passive roster rendering.
  const p=preview('party',event);
  return controller.submitExplicitPartyChoice(p.body.slots);
 }
 async function submitNativeFavouriteConfirmation(event){
  const p=preview('favourite',event);
  return controller.submitExplicitFavouriteChoice(p.body.character_id);
 }
 return Object.freeze({
  status:()=>Object.freeze({...controller.status(),
   actualAndroidClickHookInstalled:false,sourceTransportPortsConnected:true}),
  previewNativePartyConfirmation:event=>preview('party',event),
  previewNativeFavouriteConfirmation:event=>preview('favourite',event),
  submitNativePartyConfirmation,submitNativeFavouriteConfirmation,
  recoverFromUncertainOutcome:()=>controller.recoverFromUncertainOutcome()
 });
}
