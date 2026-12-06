import {cost,duplicate,packID,pickMedalUnit,randomTicket,rules,ruleset} from './sword_dance.mjs';
import {assaultTeamRecordCrystal,characterRecordCrystalRules,itemScoutRules,itemScoutScope} from './item_scout_rules.mjs';
import {firstEventScoutBuild,medalRequestKey,validScoutEvent} from './scout_context.mjs';
import {readDreamingCityRedemption} from './dreaming_city_redemption.mjs';
import {readShopCrystalPack} from './shop_crystal_schedule.mjs';
import {shopCrystalCampaigns} from './crystal_scout_rules.mjs';

export const scope='registered-medal-scout';
export const recordCrystalCatalogScope='registered-character-record-crystals';
export class MedalScoutError extends Error {}
const need=(condition,message)=>{if(!condition)throw new MedalScoutError(message);};
const eventMasterHash='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
const rankingMasterHash='fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b';
const loginBonusMasterHash='f5106f7d342d02aab69df95cc8afcf83a7dff19a14f0f2d069fba4228f4f9054';
const rewardContentMasterHash='16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';
const itemMasterHash='8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9';
const assaultTeamPoster={path:'crystal/140111_crystal_top.png',key:'140111_crystal_top.png',
 sha:'9efc95f711e8cceabc03bf7aa49e7c8bc8eb01eed39eb7dc0df8893ce20ad135',bytes:285244};
const eventField=eventID=>eventID===null?{}:{event_id:eventID};
const shopCrystalsByAnchor=new Map(shopCrystalCampaigns.map(campaign=>[campaign.anchor,campaign]));
const requireEvent=(build,eventID)=>need(build<firstEventScoutBuild?eventID===null:validScoutEvent(eventID),'Invalid Scout event');
const previewItemPacks = new Map([
 [905601,{scheduled:'more-deban-2020-character-crystal-scout-905601',scout:'preview-61106-april-crystal-scout',event:'preview-61106-april'}],
 [906301,{scheduled:'more-deban-2021-character-crystal-scout-906301',scout:'preview-61106-lesson-crystal-scout',event:'preview-61106-lesson'}],
 [423901,{scheduled:'august-2021-character-crystal-scout-423901',scout:'preview-61106-august-character-crystal',event:'preview-61106-august-event',revision:61113}],
]);
const itemScoutPack=(rule,build,eventID)=>{
 if(build<(rule.minBuild??0))return null;
 if(rule.packID===assaultTeamRecordCrystal.packID&&eventID!==null)
  return eventID===assaultTeamRecordCrystal.anchor&&build>=assaultTeamRecordCrystal.firstBuild?rule.packID:null;
 return rule.eventPacks?rule.eventPacks[eventID]:rule.packID;
};

function duplicateReplacement(row,itemScout){
 if(!itemScout||row.rarity<5)return duplicate(row);
 if(row.rarity===5)return {id:2003,amount:100};
 need(row.rarity===6&&Number.isInteger(row.attribute)&&row.attribute>=1&&row.attribute<=7,
  'No duplicate reward for this character element');
 return {id:2500+row.attribute,amount:100};
}

