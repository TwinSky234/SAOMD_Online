import {cost,duplicate,packID,pickMedalUnit,randomTicket,rules,ruleset} from './sword_dance.mjs';

export const scope='registered-medal-scout';
export class MedalScoutError extends Error {}
const need=(condition,message)=>{if(!condition)throw new MedalScoutError(message);};

async function activePack(tx,build){
 const [pack]=await tx`select revision,ends_at from saomd.ios_content_packs
 where (id,revision)=(${packID},(select max(revision) from saomd.ios_content_packs where id=${packID}))
  and kind='scout' and status='published' and enabled and dependencies_verified
  and ${build} between min_client_build and max_client_build
  and starts_at<=statement_timestamp() and ends_at>statement_timestamp() for share`;
 return pack??null;
}
async function quote(tx,player,rule,pack){
 const ids=rule.pool.map(row=>row.id);
 const characters=await tx`select id,name,rarity,attribute from saomd.characters where id=any(${ids}::bigint[])`;
 const catalog=new Map(characters.map(row=>[row.id,row]));
 need(rule.pool.every(row=>catalog.get(row.id)?.rarity===row.rarity),'Medal Scout pool unavailable');
 const [balance]=await tx`select amount from saomd.item_inventory where player_id=${player} and item_id=${rule.medal}`;
 return {id:rule.id, tier:rule.tier, name:`Sword Dance • ${rule.tier[0].toUpperCase()+rule.tier.slice(1)}`,
  medal_id:rule.medal, medal_balance:balance?.amount??0, cost, artwork:rule.artwork,
  revision:pack.revision, ruleset, expires_at:pack.ends_at, approximate_odds:true,
  pool:rule.pool.map(row=>({...catalog.get(row.id),weight:row.weight}))};
}
export async function readMedalScouts(sql,player,build){
 return sql.begin(async tx=>{
  const pack=await activePack(tx,build);
  const banners=[];
  if(pack)for(const rule of rules)banners.push(await quote(tx,player,rule,pack));
  return {scope,player_id:player,banners};
 });
}
export async function drawMedalScout(sql,player,build,request,ticket=randomTicket){
 const {banner_id,revision,expected_medals,request_key}=request;
 const rule=rules.find(r=>r.id===banner_id);
 need(rule,'Unknown Medal Scout');
 return sql.begin(async tx=>{
  const [owner]=await tx`select diamonds from saomd.players where id=${player} and player_code is not null for update`;
  need(owner,'Registered account required');
  const [old]=await tx`select banner_id,response from saomd.draws where player_id=${player} and request_key=${request_key}`;
  if(old){
   if(old.banner_id!==rule.banner||old.response.scope!==scope||
    old.response.revision!==revision||old.response.medals_before!==expected_medals)throw Error('Medal Scout request key already used');
   return old.response;
  }
  const pack=await activePack(tx,build);
  need(pack?.revision===revision,'Medal Scout has rotated');
  const [reserved]=await tx`select id from saomd.banners where id=${rule.banner} and not active and not registered_live_draw_enabled for share`;
  need(reserved,'Medal Scout is unavailable');
  const options=await quote(tx,player,rule,pack);
  need(options.medal_balance===expected_medals&&expected_medals>=cost,'Medal balance changed or insufficient medals');
  const [debit]=await tx`update saomd.item_inventory set amount=amount-${cost},updated_at=now()
   where player_id=${player} and item_id=${rule.medal} and amount=${expected_medals} returning amount`;
  need(debit,'Medal balance changed');
  const selected=pickMedalUnit(options.pool,ticket());
  const [owned]=await tx`insert into saomd.inventory(player_id,character_id,copies) values(${player},${selected.id},1)
   on conflict(player_id,character_id) do update set copies=saomd.inventory.copies+1 returning copies`;
  const replacement=owned.copies>1?duplicate(selected):null;
  if(replacement)await tx`insert into saomd.item_inventory(player_id,item_id,amount) values(${player},${replacement.id},${replacement.amount})
   on conflict(player_id,item_id) do update set amount=saomd.item_inventory.amount+excluded.amount,updated_at=now()`;
  const draw_id=crypto.randomUUID();
  const result={scope,player_id:player,draw_id,banner_id:rule.id,revision,cost,medal_id:rule.medal,
   medals_before:expected_medals,medals_after:debit.amount,diamonds:owner.diamonds,
   result:{character_id:selected.id,name:selected.name,rarity:selected.rarity,copies:owned.copies,is_new:owned.copies===1,
    replace_item_id:replacement?.id??0,replace_item_amount:replacement?.amount??0}};
  await tx`insert into saomd.draws(id,player_id,request_key,banner_id,pull_count,cost,response)
   values(${draw_id},${player},${request_key},${rule.banner},1,0,${tx.json(result)})`;
  return result;
 });
}
