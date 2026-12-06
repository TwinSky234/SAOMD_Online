/**
 * R5 complete authenticated inventory/formation DETAIL VIEW MODEL.
 * Connects the original native character identity scan to one SAME-EPOCH
 * original v0.5a profile snapshot. Pure, no game memory access or UI hook.
 * None of the 952 offline DummyDriver objects is evidence of ownership.
 */
'use strict';
import {bindR5NativeIdentities} from './r5_native_identity_contract.mjs';
const bad=why=>{throw Error('R5 native scene view STOP: '+why);};
const object=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
const int=(n,max)=>Number.isSafeInteger(n)&&n>=1&&n<=max;
const frozen=items=>Object.freeze(items.map(x=>Object.freeze(x)));
export function buildR5NativeSceneView(frame,capture,getCurrentFrame){
 if(!object(frame)||!int(frame.epoch,Number.MAX_SAFE_INTEGER)||
    !object(frame.snapshot)||typeof getCurrentFrame!=='function')
   bad('same-installation authenticated frame unavailable');
 const sameFrame=()=>{
  const now=getCurrentFrame();
  return !!now&&now.epoch===frame.epoch&&now.snapshot===frame.snapshot;
 };
 if(!sameFrame())bad('verified profile changed before native scene construction');
 const snapshot=frame.snapshot;
 const original=bindR5NativeIdentities(snapshot,capture);
 const originalByMaster=new Map(original.ownedNativeRows.map(r=>[r.masterId,r]));
 const inventory=frozen(snapshot.entries.map(item=>{
  const model=originalByMaster.get(item.masterId);
  if(!model||model.backendOwnedId!==item.backendOwnedId||
     model.authoritativeLevel!==item.authoritativeLevel)
   bad('backend native model identity/Level disagrees');
  return {
   masterCharacterId:item.masterId,backendOwnedId:item.backendOwnedId,
   localNativeOwnedId:model.localOwnedId,originalPointerKey:model.pointerKey,
   serverLevel:item.authoritativeLevel,
   rarity:item.rarity,copies:item.copies,name:item.name,
   spriteImage:item.sprite_image
  };
 }));
 const byMaster=new Map(inventory.map(x=>[x.masterCharacterId,x]));
 if(byMaster.size!==snapshot.count)bad('duplicate owned master on display model');
 const slots=new Set(),members=new Set();
 const party=frozen(snapshot.party.map(r=>{
  if(!object(r)||!int(r.slot,3)||slots.has(r.slot)||
     members.has(r.masterId)||!byMaster.has(r.masterId))
   bad('invalid server-selected native Party member');
  slots.add(r.slot);members.add(r.masterId);
  const entry=byMaster.get(r.masterId);
  return {slot:r.slot,masterCharacterId:r.masterId,
   originalPointerKey:entry.originalPointerKey,
   localNativeOwnedId:entry.localNativeOwnedId,serverLevel:entry.serverLevel};
 }).sort((a,b)=>a.slot-b.slot));
 if(!slots.has(1))bad('missing authenticated Party Slot1');
 const favourite=snapshot.favoriteMasterId===null?null:byMaster.get(snapshot.favoriteMasterId);
 if(snapshot.favoriteMasterId!==null&&!favourite)bad('Favourite is not owned');
 if(!sameFrame())bad('profile switched while native view was being built');
 return Object.freeze({
  scope:'r5-internal-authenticated-original-native-scene-model',
  build:555,verifiedEpoch:frame.epoch,formationRevision:snapshot.formationRevision,
  ownedInventoryCount:inventory.length,
  originalDummyDriverSourceCount:original.originalNativeCount,
  excludedUnownedOriginalObjects:original.excludedUnownedCount,
  ownedInventory:inventory,
  party,
  favourite:favourite?Object.freeze({
   masterCharacterId:favourite.masterCharacterId,
   localNativeOwnedId:favourite.localNativeOwnedId,
   originalPointerKey:favourite.originalPointerKey,
   serverLevel:favourite.serverLevel
  }):null,
  nativeInventoryScreenHooked:false,nativeTownScreenHooked:false,
  nativePartyScreenHooked:false,nativeDetailScreenHooked:false,
  nativeFavouriteScreenHooked:false,
  originalGlobalRosterChanged:false,nativeSaveModified:false,
  backendWritten:false,scoutEnabled:false
 });
}
export function resolveR5OwnedCharacterDetail(view,choice){
 if(!object(view)||view.scope!=='r5-internal-authenticated-original-native-scene-model'||
    !Array.isArray(view.ownedInventory)||!object(choice)||
    typeof choice.originalPointerKey!=='string'||
    !int(choice.localNativeOwnedId,0x7fffffff))
   bad('no authenticated native character-detail context');
 const match=view.ownedInventory.filter(row=>
  row.originalPointerKey===choice.originalPointerKey&&
  row.localNativeOwnedId===choice.localNativeOwnedId);
 if(match.length!==1)bad('native character detail not actually backend-owned');
 const row=match[0];
 return Object.freeze({scope:'r5-owned-character-detail-model',
  masterCharacterId:row.masterCharacterId,backendOwnedId:row.backendOwnedId,
  serverLevel:row.serverLevel,rarity:row.rarity,copies:row.copies,
  name:row.name,spriteImage:row.spriteImage,nativeDetailUiHookInstalled:false,
  nativeSaveModified:false,backendWritten:false});
}