export async function activePack(tx,build,id,eventID){
 const packID=id==='countdown-ticket-scout-2'&&eventID===410401?
  'countdown-ticket-scout-2-event-410401':id;
 const [pack]=await tx`select revision,starts_at,ends_at,original_content_id,dependencies from saomd.ios_content_packs
 where (id,revision)=(${packID},(select max(revision) from saomd.ios_content_packs where id=${packID}))
  and kind='scout' and status='published' and enabled and dependencies_verified
  and ${build} between min_client_build and max_client_build
  and starts_at<=statement_timestamp() and ends_at>statement_timestamp() for share`;
 if(!pack||eventID===null)return pack??null;
 if(pack.original_content_id!==eventID||!pack.dependencies?.length)return null;

 // Only the Scout pack's designated event can authorize a draw. A withdrawn
 // revision cannot fall back to an older schedule.
 const events=await tx`select e.id,greatest(e.starts_at,${pack.starts_at}::timestamptz) as starts_at,
  least(e.ends_at,${pack.ends_at}::timestamptz) as ends_at
  from saomd.ios_content_packs e
  join saomd.master_records m on m.source_name='event' and m.collection='items' and m.record_key=${String(eventID)}
  join saomd.asset_sources a on a.name=m.source_name and a.source_sha256=${eventMasterHash}
  where e.id=any(${pack.dependencies}::text[]) and e.original_content_id=${eventID}
   and e.revision=(select max(revision) from saomd.ios_content_packs where id=e.id)
   and (e.kind='event' and e.source_sha256=${eventMasterHash}
    or e.kind='ranking' and e.source_sha256=${rankingMasterHash})
   and e.status='published' and e.enabled and e.dependencies_verified
   and ${build} between e.min_client_build and e.max_client_build
   and greatest(e.starts_at,${pack.starts_at}::timestamptz)<=statement_timestamp()
   and least(e.ends_at,${pack.ends_at}::timestamptz)>statement_timestamp()
   and exists (select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(e.id,e.revision))
  for share of e`;
 if(events.length!==1)return null;
 return {...pack,starts_at:events[0].starts_at,ends_at:events[0].ends_at};
}
async function activeAssaultTeamPack(tx,player,build){
 const {anchor,lastBonus,packID,previewPackID}=assaultTeamRecordCrystal;
 const {path,key,sha,bytes}=assaultTeamPoster;
 const [pack]=await tx`with bonuses as (
  select campaign_id,starts_at,ends_at from saomd.login_bonus_campaign_schedule
  where campaign_id between ${anchor} and ${lastBonus} and enabled for share
 ), original_days as (
  select d.id,case when d.id in (142,148) then 9106383 else 9106382 end as reward_group
  from generate_series(${anchor}::integer,${lastBonus}::integer) d(id)
 ), archive as (
  select d.id from original_days d
  join saomd.master_records m on m.source_name='daily_bonus_campaign' and m.collection='daily_bonus_campaigns'
   and m.payload @> jsonb_build_object('daily_bonus_campaign_id',d.id,'campaign_name','Special Login Bonus','f001',2)
   and m.payload#>>'{campaign_details,0,f000}'=(d.id*1000+1)::text
   and m.payload#>>'{campaign_details,0,f001}'='1' and m.payload#>>'{campaign_details,0,f002}'='1'
   and m.payload#>>'{campaign_details,0,f003,0,f001}'='1'
   and m.payload#>>'{campaign_details,0,f003,0,reward_group_id}'=d.reward_group::text
   and jsonb_array_length(m.payload->'campaign_details')=1
   and jsonb_array_length(m.payload#>'{campaign_details,0,f003}')=1
  join saomd.asset_sources cm on cm.name=m.source_name and cm.source_sha256=${loginBonusMasterHash}
  join saomd.master_records r on r.source_name='reward_content' and r.collection='items'
   and r.payload->>'group_id'=d.reward_group::text
   and r.payload->'contents' @> '[{"reward_type":1,"reward_id":30006,"amount":1}]'::jsonb
   and jsonb_array_length(r.payload->'contents')=2
   and r.payload->'contents' @> (case when d.reward_group=9106383 then '[{"reward_type":3,"reward_id":0,"amount":25}]'
    else '[{"reward_type":1,"reward_id":13002,"amount":100}]' end)::jsonb
  join saomd.asset_sources cr on cr.name=r.source_name and cr.source_sha256=${rewardContentMasterHash}
 )
 select p.revision,p.starts_at,p.ends_at from saomd.ios_content_packs p
 where p.id in (${packID},${previewPackID}) and p.original_content_id=${anchor}
  and p.revision=(select max(revision) from saomd.ios_content_packs where id=p.id)
  and p.kind='scout' and p.source_sha256=${loginBonusMasterHash} and cardinality(p.dependencies)=0
  and p.status='published' and p.enabled and p.dependencies_verified
  and ${build} between p.min_client_build and p.max_client_build
  and p.starts_at<=statement_timestamp() and p.ends_at>statement_timestamp()
  and (select count(*)=${lastBonus-anchor+1} and count(distinct id)=${lastBonus-anchor+1} from archive)
  and exists(select 1 from saomd.master_records i join saomd.asset_sources a on a.name=i.source_name
   where i.source_name='item' and i.collection='items' and a.source_sha256=${itemMasterHash}
    and i.payload @> '{"master_item_id":30006,"item_type":26,"name":"Assault Team Record Crystal"}'::jsonb)
  and exists(select 1 from saomd.ios_content_pack_files f
   where (f.pack_id,f.revision)=(p.id,p.revision) and (f.logical_path,f.sha256,f.byte_size)=(${'en/images/lottery/'+path},${sha},${bytes}))
  and exists(select 1 from saomd.scout_archive_urls a where (a.archive_path,a.sha256,a.byte_size)=(${path},${sha},${bytes}))
  and not exists(select 1 from saomd.scout_archive_urls a where regexp_replace(a.archive_path,'^.*/','')=${key}
   and (a.sha256,a.byte_size) is distinct from (${sha},${bytes}))
  and not exists(select 1 from saomd.content_assets a where a.path=${'banner-preview/'+key}
   and a.active and a.mime_type='image/png' and a.data is not null and (a.sha256,a.size_bytes) is distinct from (${sha},${bytes}))
  and (p.id=${previewPackID} and exists(select 1 from saomd.ios_preview_audience pa
    where pa.pack_id=p.id and pa.player_id=${player} for share of pa)
   or p.id=${packID} and exists(select 1 from bonuses b
    where b.campaign_id=${anchor} and (b.starts_at at time zone 'UTC')::time=time '15:00'
     and p.starts_at<b.starts_at+${lastBonus-anchor+1}*interval '24 hours'
     and p.ends_at>=b.starts_at+${lastBonus-anchor+1}*interval '24 hours'
     and (select count(*) from bonuses s where s.starts_at=b.starts_at+(s.campaign_id-${anchor})*interval '24 hours'
      and s.ends_at=s.starts_at+interval '24 hours')=${lastBonus-anchor+1}))
 order by (p.id=${packID}) desc limit 1 for share of p`;
 return pack??null;
}
async function activeItemPack(tx,player,build,id,eventID){
 if(id===assaultTeamRecordCrystal.packID&&eventID===assaultTeamRecordCrystal.anchor)
  return activeAssaultTeamPack(tx,player,build);
 if(shopCrystalsByAnchor.has(eventID))
  return readShopCrystalPack(tx,build,id,eventID,shopCrystalsByAnchor.get(eventID));
 const published=await activePack(tx,build,id,eventID)??await readDreamingCityRedemption(tx,build,id,eventID);
 const preview=previewItemPacks.get(eventID);
 if(published||!preview||build<(preview.revision??61106)||id!==preview.scheduled)return published;
 const [pack]=await tx`select p.revision,greatest(p.starts_at,e.starts_at) as starts_at,
  least(p.ends_at,e.ends_at) as ends_at
 from saomd.ios_content_packs p
 join saomd.ios_content_packs e on e.id=${preview.event} and e.id=any(p.dependencies)
 join saomd.ios_preview_audience pa on pa.pack_id=p.id and pa.player_id=${player}
 join saomd.ios_preview_audience ea on ea.pack_id=e.id and ea.player_id=pa.player_id
 where p.id=${preview.scout} and p.revision=${preview.revision??61106}
  and p.original_content_id=${eventID} and e.original_content_id=p.original_content_id
  and p.revision=(select max(revision) from saomd.ios_content_packs where id=p.id)
  and e.revision=(select max(revision) from saomd.ios_content_packs where id=e.id)
  and p.kind='scout' and e.kind='scout'
  and p.source_sha256=${eventMasterHash} and e.source_sha256=${eventMasterHash}
  and p.status='published' and e.status='published' and p.enabled and e.enabled
  and p.dependencies_verified and e.dependencies_verified
  and ${build} between p.min_client_build and p.max_client_build
  and ${build} between e.min_client_build and e.max_client_build
  and greatest(p.starts_at,e.starts_at)<=statement_timestamp()
  and least(p.ends_at,e.ends_at)>statement_timestamp()
  and exists (select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(p.id,p.revision))
  and exists (select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(e.id,e.revision))
 for share of p,e`;
 return pack??null;
}
async function scoutPool(tx,rule){
 const ids=rule.pool.map(row=>row.id);
 const characters=await tx`select id,name,rarity,attribute from saomd.characters where id=any(${ids}::bigint[])`;
 const catalog=new Map(characters.map(row=>[row.id,row]));
 need(rule.pool.every(row=>catalog.get(row.id)?.rarity===row.rarity),'Scout pool unavailable');
 return rule.pool.map(row=>({...catalog.get(row.id),weight:row.weight}));
}
export async function itemBalance(tx,player,currency){
 const [row]=await tx`select amount from saomd.item_inventory where player_id=${player} and item_id=${currency}`;
 return row?.amount??0;
}
export async function reservedBanner(tx,banner){
 const [row]=await tx`select id from saomd.banners where id=${banner} and not active and not registered_live_draw_enabled for share`;
 return row;
}
export async function itemScoutEnabled(tx,player){
 const [gate]=await tx`select enabled from saomd.registered_scout_rollout where player_id=${player} for share`;
 return gate?.enabled===true;
}
async function itemScoutLimitReached(tx,player,rule){
 if(!rule.limit)return false;
 const [result]=await tx`select exists(select 1 from saomd.draws d
  where (d.player_id,d.banner_id)=(${player},${rule.banner}) offset ${rule.limit-1}) as exhausted`;
 return result.exhausted;
}
export async function readLegacyMedalReceipt(sql,player,requestKey){
 if(typeof requestKey!=='string'||!medalRequestKey.test(requestKey))return null;
 const [row]=await sql`select response from saomd.draws where player_id=${player} and request_key=${requestKey}`;
 const receipt=row?.response;
 return receipt?.scope===scope&&receipt.player_id===player&&receipt.event_id==null?receipt:null;
}
export async function readMedalScouts(sql,player,build,eventID=null){
 requireEvent(build,eventID);
 return sql.begin(async tx=>{
  const pack=await activePack(tx,build,packID,eventID);
  const banners=[];
  if(pack)for(const rule of rules)banners.push({id:rule.id,tier:rule.tier,
   name:`Sword Dance • ${rule.tier[0].toUpperCase()+rule.tier.slice(1)}`,
   medal_id:rule.medal,medal_balance:await itemBalance(tx,player,rule.medal),cost,artwork:rule.artwork,
   revision:pack.revision,ruleset,...(eventID===null?{}:{starts_at:pack.starts_at}),
   expires_at:pack.ends_at,approximate_odds:true,pool:await scoutPool(tx,rule)});
  return {scope,player_id:player,...eventField(eventID),banners};
 });
}
async function readItemScoutBanners(tx,player,build,eventID,candidates){
 const banners=[],packs=new Map();
 for(const rule of candidates){
  const packID=itemScoutPack(rule,build,eventID);
  if(!packID)continue;
  if(!packs.has(packID))packs.set(packID,await activeItemPack(tx,player,build,packID,eventID));
  const pack=packs.get(packID);
  if(!pack||!await reservedBanner(tx,rule.banner)||await itemScoutLimitReached(tx,player,rule))continue;
  try{
   banners.push({id:rule.id,name:rule.name,item_id:rule.currency,item_balance:await itemBalance(tx,player,rule.currency),
    cost:rule.cost,revision:pack.revision,starts_at:pack.starts_at,expires_at:pack.ends_at,
    ...(rule.currencyName?{currency_name:rule.currencyName}:{}),
    ...(rule.currencyKind?{currency_kind:rule.currencyKind}:{}),
    ...(rule.drawMode?{draw_mode:rule.drawMode}:{}),
    ...(rule.featuredCharacterIDs?{featured_character_ids:rule.featuredCharacterIDs}:{}),
    ...(rule.artwork?{artwork:rule.artwork}:{}),
    approximate_odds:rule.approximateOdds,pool:await scoutPool(tx,rule)});
  }catch(error){if(!(error instanceof MedalScoutError))throw error;}
 }
 return banners;
}

