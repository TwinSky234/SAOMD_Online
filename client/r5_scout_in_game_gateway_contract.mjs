/* Pure Android in-game Scout gateway JSON contract (M8, source-only).
 *
 * The future one-time BASE Java gateway performs HTTPS inside the existing
 * encrypted installation identity. Its public return values contain ONLY
 * the registered player-owned before/after profiles, current read-only server
 * catalog and the journaled draw receipt. No tokens, offline 952 capture,
 * arbitrary remote script execution or executable hotpatching.
 */
'use strict';
const rejectInGameGateway=(why)=>{throw Error('R5 private in-game Scout gateway rejected: '+why);};
const integer=(x,a=1,b=2147483647)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
const DEFAULT='personal-client555',CLIENT=555001,STARTER=11001;
const digest=x=>typeof x==='string'&&/^[0-9a-f]{64}$/.test(x);
const code=x=>typeof x==='string'&&/^SAO-[A-F0-9]{20}$/.test(x);
function compactLocalIds(masters){
 const starter=masters.get(STARTER);
 if(!starter)rejectInGameGateway('starter missing');
 const others=[...masters.entries()].filter(([master])=>master!==STARTER)
  .sort((a,b)=>a[1].backend_owned_id-b[1].backend_owned_id);
 const map=new Map([[STARTER,1]]);
 others.forEach(([master],i)=>map.set(master,i+2));
 if(map.size!==masters.size||map.size>4096)
  rejectInGameGateway('compact native local ID mapping invalid');
 return map;
}

function verifiedProfile(p){
 if(!p||p.version!==1||p.build!==555||
    p.scope!=='registered-owned-profile'||p.complete!==true||
    !p.player||typeof p.player.id!=='string'||!code(p.player.player_code)||
    !integer(p.player.diamonds,0,2147483647)||
    !integer(p.formation_revision,1,9007199254740990)||
    !Array.isArray(p.inventory)||p.inventory.length<1||
    p.inventory.length>4096||!Array.isArray(p.party))rejectInGameGateway('registered owner missing');
 const masters=new Map(),nativeIds=new Set();
 for(const row of p.inventory){
  if(!row||!integer(row.character_id,1,0xffffffff)||
     !integer(row.backend_owned_id)||!integer(row.level,1,1000)||
     !integer(row.copies,1,Number.MAX_SAFE_INTEGER)||
     !integer(row.rarity,1,6)||masters.has(row.character_id)||
     nativeIds.has(row.backend_owned_id))rejectInGameGateway('invalid authenticated owned inventory');
  masters.set(row.character_id,row);
  nativeIds.add(row.backend_owned_id);
 }
 if(!masters.has(STARTER)||masters.get(STARTER).rarity!==1)rejectInGameGateway('starter missing');
 compactLocalIds(masters);
 const slots=new Set(),partyMasters=new Set();
 for(const row of p.party){
  if(!row||!integer(row.slot,1,3)||slots.has(row.slot)||
     !masters.has(row.character_id)||partyMasters.has(row.character_id)||
     row.backend_owned_id!==masters.get(row.character_id).backend_owned_id)
    rejectInGameGateway('party must be owned');
  slots.add(row.slot);partyMasters.add(row.character_id);
 }
 if(!slots.has(1)||(p.favorite_character_id!==null&&
    !masters.has(p.favorite_character_id)))rejectInGameGateway('leader/favourite invalid');
 return masters;
}

