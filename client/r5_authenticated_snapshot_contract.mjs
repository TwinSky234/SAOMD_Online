/* R5 v0.5a in-process ownership snapshot contract: original verifier must have
 * produced its EXACT success log in the SAME thread/invocation. No bearer cache.
 * This is pure, not an installed native hook or actual Level 1 UI hydration.
 */
'use strict';
const bad=msg=>{throw new Error('R5 authenticated snapshot STOP: '+msg);};
const obj=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
const int=(x,min,max)=>Number.isSafeInteger(x)&&x>=min&&x<=max;
const SUCCESS=/^v0\.5a owned-profile-verified inventoryCount=(\d+) partyCount=(\d+) native-save-unchanged$/;

export function validateR5Snapshot(frame,profile){
 if(!obj(frame)||!obj(profile)||frame.sameThreadVerified!==true)
   bad('original v0.5a same-thread verifier success absent');
 const hit=typeof frame.verifierSuccessLog==='string'?SUCCESS.exec(frame.verifierSuccessLog):null;
 if(!hit)bad('original v0.5a exact success message absent');
 if(!int(frame.previousInventoryCount,1,4096)||
    profile.version!==1||profile.build!==555||
    profile.scope!=='registered-owned-profile'||profile.complete!==true||
    !int(profile.formation_revision,1,Number.MAX_SAFE_INTEGER-1))
   bad('invalid or incomplete registered owned snapshot');
 if(!obj(profile.player)||typeof frame.verifiedPlayerId!=='string'||
    !/^[0-9a-fA-F-]{36}$/.test(frame.verifiedPlayerId)||
    profile.player.id!==frame.verifiedPlayerId||
    !/^SAO-[0-9A-F]{20}$/.test(frame.verifiedPlayerCode)||
    profile.player.player_code!==frame.verifiedPlayerCode)
   bad('account identity not matched');
 if(!Array.isArray(profile.inventory)||!Array.isArray(profile.party)||
    profile.inventory.length!==frame.previousInventoryCount||
    profile.inventory.length!==Number(hit[1])||
    profile.party.length!==Number(hit[2])||
    profile.inventory.length>4096||
    profile.party.length<1||profile.party.length>3)
   bad('original and captured inventory/Party count disagree');
 if(!int(profile.player.rank,1,255)||
    !int(profile.player.rank_exp,0,Number.MAX_SAFE_INTEGER)||
    !int(profile.player.diamonds,0,Number.MAX_SAFE_INTEGER))
   bad('invalid player counters');
 const owned=new Map(),backend=new Set();
 for(const c of profile.inventory){
  if(!obj(c)||!int(c.character_id,1,0xffffffff)||
     !int(c.backend_owned_id,1,0x7fffffff)||
     !int(c.level,1,1000)||!int(c.copies,1,Number.MAX_SAFE_INTEGER)||
     !int(c.rarity,1,6)||typeof c.name!=='string'||c.name.length<1||
     typeof c.sprite_image!=='string'||owned.has(c.character_id)||
     backend.has(c.backend_owned_id))bad('invalid or duplicate authenticated character');
  backend.add(c.backend_owned_id);
  owned.set(c.character_id,Object.freeze({
   masterId:c.character_id,backendOwnedId:c.backend_owned_id,
   authoritativeLevel:c.level,rarity:c.rarity,copies:c.copies,
   name:c.name,sprite_image:c.sprite_image
  }));
 }
 const slots=new Set(),masters=new Set(),party=[];
 for(const p of profile.party){
  if(!obj(p)||!int(p.slot,1,3)||!owned.has(p.character_id)||
     slots.has(p.slot)||masters.has(p.character_id)||
     p.backend_owned_id!==owned.get(p.character_id).backendOwnedId)
   bad('Party reference unowned/duplicated/invalid');
  slots.add(p.slot);masters.add(p.character_id);
  party.push(Object.freeze({slot:p.slot,masterId:p.character_id}));
 }
 if(!slots.has(1))bad('Party leader missing');
 const favorite=profile.favorite_character_id;
 if(favorite!==null&&(!int(favorite,1,0xffffffff)||!owned.has(favorite)))
   bad('Favourite not owned');
 return Object.freeze({scope:'r5-validated-in-process-owned-snapshot',build:555,
  count:owned.size,formationRevision:profile.formation_revision,
  entries:Object.freeze([...owned.values()]),
  party:Object.freeze(party.sort((a,b)=>a.slot-b.slot)),
  favoriteMasterId:favorite,originalV05aVerifierPassed:true,
  nativeUiInstalled:false,levelHydrationImplemented:false,
  nativeSaveModified:false,backendWritten:false,scoutEnabled:false,
  chargedDrawsEnabled:false});
}