export async function readItemScouts(sql,player,build,eventID=null){
 requireEvent(build,eventID);
 return sql.begin(async tx=>{
  const banners=await itemScoutEnabled(tx,player)?await readItemScoutBanners(tx,player,build,eventID,itemScoutRules):[];
  return {scope:itemScoutScope,player_id:player,...eventField(eventID),banners};
 });
}

export async function readCharacterRecordCrystals(sql,player,build){
 return sql.begin(async tx=>{
  const response={version:1,build,scope:recordCrystalCatalogScope,player_id:player,catalogs:[]};
  if(!await itemScoutEnabled(tx,player))return response;

  const {anchor,packID,name}=assaultTeamRecordCrystal;
  const candidatesByEvent=new Map();
  for(const rule of characterRecordCrystalRules){
   const eventIDs=rule.eventPacks?Object.keys(rule.eventPacks).map(Number):rule.packID===packID?[anchor]:[];
   for(const eventID of eventIDs.filter(validScoutEvent)){
    if(!itemScoutPack(rule,build,eventID))continue;
    if(!candidatesByEvent.has(eventID))candidatesByEvent.set(eventID,[]);
    candidatesByEvent.get(eventID).push(rule);
   }
  }

  const eventIDs=[...candidatesByEvent.keys()].sort((a,b)=>a-b);
  if(!eventIDs.length)return response;
  const events=await tx`select m.record_key,m.payload->>'name' as title from saomd.master_records m
   join saomd.asset_sources a on a.name=m.source_name and a.source_sha256=${eventMasterHash}
    where m.source_name='event' and m.collection='items' and m.record_key=any(${eventIDs.filter(id=>id!==anchor&&!shopCrystalsByAnchor.has(id)).map(String)}::text[])`;
  const titles=new Map(events.map(event=>[Number(event.record_key),event.title]));
  titles.set(anchor,name);
  for(const campaign of shopCrystalCampaigns)titles.set(campaign.anchor,campaign.name+' Scout');
  for(const eventID of eventIDs){
   const title=titles.get(eventID);
   if(!title)continue;
   const banners=await readItemScoutBanners(tx,player,build,eventID,candidatesByEvent.get(eventID));
   if(banners.length)response.catalogs.push({event_id:eventID,title,banners});
  }
  return response;
 });
}
export async function drawMedalScout(sql,player,build,request,ticket=randomTicket,eventID=null){
 requireEvent(build,eventID);
 const rule=rules.find(r=>r.id===request.banner_id);
 need(rule,'Unknown Medal Scout');
 return drawWithItems(sql,player,build,request,{...rule,currency:rule.medal,cost,packID},false,ticket,eventID);
}
export async function drawItemScout(sql,player,build,request,ticket=randomTicket,eventID=null){
 requireEvent(build,eventID);
 const rule=itemScoutRules.find(r=>r.id===request.banner_id);
 need(rule,'Unknown item Scout');
 return drawWithItems(sql,player,build,request,rule,true,ticket,eventID);
}
async function drawWithItems(sql,player,build,{revision,request_key,...request},rule,itemScout,ticket,eventID){
 const drawScope=itemScout?itemScoutScope:scope;
 const expectedBalance=itemScout?request.expected_items:request.expected_medals;
 const beforeKey=itemScout?'items_before':'medals_before';
 const afterKey=itemScout?'items_after':'medals_after';
 const currencyKey=itemScout?'item_id':'medal_id';
 return sql.begin(async tx=>{
  const [owner]=await tx`select diamonds from saomd.players where id=${player} and player_code is not null for update`;
  need(owner,'Registered account required');
  const [old]=await tx`select banner_id,response from saomd.draws where player_id=${player} and request_key=${request_key}`;
  if(old){
   need(old.banner_id===rule.banner&&old.response.scope===drawScope&&
    (old.response.event_id??null)===eventID&&
    old.response.revision===revision&&old.response[beforeKey]===expectedBalance,'Scout request key already used');
   return old.response;
  }
  if(itemScout)need(await itemScoutEnabled(tx,player),'Item Scout is disabled for this player');
  const currentPack=itemScout?itemScoutPack(rule,build,eventID):rule.packID;
  const pack=currentPack?(itemScout?await activeItemPack(tx,player,build,currentPack,eventID):
   await activePack(tx,build,currentPack,eventID)):null;
  need(pack?.revision===revision,'Scout has rotated');
  need(await reservedBanner(tx,rule.banner),'Scout is unavailable');
  need(!await itemScoutLimitReached(tx,player,rule),'Scout redemption limit reached');
  const pool=await scoutPool(tx,rule);
  need(Number.isSafeInteger(expectedBalance)&&expectedBalance>=rule.cost,'Insufficient Scout items');
  const [debit]=await tx`update saomd.item_inventory set amount=amount-${rule.cost},updated_at=now()
   where player_id=${player} and item_id=${rule.currency} and amount=${expectedBalance} returning amount`;
  need(debit,'Scout item balance changed');
  const selected=pickMedalUnit(pool,ticket());
  const [owned]=await tx`insert into saomd.inventory(player_id,character_id,copies) values(${player},${selected.id},1)
   on conflict(player_id,character_id) do update set copies=saomd.inventory.copies+1 returning copies`;
  const replacement=owned.copies>1?duplicateReplacement(selected,itemScout):null;
  if(replacement)await tx`insert into saomd.item_inventory(player_id,item_id,amount) values(${player},${replacement.id},${replacement.amount})
   on conflict(player_id,item_id) do update set amount=saomd.item_inventory.amount+excluded.amount,updated_at=now()`;
  const draw_id=crypto.randomUUID();
  const result={scope:drawScope,player_id:player,draw_id,banner_id:rule.id,revision,cost:rule.cost,[currencyKey]:rule.currency,
   ...eventField(eventID),
   [beforeKey]:expectedBalance,[afterKey]:debit.amount,diamonds:owner.diamonds,
   result:{character_id:selected.id,name:selected.name,rarity:selected.rarity,copies:owned.copies,is_new:owned.copies===1,
    replace_item_id:replacement?.id??0,replace_item_amount:replacement?.amount??0}};
  await tx`insert into saomd.draws(id,player_id,request_key,banner_id,pull_count,cost,response)
   values(${draw_id},${player},${request_key},${rule.banner},1,0,${tx.json(result)})`;
  return result;
 });
}