export function validateInGameScoutPreview(raw, originalMasterIds){
 if(!raw||raw.scope!=='r5-in-game-scout-preview'||
    raw.pendingDrawRequiresReconciliation!==false||
    !Array.isArray(originalMasterIds)||originalMasterIds.length<1)
  rejectInGameGateway('Scout menu has pending draw or missing original catalogue');
 const owned=verifiedProfile(raw.ownedProfile);
 const c=raw.catalog;
 if(!c||c.scope!=='registered-live-scout-catalog'||
    c.version!==1||c.build!==555||c.defaultBannerId!==DEFAULT||
    c.defaultClientId!==CLIENT||c.refresh!=='on-every-scout-open'||
    typeof c.drawsEnabled!=='boolean'||
    !integer(c.pilotMaxCount,0,11)||
     (c.drawsEnabled===true?![1,11].includes(c.pilotMaxCount):
      c.pilotMaxCount!==0)||
    !digest(c.catalogDigest)||!Array.isArray(c.banners)||
    c.banners.length!==1||!Array.isArray(c.pool)||c.pool.length<1||
    c.pool.length>4096)rejectInGameGateway('live server default Scout metadata');
 const b=c.banners[0],prices=b?.prices;
 if(!b||b.clientId!==CLIENT||b.backendBannerId!==DEFAULT||
    b.displayOrder!==0||b.isDefault!==true||b.mode!=='normal'||
    b.drawsEnabled!==c.drawsEnabled||
    typeof b.name!=='string'||!b.name||b.name.length>96||
    typeof b.description!=='string'||b.description.length>255||
     !((b.art?.kind==='bundled-default'&&b.art?.key==='dream_stage_default.jpg')||
       (b.art?.kind==='scheduled-original'&&typeof b.art?.key==='string'&&
        /^[A-Za-z0-9_.-]+\.png$/.test(b.art.key)))||
    !Array.isArray(prices)||prices.length!==2||
    prices[0].count!==1||prices[1].count!==11||
    !integer(prices[0].cost,1,195225786)||
     !integer(prices[1].cost,1,2147483647)||
    b.poolCount!==c.pool.length)rejectInGameGateway('default-first native banner layout');
 const original=new Set(originalMasterIds),pool=new Set();let total=0;
 for(const row of c.pool){
  if(!row||!integer(row.characterId,1,0xffffffff)||
     !integer(row.weight)||!integer(row.rarity,1,6)||
     pool.has(row.characterId)||!original.has(row.characterId))
   rejectInGameGateway('invalid/non-original server master in live banner');
  total+=row.weight;pool.add(row.characterId);
 }
 if(!integer(total)||b.totalWeight!==total)
  rejectInGameGateway('Scout server rate weight mismatch');
 // A new account may own ONLY Kirito while pool contains many unowned masters.
 return Object.freeze({
  scope:'registered-scout-readonly-preview',bannerId:DEFAULT,
  singleCost:prices[0].cost,elevenCost:prices[1].cost,
  catalogDigest:c.catalogDigest,drawsEnabled:c.drawsEnabled,
  pilotMaxCount:c.pilotMaxCount,
   scheduledSourceBannerId:typeof c.scheduledSourceBannerId==='string'?
    c.scheduledSourceBannerId:null,
  bannerEntries:[{...b,prices:prices.map(p=>({...p}))}],
  registeredOwnedCount:owned.size,
  availableMasterCount:pool.size,balance:raw.ownedProfile.player.diamonds,
  offlineRosterMerged:false,drawSubmitted:false
 });
}

