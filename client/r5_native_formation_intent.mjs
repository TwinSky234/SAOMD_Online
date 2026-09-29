/** R5 source-only bridge: turn EXPLICIT original-native UI selections into
 * authenticated catalogue master IDs for the existing revisioned Party /
 * Favourite request controller. DOES NOT hook Android UI buttons or dispatch.
 *
 * Original object+0x10 = LOCAL owned ID (e.g. Kirito 71).
 * readMaster(object+0x18) = CATALOGUE master ID (Kirito 11001).
 * Supabase backend-owned ID is a distinct third namespace.
 * A native UI event is NOT trusted to provide a master ID: selection must
 * match BOTH pointerKey and localOwnedId in the complete current owned scan.
 */
'use strict';
import {bindR5NativeIdentities} from './r5_native_identity_contract.mjs';
import {planR5PartyChange,planR5FavoriteChange} from './r5_formation_action_plan.mjs';
const fail=reason=>{throw Error('R5 native formation intent STOP: '+reason);};
const record=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
const int=(x,min,max)=>Number.isSafeInteger(x)&&x>=min&&x<=max;
const onlyKeys=(value,expected)=>{
 if(!record(value)||Object.keys(value).sort().join(',')!==expected.slice().sort().join(','))
  fail('malformed explicit UI confirmation');
};
function entryContext(verifiedFrame,capture,event,getCurrentFrame,kind,key){
 if(typeof getCurrentFrame!=='function'||!record(verifiedFrame)||
    !int(verifiedFrame.epoch,1,Number.MAX_SAFE_INTEGER)||
    !record(verifiedFrame.snapshot))
  fail('missing same-installation authenticated frame');
 onlyKeys(event,['kind','epoch','revision',key]);
 if(event.kind!==kind||event.epoch!==verifiedFrame.epoch||
    event.revision!==verifiedFrame.snapshot.formationRevision)
  fail('UI confirmation stale or from wrong action/revision');
 const now=getCurrentFrame();
 if(!now||now.epoch!==verifiedFrame.epoch||now.snapshot!==verifiedFrame.snapshot)
  fail('account changed before native confirmation mapping');
 const bound=bindR5NativeIdentities(verifiedFrame.snapshot,capture);
 if(bound.formationRevision!==event.revision||
    bound.ownedCount!==verifiedFrame.snapshot.count)
  fail('native full scan and current owner count disagree');
 const lookup=new Map(bound.ownedNativeRows.map(c=>[c.pointerKey,c]));
 if(lookup.size!==bound.ownedCount)
  fail('ambiguous original owned pointer mapping');
 return {lookup,finish(){
  const current=getCurrentFrame();
  if(!current||current.epoch!==verifiedFrame.epoch||
     current.snapshot!==verifiedFrame.snapshot)
    fail('account changed while translating native selection');
 },snapshot:verifiedFrame.snapshot};
}
function resolveChoice(choice,lookup){
 onlyKeys(choice,['pointerKey','localOwnedId']);
 if(typeof choice.pointerKey!=='string'||choice.pointerKey.length<1||
    !int(choice.localOwnedId,1,0x7fffffff))
  fail('invalid original native selection');
 const owner=lookup.get(choice.pointerKey);
 if(!owner||owner.localOwnedId!==choice.localOwnedId)
  fail('native selection does not match this account original owned object');
 return owner.masterId;
}
function result(plan){
 return Object.freeze({scope:'r5-native-user-confirmation-offline-plan',
  intent:plan.intent,method:plan.method,path:plan.path,
  body:plan.body,expected_revision:plan.expected_revision,
  nativeInputWasTranslatedToCatalogueMaster:true,
  backendWritten:false,nativeSaveModified:false,scoutEnabled:false,
  actualAndroidButtonHookInstalled:false,authorizedPutDispatched:false,
  requiresTrustedCurrentSessionTransport:true,
  requiresFreshOwnedProfileAfterSuccess:true});
}
export function planR5NativePartyConfirmation(verifiedFrame,capture,event,getCurrentFrame){
 const context=entryContext(verifiedFrame,capture,event,getCurrentFrame,
  'explicit-native-party-confirm','slots');
 if(!Array.isArray(event.slots)||event.slots.length<1||event.slots.length>3)
  fail('invalid confirmed Party slot count');
 const slots=event.slots.map(row=>{
  onlyKeys(row,['slot','pointerKey','localOwnedId']);
  if(!int(row.slot,1,3))fail('invalid native Party slot');
  return {slot:row.slot,character_id:resolveChoice({
   pointerKey:row.pointerKey,localOwnedId:row.localOwnedId
  },context.lookup)};
 });
 const plan=planR5PartyChange(context.snapshot,event.revision,slots);
 context.finish();
 return result(plan);
}
export function planR5NativeFavouriteConfirmation(verifiedFrame,capture,event,getCurrentFrame){
 const context=entryContext(verifiedFrame,capture,event,getCurrentFrame,
  'explicit-native-favourite-confirm','choice');
 const master=event.choice===null?null:resolveChoice(event.choice,context.lookup);
 const plan=planR5FavoriteChange(context.snapshot,event.revision,master);
 context.finish();
 return result(plan);
}
