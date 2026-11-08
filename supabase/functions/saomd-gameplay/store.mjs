import {rainbowEssenceOffer} from './exchange.mjs';
import packed from './original-runtime.json' with {type:'json'};
import {need,same,resolveDefeated,gameplayItemBaseline} from './contract.mjs';
import {earnedExtraQuestBonuses} from './quest-bonuses.mjs';
need(packed.encoding==='gzip-base64'&&packed.uncompressed_bytes>0&&packed.uncompressed_bytes<4194304,'Invalid runtime master container');
const stream=new Blob([Uint8Array.from(atob(packed.data),c=>c.charCodeAt(0))]).stream().pipeThrough(new DecompressionStream('gzip'));
const raw=new Uint8Array(await new Response(stream).arrayBuffer());need(raw.length===packed.uncompressed_bytes,'Runtime master length changed');
const digest=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',raw))).map(n=>n.toString(16).padStart(2,'0')).join('');
need(digest===packed.uncompressed_sha256,'Runtime master digest changed');const original=JSON.parse(new TextDecoder().decode(raw));
export const SOURCES={quest_level:'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc',
 character_slot_skill:'2b7c529071a8428517b86ddafa34086b6f49dc5c837b32850ec3ca877f8594dc',
 slot_skill:'e9c9eb30607d4d0762aa248cfa65b1c8993653fa66be38d1e00b728a425a2b39',
 character:'9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf',
 item:'8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9',
 equipment:'749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb',
 drop:'9a6f743c91f080b26ac4e73ea797d87029391a8b6cf50a6893495eff9cdb88de',
 reward_content:'16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf',
 equipment_strengthen_price:'f69c111550cac44b62414ab9d4e620098be0b17c4cac95912f48bebbf8524381',
 equipment_evolve_price:'ff62f449356b64e5040677773df3158934bba62df88db52fa792e9f98da788df',
 equipment_strengthen_item:'cecf5d1cdcff8aa6aae2cfc66620a175d8a8dae2aa581f97101f00d6987a3d89',
 ability_board_node:'4b67a9c93a77d809c753bf660dba890ba72ccc8de5057f756ea40a4b048d934c',
 ability_board_normal_node:'ae8ccf2074eaf870653bf89ff63837b937a7ce3368e6447bd543d1edb0eb89dd',
 ability_board_necessary_item:'5afc762ae4c6f705d9e3d0c7eb5f713692825805fd87184e4df296ae8964744c'};
need(original.source_sha256.stage==='afa80380e46061d10eb3c3fcad5ae46fe407ba582fd6b416fb7e773e43fcd22d'&&
 original.source_sha256.character_level==='2d4d9192003bb3e5fe17fd699bc3683d8378ed463d853bd8e147af1c02301d4a','Wrong runtime master slice');
