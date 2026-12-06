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
 const owned=verifiedProfile(raw.ownedProfile),c=raw.catalog;
 if(!c||c.scope!=='registered-live-scout-catalog'||c.version!==1||c.build!==555||
    c.defaultBannerId!==DEFAULT||c.defaultClientId!==CLIENT||
    c.refresh!=='on-every-scout-open'||typeof c.drawsEnabled!=='boolean'||
    !digest(c.catalogDigest)||!integer(c.pilotMaxCount,0,11)||
    (c.drawsEnabled===true?![1,11].includes(c.pilotMaxCount):c.pilotMaxCount!==0)||
    !Array.isArray(c.banners)||c.banners.length<1||c.banners.length>128)
  rejectInGameGateway('live server Scout menu metadata');
 const original=new Set(originalMasterIds),clientIds=new Set(),digests=new Set();
 const available=new Set(),entries=[];
 for(let index=0;index<c.banners.length;index++){
  const b=c.banners[index],prices=b?.prices;
  const entryDigest=digest(b?.catalogDigest)?b.catalogDigest:(c.banners.length===1?c.catalogDigest:null);
  const rows=Array.isArray(b?.pool)?b.pool:(c.banners.length===1&&Array.isArray(c.pool)?c.pool:null);
  if(!b||!integer(b.clientId,1,0xffffffff)||clientIds.has(b.clientId)||
     !entryDigest||digests.has(entryDigest)||b.backendBannerId!==DEFAULT||
     b.displayOrder!==index||b.isDefault!==(index===0)||b.mode!=='normal'||
     b.drawsEnabled!==c.drawsEnabled||typeof b.name!=='string'||!b.name||
     b.name.length>96||typeof b.description!=='string'||b.description.length>255||
     !((b.art?.kind==='bundled-default'&&b.art?.key==='dream_stage_default.jpg')||
       (b.art?.kind==='scheduled-original'&&typeof b.art?.key==='string'&&
        /^[A-Za-z0-9_.-]+\.png$/.test(b.art.key)))||
     !Array.isArray(prices)||prices.length!==2||prices[0].count!==1||
     prices[1].count!==11||!integer(prices[0].cost,1,195225786)||
     !integer(prices[1].cost,1,2147483647)||!Array.isArray(rows)||
     rows.length<1||rows.length>4096)
    rejectInGameGateway('native Scout banner entry layout');
  if(index===0){if(b.clientId!==CLIENT)rejectInGameGateway('permanent default Scout must remain first');}
  else if(b.clientId===CLIENT||typeof b.scheduledSourceBannerId!=='string'||
          !b.scheduledSourceBannerId||!integer(b.scheduledSourceTargetId,1,0x7fffffff)||
          b.art?.kind!=='scheduled-original')
   rejectInGameGateway('scheduled Scout identity missing');
  clientIds.add(b.clientId);digests.add(entryDigest);
  const pool=new Set();let total=0;
  for(const row of rows){
   if(!row||!integer(row.characterId,1,0xffffffff)||!integer(row.weight)||
      !integer(row.rarity,1,6)||pool.has(row.characterId)||!original.has(row.characterId))
    rejectInGameGateway('invalid/non-original server master in live banner');
   total+=row.weight;pool.add(row.characterId);available.add(row.characterId);
  }
  if(!integer(total)||b.poolCount!==rows.length||b.totalWeight!==total)
   rejectInGameGateway('Scout server rate weight mismatch');
  entries.push(Object.freeze({...b,catalogDigest:entryDigest,
   prices:prices.map(p=>({...p})),pool:rows.map(row=>({...row}))}));
 }
 const quotes=entries.map(entry=>Object.freeze({clientId:entry.clientId,
  catalogDigest:entry.catalogDigest,singleCost:entry.prices[0].cost,
  elevenCost:entry.prices[1].cost,
  scheduledSourceBannerId:entry.scheduledSourceBannerId??null,
  scheduledSourceTargetId:entry.scheduledSourceTargetId??null}));
 return Object.freeze({scope:'registered-scout-readonly-preview',bannerId:DEFAULT,
  singleCost:quotes[0].singleCost,elevenCost:quotes[0].elevenCost,
  catalogDigest:quotes[0].catalogDigest,menuCatalogDigest:c.catalogDigest,
  drawsEnabled:c.drawsEnabled,pilotMaxCount:c.pilotMaxCount,
  scheduledSourceBannerId:quotes[0].scheduledSourceBannerId,
  bannerEntries:entries,quotes,registeredOwnedCount:owned.size,
  availableMasterCount:available.size,balance:raw.ownedProfile.player.diamonds,
  offlineRosterMerged:false,drawSubmitted:false});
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
 // A committed journal recovery must remain reconcilable even after the live
 // charged-draw rollout is closed. The current rollout only gates NEW draw
 // submissions; it must not strand an already-paid request.
 const recoveredIntent=raw.replayedIntent===true;
 const replayed=raw.nativeDeliveryAttempted===true;
 if(!recoveredIntent&&!replayed&&count>verifiedPreview.pilotMaxCount)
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
 const quotes=Array.isArray(verifiedPreview.quotes)&&verifiedPreview.quotes.length?
  verifiedPreview.quotes:[{clientId:CLIENT,catalogDigest:verifiedPreview.catalogDigest,
   singleCost:verifiedPreview.singleCost,elevenCost:verifiedPreview.elevenCost,
   scheduledSourceBannerId:verifiedPreview.scheduledSourceBannerId??null,
   scheduledSourceTargetId:null}];
 let quote=quotes.find(q=>q.catalogDigest===raw.catalogDigest);
 if(!quote){
  if(!recoveredIntent&&!replayed)rejectInGameGateway('Scout confirmed menu entry is no longer visible');
  quote={clientId:CLIENT,catalogDigest:raw.catalogDigest,singleCost:d.cost,elevenCost:d.cost,
   scheduledSourceBannerId:d.scheduled_source_banner_id??null,
   scheduledSourceTargetId:d.scheduled_source_target_id??null};
 }
 if(!recoveredIntent&&!replayed&&(verifiedPreview.drawsEnabled!==true||
    d.cost!==(count===1?quote.singleCost:quote.elevenCost)))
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
  presentationClientId:quote.clientId,
  scheduledSourceBannerId:quote.scheduledSourceBannerId??null,
  scheduledSourceTargetId:quote.scheduledSourceTargetId??null,
  beforeOwnedCount:before.size,afterOwnedCount:after.size,
  newMasterIds:[...added].sort((a,b)=>a-b),
  nativeResponse:{data:{items,remain_resource:d.balance}},
  nativeOwnedPlan:ownedPlan,
  originalKiritoNativeLevelPolicy:'retain-existing-k1-level70-baseline',
  offlineDummyDriverMergeUsed:false,nativeRosterActuallyHydrated:false,
  nativeDrawDeliveryAcknowledged:false,replayed,recoveredIntent
 });
}
