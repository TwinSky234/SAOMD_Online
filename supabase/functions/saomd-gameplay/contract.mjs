import {characterExperience,equipmentUpgrade,consumeMaterials,questChestPlan,GAMEPLAY_POLICY} from '../_shared/gameplay_economy.mjs';
export const need=(ok,message)=>{if(!ok)throw Error(message);};
export const integer=(n,min=0,max=2147483647)=>Number.isSafeInteger(n)&&n>=min&&n<=max;
export const uuid=s=>typeof s==='string'&&/^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/.test(s);
export const exact=(row,keys)=>row&&typeof row==='object'&&!Array.isArray(row)&&Object.keys(row).sort().join(',')===keys.split(',').sort().join(',');
export const same=(a,b)=>JSON.stringify(canonical(a))===JSON.stringify(canonical(b));
function canonical(value){if(Array.isArray(value))return value.map(canonical);if(value&&typeof value==='object')return Object.fromEntries(Object.keys(value).sort().map(k=>[k,canonical(value[k])]));return value;}
export function validateWitness(input){
 need(exact(input,'native_owner,formation_digest,gold,diamond,capacity,characters,items,equipment,assignments')||exact(input,'native_owner,formation_digest,gold,diamond,capacity,characters,items,equipment,assignments,attributes')||exact(input,'native_owner,formation_digest,gold,diamond,capacity,characters,items,equipment,assignments,slot_skill'),'Invalid gameplay witness');
 need(typeof input.native_owner==='string'&&/^[1-9][0-9]{0,14}$/.test(input.native_owner)&&Number.isSafeInteger(Number(input.native_owner)),'Invalid native owner');
 need(typeof input.formation_digest==='string'&&/^[a-f0-9]{64}$/.test(input.formation_digest)&&integer(input.gold)&&integer(input.diamond)&&integer(input.capacity,1,10000),'Invalid native balance');
 const sorted=(rows,key,bound)=>{need(Array.isArray(rows)&&rows.length<=bound,'Invalid native rows');let prior=0;for(const r of rows){need(r&&integer(r[key],1)&&r[key]>prior,'Duplicate or unordered native identity');prior=r[key];}};
 sorted(input.characters,'id',10000);need(input.characters.length>0,'Owned characters required');const masters=new Set();
 for(const r of input.characters){need(exact(r,'id,master_character_id,level,exp,max_exp,limit_break')&&integer(r.master_character_id,1)&&integer(r.level,1,100)&&integer(r.exp)&&integer(r.max_exp)&&integer(r.limit_break,0,100)&&!masters.has(r.master_character_id),'Invalid character progress');masters.add(r.master_character_id);}
 sorted(input.items,'master_item_id',10000);for(const r of input.items)need(exact(r,'master_item_id,amount')&&integer(r.amount,1),'Invalid material balance');
 sorted(input.equipment,'id',10000);for(const r of input.equipment)need(exact(r,'id,master_equipment_id,level,favorite')&&integer(r.master_equipment_id,1)&&integer(r.level,1,1000)&&typeof r.favorite==='boolean','Invalid equipment');
 sorted(input.assignments,'character_id',10000);need(input.assignments.length===input.characters.length,'Equipment assignments incomplete');
 const gear=new Set(input.equipment.map(r=>r.id)),chars=new Set(input.characters.map(r=>r.id));
 for(const r of input.assignments)need(exact(r,'character_id,equipment')&&chars.has(r.character_id)&&Array.isArray(r.equipment)&&r.equipment.length===3&&r.equipment.every(id=>id===0||gear.has(id)),'Unowned equipment assignment');
 if(input.attributes){sorted(input.attributes,'id',10000);need(input.attributes.length===input.characters.length,'Incomplete native attributes');
  for(const r of input.attributes)need(exact(r,'id,active,passive,values')&&chars.has(r.id)&&Array.isArray(r.active)&&r.active.length===3&&r.active.every(n=>integer(n,0,100))&&
   Array.isArray(r.passive)&&r.passive.length===3&&r.passive.every(n=>integer(n,0,4294967295))&&Array.isArray(r.values)&&r.values.length===10&&r.values.every(n=>integer(n)),'Invalid native attributes');}
 if('slot_skill' in input){const slot=input.slot_skill;need(exact(slot,'character_id,slot,master_slot_skill_id,level,max_level')&&chars.has(slot.character_id)&&integer(slot.slot,1,100)&&
  integer(slot.master_slot_skill_id,1,4294967295)&&integer(slot.max_level,1,100)&&integer(slot.level,0,slot.max_level),'Invalid owned skill slot');}
 return structuredClone(input);
}
export function validateRequest(input){
 need(exact(input,'version,request_key,operation,before,selection')&&input.version===1&&uuid(input.request_key),'Invalid gameplay request');
 const before=validateWitness(input.before),s=input.selection;
 need((input.operation==='skill-slot')===!!before.slot_skill,'Unexpected skill slot witness');
 if(input.operation==='quest'){
  const fields=['run_id','party','defeated'];
  if(s?.native_drops!==undefined)fields.push('native_drops');
  if(s?.objective_evidence!==undefined)fields.push('objective_evidence');
  if(s?.treasure_offer!==undefined)fields.push('treasure_offer');
  if(s?.guild_combat!==undefined)fields.push('guild_combat');
  need(exact(s,fields.join(','))&&s.run_id===input.request_key&&Array.isArray(s.party)&&s.party.length>0&&s.party.length<=3&&new Set(s.party).size===s.party.length&&s.party.every(id=>before.characters.some(r=>r.id===id)),'Invalid deployed party');
  need(Array.isArray(s.defeated)&&s.defeated.length<=10000&&s.defeated.every(r=>exact(r,'stage_id,enemy_id')&&integer(r.stage_id)&&integer(r.enemy_id,1)),'Invalid defeated enemies');
  if(s.native_drops!==undefined)need(Array.isArray(s.native_drops)&&s.native_drops.length<=512&&s.native_drops.every(id=>integer(id,1)),'Invalid native drop evidence');
  if(s.treasure_offer!==undefined)need(s.treasure_offer===true,'Invalid treasure offer marker');
  if(s.guild_combat!==undefined){
   const e=s.guild_combat;
   need((exact(e,'parries,combo')||exact(e,'parries,combo,coop_session')&&uuid(e.coop_session))&&
    integer(e.parries,0,100000)&&integer(e.combo,0,100000),'Invalid Guild combat evidence');
  }
  if(s.objective_evidence!==undefined){
   const e=s.objective_evidence;
   need(exact(e,'deaths,all_enemies_defeated')&&integer(e.deaths,0,1000)&&typeof e.all_enemies_defeated==='boolean','Invalid objective evidence');
  }
 }else if(input.operation==='treasure'){
  need(exact(s,'run_id,offset')&&uuid(s.run_id)&&s.run_id!==input.request_key&&
   integer(s.offset,0,2)&&!before.attributes,'Invalid treasure selection');
 }else if(input.operation==='strengthen'){
  need(exact(s,'equipment_id,level,use_diamond')&&integer(s.equipment_id,1)&&integer(s.level,2,1000)&&s.use_diamond===false,'Only original material strengthening is supported');
 }else if(input.operation==='sell-equipment'){
  need(exact(s,'equipment_ids')&&!before.attributes&&Array.isArray(s.equipment_ids)&&s.equipment_ids.length>0&&s.equipment_ids.length<=200&&
   s.equipment_ids.every(id=>integer(id,1))&&new Set(s.equipment_ids).size===s.equipment_ids.length,'Invalid equipment sale selection');
 }else if(input.operation==='evolve-equipment'){
  need(exact(s,'equipment_id,material_equipment,material_item,use_diamond')&&!before.attributes&&integer(s.equipment_id,1)&&s.use_diamond===false&&
   Array.isArray(s.material_equipment)&&s.material_equipment.length<=4&&s.material_equipment.every(id=>integer(id,1)&&id!==s.equipment_id)&&
   new Set(s.material_equipment).size===s.material_equipment.length&&Array.isArray(s.material_item)&&s.material_item.length<=1&&
   s.material_item.every(row=>exact(row,'master_item_id,amount')&&integer(row.master_item_id,1)&&integer(row.amount,1,4)),
   'Invalid equipment evolution selection');
 }else if(input.operation==='ability'){
  need(exact(s,'character_id,node_ids')&&before.attributes&&integer(s.character_id,1)&&before.characters.some(r=>r.id===s.character_id)&&Array.isArray(s.node_ids)&&s.node_ids.length<=100&&new Set(s.node_ids).size===s.node_ids.length&&s.node_ids.every(n=>integer(n,1)),'Invalid ability selection');
 }else if(input.operation==='potion'){
  need(exact(s,'item_id,consumption')&&!before.attributes&&integer(s.item_id,3001,3003)&&Array.isArray(s.consumption)&&
   s.consumption.length>0&&s.consumption.length<=1000&&new Set(s.consumption.map(row=>row?.character_id)).size===s.consumption.length&&
   s.consumption.every(row=>exact(row,'character_id,amount')&&before.characters.some(c=>c.id===row.character_id)&&integer(row.amount,1)),
   'Invalid EXP potion selection');
 }else if(input.operation==='skill-slot'){
  need(exact(s,'character_id,slot,choose_master_item_id')&&before.slot_skill?.character_id===s.character_id&&
   before.slot_skill.slot===s.slot&&integer(s.choose_master_item_id),'Invalid skill slot selection');
 }else if(input.operation==='weapon-crystal'){
  const slug=value=>typeof value==='string'&&/^[a-z0-9][a-z0-9-]{0,119}$/.test(value);
  need(exact(s,'event_id,pack_id,revision,offer_id,master_equipment_id')&&!before.attributes&&
   integer(s.event_id,1)&&integer(s.revision,1)&&slug(s.pack_id)&&slug(s.offer_id)&&
   integer(s.master_equipment_id),'Invalid Weapon Record Crystal selection');
 }else if(input.operation==='exchange'){
  need(exact(s,'offer_id')&&!before.attributes&&
    (integer(s.offer_id,12001,12007)||[12050,4001,5001].includes(s.offer_id)),'Invalid exchange selection');
 }else throw Error('Unsupported gameplay operation');
 return structuredClone({...input,before});
}
export function hasUnsavedMaterials(before,saved){
 const amounts=new Map(saved.map(row=>[row.master_item_id,row.amount]));
 return before.some(row=>row.amount>(amounts.get(row.master_item_id)??0));
}
export function gameplayItemBaseline(before,saved,hasWallet,operation,reconcileQuestMaterials=false){
 const native=new Map(before.map(row=>[row.master_item_id,row.amount]));
 if(hasWallet&&operation==='quest'){
  need(reconcileQuestMaterials||!hasUnsavedMaterials(before,saved),'Material balance changed');
  return saved;
 }
 need((!hasWallet||saved.length===before.length)&&saved.every(row=>native.get(row.master_item_id)===row.amount),'Material balance changed');
 return before;
}
// The service supplies authenticated, hash-pinned masters and a completed owned
// rank-run receipt. A request cannot choose an EXP amount, drop table or item ID.
export function planQuest(request,run,masters,random,startingItems=request.before.items){
 validateRequest(request);need(request.operation==='quest'&&run&&run.run_id===request.request_key&&uuid(run.player_id),'Owned completed run required');
 const {quest,difficulty,outcome}=run;need(integer(quest,1)&&integer(difficulty,1,255)&&['success','failed','give_up'].includes(outcome),'Invalid completed run');
 need(masters.quest.quest_id===quest&&masters.quest.difficulty===difficulty&&integer(masters.quest.clear_character_exp)&&integer(masters.quest.clear_gold),'Original clear reward missing');
 const before=request.before,after=structuredClone(before),awards={gold:0,diamond:0,character_exp:0,characters:[],chests:[],unresolved:[]};
 after.items=structuredClone(startingItems);
 if(outcome!=='success'){validateWitness(after);return {before,after,awards,policy:GAMEPLAY_POLICY};}
 awards.gold=masters.quest.clear_gold;awards.character_exp=masters.quest.clear_character_exp;
 for(const id of request.selection.party){const row=after.characters.find(r=>r.id===id),master=masters.characters.get(row.master_character_id);
  need(master&&master.id===row.master_character_id,'Original character unavailable');const cap=masters.characterCaps.find(r=>r.rarity===master.rarity)?.max_level;
  if(row.limit_break!==0){
   awards.unresolved.push({character_id:row.master_character_id,reason:'limit-break-exp-cap-unverified'});
   continue;
  }
  const next=characterExperience(row,awards.character_exp,masters.levels,cap);awards.characters.push({id,master_character_id:row.master_character_id,before:structuredClone(row),after:{...row,level:next.level,exp:next.exp,max_exp:next.max_exp},increased_level:next.increased_level,
   increased_level_exp:next.increased_level.map(level=>({level,exp:masters.levels.find(r=>r.level===level).max_exp}))});
  Object.assign(row,{level:next.level,exp:next.exp,max_exp:next.max_exp});
 }
 if(!awards.characters.length)awards.character_exp=0;
 const proof=resolveDefeated(request.selection.defeated,masters.stages,difficulty);
 if(request.selection.guild_combat){
  awards.guild_party_max_rarity=Math.max(...request.selection.party.map(id=>
   masters.characters.get(before.characters.find(row=>row.id===id).master_character_id).rarity));
  awards.guild_defeated_master_ids=proof.defeated.map(enemy=>masters.stages.find(stage=>stage.id===enemy.stage_id)
   .f009.find(row=>row.difficulty===difficulty&&row.local_enemy_id===enemy.enemy_id).enemy_id);
 }
 const chest=request.selection.native_drops===undefined
  ? questChestPlan(quest,difficulty,masters.stages,masters.drops,masters.rewards,random,proof.defeated)
  : matchNativeDrops(request.selection.native_drops,proof.defeated,masters,difficulty);
 awards.unresolved.push(...proof.unresolved,...chest.unresolved);
 const item=new Map(after.items.map(r=>[r.master_item_id,r.amount]));let nextId=Math.max(masters.maxEquipmentId??0,...after.equipment.map(r=>r.id),0);
 for(const source of [...chest.chests,...(masters.questBonuses??[])]){
  const contents=[];
  for(const content of source.contents){
   if(content.type===1&&masters.items.has(content.id)){const amount=(item.get(content.id)??0)+content.amount;need(integer(amount),'Material overflow');item.set(content.id,amount);}
   else if(content.type===2&&masters.equipment.has(content.id)){need(after.equipment.length+content.amount<=after.capacity,'Equipment bag is full');
    for(let n=0;n<content.amount;++n){need(integer(++nextId,1),'Equipment identity exhausted');after.equipment.push({id:nextId,master_equipment_id:content.id,level:1,favorite:false});}}
   else if(content.type===3&&content.id===0){awards.diamond+=content.amount;need(integer(awards.diamond),'Diamond overflow');}
   else if(content.type===4&&content.id===0){awards.gold+=content.amount;need(integer(awards.gold),'Reward Col overflow');}
   else {awards.unresolved.push({reward_group_id:source.reward_group_id,content_id:content.content_id,reward_type:content.type,reason:'unrecovered-reward-definition-or-type'});continue;}
   contents.push(content);
  }
  if(source.slot===undefined){if(contents.length)awards.chests.push({...source,contents});}
  else if(contents.length){
   awards.quest_bonuses??=[];
   awards.quest_bonuses.push({...source,contents});
  }
 }
 after.gold+=awards.gold;after.diamond+=awards.diamond;need(integer(after.gold)&&integer(after.diamond),'Reward wallet overflow');after.items=[...item].sort((a,b)=>a[0]-b[0]).map(([master_item_id,amount])=>({master_item_id,amount}));
 validateWitness(after);return {before,after,awards,policy:GAMEPLAY_POLICY};
}
// A native enemy can emit several different groups from the same bucket.
// Bound repeats by the eligible encounters for that group. Quantities and
// item IDs still come exclusively from the pinned reward master.
function matchNativeDrops(evidence,defeated,masters,difficulty){
 const choices=new Map(),catalog=new Map();
 for(const {stage_id,enemy_id} of defeated){
  const stage=masters.stages.find(row=>row.id===stage_id);
  const enemy=stage.f009.find(row=>row.difficulty===difficulty&&row.local_enemy_id===enemy_id);
  const drop=masters.drops.get(enemy.drop_id);
  for(const [bucket,row] of (drop?.contents??[]).entries()){
   const source={stage_id,local_enemy_id:enemy_id,drop_id:drop.id,bucket};
   for(const groupId of new Set(row.f001.filter(row=>row.drop_rate>0).map(row=>row.reward_group_id))){
    const group=masters.rewards.get(groupId);
    if(!group)continue;
    if(!choices.has(groupId))choices.set(groupId,[]);
    choices.get(groupId).push(source);
    for(const entry of group.contents){
     const previous=catalog.get(entry.content_id);
     if(previous===undefined)catalog.set(entry.content_id,{groupId,entry});
     else if(previous?.groupId!==groupId)catalog.set(entry.content_id,null);
    }
   }
  }
 }
 const chests=[],unresolved=[],counts=new Map(),instances=new Map();
 for(const id of evidence){
  const found=catalog.get(id);
  if(!found){unresolved.push({content_id:id,reason:'native-drop-not-in-defeated-enemy-pool'});continue;}
  const {groupId,entry}=found,index=counts.get(id)??0,source=choices.get(groupId)[index];
  if(!source){unresolved.push({reward_group_id:groupId,reason:'native-drop-exceeds-eligible-buckets'});continue;}
  counts.set(id,index+1);
  if(!instances.has(groupId))instances.set(groupId,[]);
  const group=instances.get(groupId);
  if(index===group.length){
   const chest={...source,reward_group_id:groupId,contents:[]};
   group.push(chest);
   chests.push(chest);
  }
  group[index].contents.push({content_id:id,type:entry.reward_type,id:entry.reward_id,amount:entry.amount});
 }
 return {chests,unresolved};
}
export function resolveDefeated(rows,stages,difficulty){
 const defeated=[],unresolved=[],seen=new Set();
 for(const raw of rows){const id=raw.stage_id||(stages.length===1?stages[0].id:0),stage=stages.find(s=>s.id===id);
  if(!stage){unresolved.push({...raw,reason:'native-stage-identity-unresolved'});continue;}
  let found=stage.f009.filter(e=>e.difficulty===difficulty&&e.local_enemy_id===raw.enemy_id);
  if(!found.length)found=stage.f009.filter(e=>e.difficulty===difficulty&&e.enemy_id===raw.enemy_id);
  if(found.length!==1){unresolved.push({...raw,reason:'native-enemy-identity-unresolved'});continue;}
  const key=id+':'+found[0].local_enemy_id;need(!seen.has(key),'Duplicate defeated enemy');seen.add(key);
  defeated.push({stage_id:id,enemy_id:found[0].local_enemy_id});
 }
 return {defeated,unresolved};
}
export function isTutorialStrengthen(request){
 const {equipment_id,level}=request.selection;
 return level===10&&request.before.equipment.some(r=>r.id===equipment_id&&r.master_equipment_id===1100021&&r.level===1);
}
export function planStrengthen(request,masters,tutorial=false){
 validateRequest(request);need(request.operation==='strengthen','Invalid equipment operation');const before=request.before,after=structuredClone(before),s=request.selection;
 const gear=after.equipment.find(r=>r.id===s.equipment_id);need(gear,'Owned equipment required');
 const plan=equipmentUpgrade(gear,s.level,masters.equipment,masters.prices,masters.materials,masters.maxLevel);
 // Build609's separate tutorial UI displays zero Col and uses the guide's
 // level-1 Iron Sword. Only the transaction's one-time eligibility can waive costs.
 if(tutorial){need(isTutorialStrengthen(request),'Unexpected tutorial upgrade');plan.gold_cost=0;plan.items=[];}
 const paid=consumeMaterials(after.gold,plan,after.items);after.gold=paid.gold;after.items=paid.items.filter(r=>r.amount>0);Object.assign(gear,plan.equipment);validateWitness(after);
 return {before,after,policy:GAMEPLAY_POLICY,awards:{gold_cost:plan.gold_cost,items:plan.items,...(tutorial?{tutorial_upgrade:true}:{})},native:{new_level:s.level,gold_cost:plan.gold_cost,super_success_count:0,total_diamond:after.diamond,remain_items:paid.items}};
}
export function planEquipmentSale(request,masters){
 validateRequest(request);need(request.operation==='sell-equipment','Invalid equipment sale');
 const {before,selection}=request,after=structuredClone(before),sold=new Set(selection.equipment_ids);
 const equipped=new Set(before.assignments.flatMap(row=>row.equipment));
 const f32=Math.fround,perLevel=f32(0.05);
 let gold=0;
 for(const id of sold){
  const gear=before.equipment.find(row=>row.id===id);
  need(gear&&!gear.favorite&&!equipped.has(id),'Equipment must be owned, unequipped and unfavorited');
  const master=masters.get(gear.master_equipment_id),base=master?.base_selling_price;
  need(master?.id===gear.master_equipment_id&&integer(base,0,0xffffffff)&&integer(base*(gear.level-1),0,0xffffffff),'Original selling price unavailable');
  // Build609 0x56cad0 uses separate single-precision multiply and add.
  gold+=Math.floor(f32(f32(base)+f32(f32(base*(gear.level-1))*perLevel)));
 }
 after.gold+=gold;need(integer(after.gold),'Sale would exceed the Col limit');
 after.equipment=after.equipment.filter(row=>!sold.has(row.id));validateWitness(after);
 return {before,after,policy:GAMEPLAY_POLICY,awards:{gold,equipment_ids:[...sold]},native:{sold:[...sold].map(String),totalGold:gold}};
}
export function planEquipmentEvolution(request,masters){
 validateRequest(request);need(request.operation==='evolve-equipment','Invalid equipment evolution');
 const {before,selection:s}=request,after=structuredClone(before);
 const {equipment:base,target,price,maxLevel,items}=masters;
 const gear=after.equipment.find(row=>row.id===s.equipment_id);
 need(gear&&base?.id===gear.master_equipment_id&&integer(base.rarity,1,4)&&integer(base.max_rarity,base.rarity+1,5)&&
  integer(base.evolution_master_equipment_id,1)&&target?.id===base.evolution_master_equipment_id&&target.rarity===base.rarity+1&&
  target.category===base.category&&target.type===base.type&&price?.rarity===base.rarity&&integer(price.price,1),
  'Original equipment evolution unavailable');
 need(integer(maxLevel,1,1000)&&gear.level>=maxLevel,'Base equipment must be at its maximum level');
 const consumed=new Set(s.material_equipment),equipped=new Set(before.assignments.flatMap(row=>row.equipment));
 for(const id of consumed){
  const material=before.equipment.find(row=>row.id===id);
  need(material?.master_equipment_id===base.id&&!material.favorite&&!equipped.has(id),'Evolution copies must match the base and be unequipped and unfavorited');
 }
 const [material]=s.material_item;
 if(material){const item=items.get(material.master_item_id);
  need(item?.master_item_id===material.master_item_id&&item.f001===10&&item.value===base.rarity&&item.f011===base.f022,
   'Ingot is incompatible with the original equipment');}
 // The native eligibility check counts each matching copy and each ingot as
 // one material. The total for R1 through R4 equals the base rarity.
 need(consumed.size+(material?.amount??0)===base.rarity,'Incorrect number of evolution materials');
 const paid=consumeMaterials(before.gold,{gold_cost:price.price,items:s.material_item},before.items);
 gear.master_equipment_id=target.id;gear.level=1;
 after.gold=paid.gold;after.items=paid.items.filter(row=>row.amount>0);
 after.equipment=after.equipment.filter(row=>!consumed.has(row.id));validateWitness(after);
 const remaining=material?paid.items.find(row=>row.master_item_id===material.master_item_id):null;
 return {before,after,policy:GAMEPLAY_POLICY,awards:{equipment_id:gear.id,master_equipment_id:target.id},
  native:{gold_cost:price.price,...(remaining?{remain_items:remaining}:{})}};
}