const stages=new Map(original.stages.map(q=>[q.quest_id,q.stages]));
async function masters(tx,source,ids){
 const keys=[...new Set(ids)].map(String);if(!keys.length)return new Map();need(SOURCES[source],'Unpinned original master');
 const field={quest_level:'quest_id',slot_skill:'slot_skill_id',item:'master_item_id',reward_content:'group_id',equipment_strengthen_item:'item_group_id',equipment_strengthen_price:'rarity',equipment_evolve_price:'rarity',ability_board_node:'ability_board_id',ability_board_normal_node:'character_id',ability_board_necessary_item:'node_id'}[source]??'id';
 // Several original tables have no generic record_key in the old importer.
 // Use their verified schema identity, not a null key or an arbitrary row.
 const rows=await tx`select m.payload->>${field} as key,m.payload,s.source_sha256 from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
  where m.source_name=${source} and m.payload->>${field}=any(${keys})`;
 need(rows.every(r=>r.source_sha256===SOURCES[source])&&new Set(rows.map(r=>r.key)).size===rows.length,'Original master source changed');
 return new Map(rows.map(r=>[Number(r.key),r.payload]));
}
export async function rainbowEssenceState(sql,player){
 const [row]=await sql`
  with calendar as (select date_trunc('month', now() at time zone 'Asia/Singapore') as month_start)
  select exists(
   select 1 from saomd.gameplay_receipts where player_id=${player}
    and operation='exchange' and receipt->>'scope'='registered-gameplay-reply'
    and receipt->'request'->'selection'->>'offer_id'='12050'
    and created_at >= (calendar.month_start at time zone 'Asia/Singapore')
  )::integer as used_count,
  extract(epoch from ((calendar.month_start + interval '1 month') at time zone 'Asia/Singapore'))::bigint as end_time
  from calendar`;
 return {used_count:row.used_count,end_time:row.end_time};
}
export function gameplayStore(sql){return {transaction:callback=>sql.begin(async tx=>{
 await tx`set local statement_timeout='10s'`;
 return callback({
  lockPlayer:async player=>{const r=(await tx`select p.id,p.player_code,p.diamonds,i.native_user_id::text as native_owner from saomd.players p
   join saomd.multiplayer_identities i on i.player_id=p.id where p.id=${player} for update of p`)[0];
   return r?{registered:!!r.player_code,native_owner:r.native_owner,diamonds:Number(r.diamonds)}:null;},
  receipt:async(player,key)=>{const r=(await tx`select receipt,acknowledged_at from saomd.gameplay_receipts where player_id=${player} and request_key=${key}`)[0];return r?{...r.receipt,acknowledged:!!r.acknowledged_at}:null;},
  pending:async player=>(await tx`select 1 from saomd.gameplay_receipts where player_id=${player} and acknowledged_at is null limit 1`).length>0,
  verifyAndSeed:async(player,before,owner,operation)=>{
   need(owner.diamonds===before.diamond||(operation==='quest'&&owner.diamonds>=before.diamond),'Diamond balance changed');
   need(!(await tx`select 1 from saomd.weapon_scout_draws where player_id=${player} and acknowledged_at is null limit 1`).length,'Weapon Scout delivery pending');
   const wallet=(await tx`select gold from saomd.gameplay_wallets where player_id=${player}`)[0];
   if(wallet)need(Number(wallet.gold)===before.gold,'Col balance changed');
   else await tx`insert into saomd.gameplay_wallets(player_id,gold,legacy_witness) values(${player},${before.gold},${tx.json(before)})`;
   const inventory=await tx`select i.character_id,i.level,g.exp from saomd.inventory i left join saomd.character_growth g on g.player_id=i.player_id and g.character_id=i.character_id where i.player_id=${player}`;
   need(inventory.length===before.characters.length&&inventory.every(r=>before.characters.some(c=>c.master_character_id===Number(r.character_id)&&c.level===Number(r.level)&&(r.exp===null||c.exp===Number(r.exp)))),'Owned character progress changed');
   const items=await tx`select item_id,amount from saomd.item_inventory where player_id=${player} and amount>0 order by item_id`;
   const startingItems=gameplayItemBaseline(before.items,items.map(r=>({master_item_id:Number(r.item_id),amount:Number(r.amount)})),!!wallet,operation);
   const gear=await tx`select native_id,master_equipment_id,level from saomd.weapon_scout_inventory where player_id=${player} and retired_at is null`;
   need(gear.every(r=>before.equipment.some(e=>e.id===r.native_id&&e.master_equipment_id===Number(r.master_equipment_id)&&e.level===r.level)),'Owned equipment changed');
   const itemMasters=await masters(tx,'item',startingItems.map(r=>r.master_item_id));need(itemMasters.size===startingItems.length,'Unknown saved material');
   const gearMasters=await masters(tx,'equipment',before.equipment.map(r=>r.master_equipment_id));need(before.equipment.every(r=>gearMasters.has(r.master_equipment_id)),'Unknown legacy equipment');
   // Import only a native legacy object's first observation. Retired IDs never
   // become owned again, and the old Scout allocator still sees their maximum.
   const retired=await tx`select native_id from saomd.weapon_scout_inventory where player_id=${player} and retired_at is not null`;
   need(retired.every(r=>!before.equipment.some(e=>e.id===r.native_id)),'Retired equipment cannot be reimported');
   if(before.attributes){const saved=await tx`select character_id,state from saomd.character_abilities where player_id=${player}`;
    for(const row of saved){const character=before.characters.find(c=>c.master_character_id===Number(row.character_id)),value=before.attributes.find(a=>a.id===character?.id);
     need(value&&same(value.active,row.state.active)&&same(value.passive,row.state.passive)&&same(value.values,row.state.values),'Native ability state changed');}}
   return startingItems;
  },
  verifyExchangeFunds:async(player,offer)=>{
   if(offer.id===rainbowEssenceOffer.id){
    const state=await rainbowEssenceState(tx,player);
    need(state.used_count===0,'Rainbow Essence already exchanged this month');
   }
   const rows=await tx`select item_id,amount from saomd.item_inventory where player_id=${player} and item_id in (${offer.cost.id},${offer.reward.id})`;
   const balance=id=>Number(rows.find(r=>Number(r.item_id)===id)?.amount??0);
   need(balance(offer.cost.id)>=offer.cost.amount,'Not enough server-saved Stardust (Medium)');
   const itemMasters=await masters(tx,'item',[offer.cost.id,offer.reward.id]);
   need(itemMasters.get(offer.cost.id)?.name===offer.cost.name&&itemMasters.get(offer.reward.id)?.name===offer.reward.name,'Original exchange items unavailable');
  },
  completedRun:async(player,key)=>{const r=(await tx`select r.quest_id,r.difficulty,r.receipt,r.drop_seed,q.world_id from saomd.quest_rank_runs r
   join saomd.quests q on q.id=r.quest_id where r.player_id=${player} and r.run_id=${key} and r.completed_at is not null`)[0];
   if(!r?.receipt)return null;need(r.receipt.player_id===player&&r.receipt.run_id===key&&r.receipt.identity.quest_id===Number(r.quest_id)&&r.receipt.identity.difficulty===Number(r.difficulty),'Rank completion proof changed');
   return {player_id:player,run_id:key,quest:Number(r.quest_id),difficulty:Number(r.difficulty),world_id:Number(r.world_id),
    outcome:r.receipt.identity.outcome,duration_ms:r.receipt.identity.duration_ms,drop_seed:r.drop_seed};},
  questMasters:async(run,request)=>{
   const q=(await masters(tx,'quest_level',[run.quest])).get(run.quest),levels=q?.levels.filter(r=>r.difficulty===run.difficulty&&r.quest_id===run.quest);
   need(levels?.length&&levels.every(r=>r.clear_character_exp===levels[0].clear_character_exp&&r.clear_gold===levels[0].clear_gold),'Original quest reward ambiguous');
   const stage=stages.get(run.quest)??[];
   const dropIds=[];for(const kill of resolveDefeated(request.selection.defeated,stage,run.difficulty).defeated){const s=stage.find(r=>r.id===kill.stage_id),enemy=s.f009.find(r=>r.difficulty===run.difficulty&&r.local_enemy_id===kill.enemy_id);if(enemy.drop_id)dropIds.push(enemy.drop_id);}
   const drops=await masters(tx,'drop',dropIds),groups=[];for(const d of drops.values())for(const b of d.contents)for(const r of b.f001)if(r.drop_rate>0)groups.push(r.reward_group_id);
   // The player lock serializes different runs of the same difficulty.
   const paid=run.world_id===9001&&run.outcome==='success'?await tx`select distinct (bonus->>'slot')::integer as slot
    from saomd.quest_rank_runs r join saomd.gameplay_receipts g on g.player_id=r.player_id and g.request_key=r.run_id
    cross join lateral jsonb_array_elements(g.receipt#>'{awards,quest_bonuses}') bonus
    where r.player_id=${run.player_id} and r.quest_id=${run.quest} and r.difficulty=${run.difficulty} and g.operation='quest'`:[];
   const bonuses=earnedExtraQuestBonuses(run,levels[0],request.selection.objective_evidence,new Set(paid.map(r=>r.slot)));
   const rewards=await masters(tx,'reward_content',[...groups,...bonuses.map(r=>r.reward_group_id)]),items=[],equipment=[];
   for(const g of rewards.values())for(const c of g.contents){if(c.reward_type===1)items.push(c.reward_id);if(c.reward_type===2)equipment.push(c.reward_id);}
   const questBonuses=bonuses.flatMap(b=>{
    const contents=rewards.get(b.reward_group_id)?.contents;
    return contents?.length?[{...b,contents:contents.map(c=>({content_id:c.content_id,type:c.reward_type,id:c.reward_id,amount:c.amount}))}]:[];
   });
   const maximum=Number((await tx`select coalesce(max(native_id),0) as n from saomd.weapon_scout_inventory where player_id=${run.player_id}`)[0].n);
   return {quest:levels[0],stages:stage,levels:original.levels,characterCaps:original.characterCaps,
    characters:await masters(tx,'character',request.before.characters.filter(r=>request.selection.party.includes(r.id)).map(r=>r.master_character_id)),
    drops,rewards,questBonuses,items:await masters(tx,'item',items),equipment:await masters(tx,'equipment',equipment),maxEquipmentId:maximum};
  },
  strengthenMasters:async request=>{const gear=request.before.equipment.find(r=>r.id===request.selection.equipment_id);need(gear,'Owned equipment required');
   const equipment=(await masters(tx,'equipment',[gear.master_equipment_id])).get(gear.master_equipment_id);need(equipment,'Original equipment missing');
   return {equipment,prices:(await masters(tx,'equipment_strengthen_price',[equipment.rarity])).get(equipment.rarity),
    materials:(await masters(tx,'equipment_strengthen_item',[equipment.strengthen_item_group_id])).get(equipment.strengthen_item_group_id),maxLevel:original.equipmentCaps.find(r=>r.rarity===equipment.rarity)?.max_level};},
  // Test69 uses the same request shape for both native upgrade routes. Require
  // server-owned early progress and the exact tutorial upgrade, once per owner.
  tutorialStrengthenEligible:async(player,equipmentId)=>(await tx`select
   exists(select 1 from saomd.registered_starter_grants where player_id=${player})
   and exists(select 1 from saomd.tutorial_scout_claims where player_id=${player})
   and exists(select 1 from saomd.story_quest_clears where player_id=${player} and quest_id=1001001 and clear_kind='battle')
   and exists(select 1 from saomd.weapon_scout_inventory where player_id=${player} and native_id=${equipmentId}
    and master_equipment_id=1100021 and level=1 and retired_at is null)
   and not exists(select 1 from saomd.gameplay_receipts where player_id=${player} and operation='strengthen'
    and receipt#>>'{awards,tutorial_upgrade}'='true') as eligible`)[0].eligible,
  saleMasters:request=>masters(tx,'equipment',request.before.equipment
   .filter(r=>request.selection.equipment_ids.includes(r.id)).map(r=>r.master_equipment_id)),
  evolutionMasters:async request=>{
   const {equipment_id,material_item}=request.selection,gear=request.before.equipment.find(row=>row.id===equipment_id);need(gear,'Owned equipment required');
   const equipment=(await masters(tx,'equipment',[gear.master_equipment_id])).get(gear.master_equipment_id);need(equipment,'Original equipment missing');
   return {equipment,target:(await masters(tx,'equipment',[equipment.evolution_master_equipment_id])).get(equipment.evolution_master_equipment_id),
    price:(await masters(tx,'equipment_evolve_price',[equipment.rarity])).get(equipment.rarity),
    maxLevel:original.equipmentCaps.find(row=>row.rarity===equipment.rarity)?.max_level,
    items:await masters(tx,'item',material_item.map(row=>row.master_item_id))};
  },
  potionMasters:async request=>{
   const characters=request.selection.consumption.map(({character_id})=>request.before.characters.find(c=>c.id===character_id).master_character_id);
   const potion=(await masters(tx,'item',[request.selection.item_id])).get(request.selection.item_id);
   return {potion,characters:await masters(tx,'character',characters),levels:original.levels,characterCaps:original.characterCaps};
  },
  skillSlotMasters:async(player,request)=>{
   const slot=request.before.slot_skill;
   const master=request.before.characters.find(c=>c.id===slot.character_id).master_character_id;
   const slots=(await masters(tx,'character_slot_skill',[master])).get(master);
   const skill=(await masters(tx,'slot_skill',[slot.master_slot_skill_id])).get(slot.master_slot_skill_id);
   // Receipts are immutable and serialize with the player lock. Do not seed a
   // paid slot level from a client assertion or alter the ordinary ability board.
   const saved=(await tx`select receipt#>>'{after,slot_skill,level}' as level from saomd.gameplay_receipts where player_id=${player}
    and operation='skill-slot' and receipt#>>'{awards,master_character_id}'=${String(master)} and receipt#>>'{awards,slot}'=${String(slot.slot)}
    order by created_at desc limit 1`)[0];
   return {slots,skill,savedLevel:Number(saved?.level??0)};
  },
  abilityMasters:async(request,player)=>{
   const c=request.before.characters.find(r=>r.id===request.selection.character_id),character=(await masters(tx,'character',[c.master_character_id])).get(c.master_character_id);need(character,'Original character missing');
   const board=(await masters(tx,'ability_board_node',[character.ability_board_id])).get(character.ability_board_id);need(board,'Original ability board missing');
   const values=(await masters(tx,'ability_board_normal_node',[c.master_character_id])).get(c.master_character_id);
   const costs=[...(await masters(tx,'ability_board_necessary_item',board.nodes.map(n=>n.node_id))).values()];
   const state=(await tx`select state from saomd.character_abilities where player_id=${player} and character_id=${c.master_character_id}`)[0]?.state??null;
   return {masters:{character,board,values,costs},state};
  },
  abilityProfile:async(player,master)=>{
   need((await tx`select 1 from saomd.inventory where player_id=${player} and character_id=${master}`).length===1,'Owned character required');
   const character=(await masters(tx,'character',[master])).get(master);need(character,'Original character missing');const board=(await masters(tx,'ability_board_node',[character.ability_board_id])).get(character.ability_board_id);need(board,'Original ability board missing');
   const state=(await tx`select state from saomd.character_abilities where player_id=${player} and character_id=${master}`)[0]?.state;
   const ids=[...new Set([...(state?.nodes??[]),...board.nodes.filter(n=>n.type===0&&n.parent_node_id===0).map(n=>n.node_id)])];need(ids.every(id=>board.nodes.some(n=>n.node_id===id)),'Unknown saved ability node');
   return {released_node_ids:board.nodes.filter(n=>ids.includes(n.node_id)).map(n=>n.local_node_id),skill_slot:[],selected_limit_break_direction:[],growth_nodes:[],last_update_local_node_id:0,required_diamond:{normal_node:[],growth_node:[]}};
  },
  saveState:async(player,receipt,owner)=>{
   const {before,after}=receipt;
   const selection=receipt.request.selection;
   if(receipt.operation==='sell-equipment'||receipt.operation==='evolve-equipment'){
    const ids=receipt.operation==='sell-equipment'?selection.equipment_ids:selection.material_equipment;
    // A sale can retire existing server ownership, never seed a new item
    // from the very same request that claims its Col payout.
    const retired=ids.length?await tx`update saomd.weapon_scout_inventory set retired_at=now()
     where player_id=${player} and native_id=any(${ids}) and retired_at is null returning native_id`:[];
    need(retired.length===ids.length,'Equipment ownership is not saved yet');
   }
   if(receipt.operation==='evolve-equipment'){
    const id=selection.equipment_id,old=before.equipment.find(row=>row.id===id),next=after.equipment.find(row=>row.id===id);
    const updated=await tx`update saomd.weapon_scout_inventory set master_equipment_id=${next.master_equipment_id},level=${next.level}
     where player_id=${player} and native_id=${id} and master_equipment_id=${old.master_equipment_id} and retired_at is null returning native_id`;
    need(updated.length===1,'Base equipment ownership is not saved yet');
   }
   await tx`update saomd.gameplay_wallets set gold=${after.gold},updated_at=now() where player_id=${player}`;
   if(after.diamond!==owner.diamonds){const updated=await tx`update saomd.players set diamonds=${after.diamond} where id=${player} and diamonds=${owner.diamonds} returning id`;need(updated.length===1,'Diamond balance changed');}
   await tx`update saomd.inventory i set level=x.level from jsonb_to_recordset(${tx.json(after.characters)}) as x(master_character_id bigint,level integer) where i.player_id=${player} and i.character_id=x.master_character_id`;
   await tx`insert into saomd.character_growth(player_id,character_id,exp,max_exp)
    select ${player}::uuid,x.master_character_id,x.exp,x.max_exp from jsonb_to_recordset(${tx.json(after.characters)}) as x(master_character_id bigint,exp integer,max_exp integer)
    on conflict(player_id,character_id) do update set exp=excluded.exp,max_exp=excluded.max_exp,updated_at=now()`;
   const item=new Map(before.items.map(r=>[r.master_item_id,0]));for(const r of after.items)item.set(r.master_item_id,r.amount);
   const rows=[...item].map(([item_id,amount])=>({item_id,amount}));
   if(rows.length)await tx`insert into saomd.item_inventory(player_id,item_id,amount)
    select ${player}::uuid,x.item_id,x.amount from jsonb_to_recordset(${tx.json(rows)}) as x(item_id bigint,amount bigint)
    on conflict(player_id,item_id) do update set amount=excluded.amount,updated_at=now()`;
   if(after.equipment.length)await tx`insert into saomd.weapon_scout_inventory(player_id,native_id,master_equipment_id,draw_id,level,favorite,origin)
    select ${player}::uuid,x.id,x.master_equipment_id,null,x.level,x.favorite,case when x.id=any(${before.equipment.map(r=>r.id)}) then 'legacy' else 'quest' end
    from jsonb_to_recordset(${tx.json(after.equipment)}) as x(id integer,master_equipment_id bigint,level integer,favorite boolean)
    on conflict(player_id,native_id) do update set level=excluded.level,favorite=excluded.favorite`;
   if(after.attributes)for(const a of after.attributes){const master=after.characters.find(c=>c.id===a.id).master_character_id;
    const prior=(await tx`select state from saomd.character_abilities where player_id=${player} and character_id=${master}`)[0]?.state;
    const nodes=receipt.operation==='ability'&&receipt.request.selection.character_id===a.id?receipt.awards.nodes:(prior?.nodes??[]);
    const state={active:a.active,passive:a.passive,values:a.values,nodes};
    await tx`insert into saomd.character_abilities(player_id,character_id,state) values(${player},${master},${tx.json(state)}) on conflict(player_id,character_id) do update set state=excluded.state,updated_at=now()`;
   }
  },
  insertReceipt:async(player,receipt)=>{need(same(receipt.request.before,receipt.before),'Receipt witness changed');await tx`insert into saomd.gameplay_receipts(player_id,request_key,operation,receipt) values(${player},${receipt.request_key},${receipt.operation},${tx.json(receipt)})`;},
  insertCancellation:async(player,receipt)=>{await tx`insert into saomd.gameplay_receipts(player_id,request_key,operation,receipt,acknowledged_at) values(${player},${receipt.request_key},${receipt.operation},${tx.json(receipt)},now())`;}
 });
})};}