export function reconcileInGameScoutDraw(raw,count,verifiedPreview,originalMasterIds){
 if(!raw||raw.scope!=='r5-in-game-scout-prepared-pending-native-readback'||
    ![1,11].includes(count)||!verifiedPreview||
    verifiedPreview.scope!=='registered-scout-readonly-preview'||
    !Array.isArray(originalMasterIds)||!digest(raw.catalogDigest)||
    typeof raw.requestKey!=='string'||!/^scout_[A-Za-z0-9_-]{24,64}$/.test(raw.requestKey))
  rejectInGameGateway('missing original confirmed Scout intent');
 const before=verifiedProfile(raw.before),after=verifiedProfile(raw.after);
 const beforeLocal=compactLocalIds(before),afterLocal=compactLocalIds(after);
 if(count>verifiedPreview.pilotMaxCount)
  rejectInGameGateway('Scout count exceeds current server rollout');
 const a=raw.before.player,z=raw.after.player,d=raw.draw;
 if(a.id!==z.id||a.player_code!==z.player_code||
    raw.before.formation_revision!==raw.after.formation_revision||
    JSON.stringify(raw.before.party)!==JSON.stringify(raw.after.party)||
    raw.before.favorite_character_id!==raw.after.favorite_character_id||
    !d||d.banner_id!==DEFAULT||
    typeof d.draw_id!=='string'||!d.draw_id||
    d.expected_catalog_digest!==raw.catalogDigest||
    !integer(d.cost,0)||!integer(d.balance,0)||
    !Array.isArray(d.results)||d.results.length!==count||
    a.diamonds-d.cost!==d.balance||z.diamonds!==d.balance)
  rejectInGameGateway('account/party/receipt/wallet changed during Scout');
 // Reusing the SAME journal key is harmless if the original C++ event was
 // NEVER claimed. The Java journal persists nativeDeliveryAttempted BEFORE
 // calling GameApi, so only an already-claimed event must suppress replay.
 const recoveredIntent=raw.replayedIntent===true;
 const replayed=raw.nativeDeliveryAttempted===true;
 // A new confirmation must still bind exactly the quote displayed by this
 // in-game screen. A pending old key may be recovered without reenacting it
 // after the Supabase admin changed the current banner.
 if(!recoveredIntent&&!replayed&&
    (verifiedPreview.drawsEnabled!==true||
    verifiedPreview.catalogDigest!==raw.catalogDigest||
    d.cost!==(count===1?verifiedPreview.singleCost:verifiedPreview.elevenCost)))
  rejectInGameGateway('Scout confirmed stale menu price/revision');
 const allowed=new Set(originalMasterIds);
 const copies=new Map([...before].map(([id,row])=>[id,row.copies]));
 const added=new Set(),items=[];
 for(const result of d.results){
  const master=result?.character_id,owner=after.get(master),prev=copies.get(master)||0;
  if(!integer(master,1,0xffffffff)||!allowed.has(master)||
     !owner||!integer(result.copies,1,Number.MAX_SAFE_INTEGER)||
     result.copies!==prev+1||result.is_new!==(prev===0)||
     result.rarity!==owner.rarity||
     !integer(result.replace_item_id??0,0)||
     !integer(result.replace_item_amount??0,0)||
     ((result.replace_item_id??0)===0)!==
      ((result.replace_item_amount??0)===0)||
     (result.is_new===true&&(result.replace_item_id||result.replace_item_amount)))
   rejectInGameGateway('unowned/newness/duplicate result differs from full backend');
  copies.set(master,prev+1);
  if(prev===0)added.add(master);
  const local=afterLocal.get(master);
  items.push({master_data_id:master,user_data_id:local,
   id:local,master_character_id:master,level:owner.level,
   character_replace_item_id:result.replace_item_id??0,
   item_type:1,amount:1,total:result.copies,
   animation_rarity:result.rarity,
   replace_item_amount:result.replace_item_amount??0,
   is_new:result.is_new,is_evolution:false});
 }
 if(after.size!==before.size+added.size)rejectInGameGateway('unexpected extra post-draw owner');
 for(const [master,row] of after){
  if(row.copies!==copies.get(master))rejectInGameGateway('copy delta mismatch');
  const old=before.get(master);
  if(old&&(old.backend_owned_id!==row.backend_owned_id||
      old.level!==row.level||old.rarity!==row.rarity||
      beforeLocal.get(master)!==afterLocal.get(master)))
   rejectInGameGateway('preexisting owner ID/Level changed unexpectedly');
 }
 const ownedPlan=[...after].map(([master,row])=>({
  masterId:master,localId:afterLocal.get(master),
  backendOwnedId:row.backend_owned_id,backendLevel:row.level,copies:row.copies
 })).sort((a,b)=>a.backendOwnedId-b.backendOwnedId);
 return Object.freeze({
  scope:'registered-scout-acquisition-reconciled',version:1,build:555,
  requestKey:raw.requestKey,drawId:d.draw_id,cost:d.cost,
  catalogDigest:raw.catalogDigest,backendBannerId:DEFAULT,
  beforeOwnedCount:before.size,afterOwnedCount:after.size,
  newMasterIds:[...added].sort((a,b)=>a-b),
  nativeResponse:{data:{items,remain_resource:d.balance}},
  nativeOwnedPlan:ownedPlan,
  originalKiritoNativeLevelPolicy:'retain-existing-k1-level70-baseline',
  offlineDummyDriverMergeUsed:false,nativeRosterActuallyHydrated:false,
  nativeDrawDeliveryAcknowledged:false,replayed,recoveredIntent
 });
}
