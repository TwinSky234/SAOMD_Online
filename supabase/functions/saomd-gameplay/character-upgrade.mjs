import {integer,need,validateRequest,validateWitness} from './contract.mjs';
import {characterExperience,consumeMaterials,GAMEPLAY_POLICY} from '../_shared/gameplay_economy.mjs';

export function planPotion(request,masters){
 validateRequest(request);need(request.operation==='potion','Invalid EXP potion operation');
 const {before,selection}=request,after=structuredClone(before);
 const potion=masters.potion;
 need(potion?.master_item_id===selection.item_id&&potion.f001===3&&potion.item_type===10&&integer(potion.value,1),'Original EXP potion unavailable');
 const characters=[];
 let quantity=0;
 for(const {character_id,amount} of selection.consumption){
  const character=after.characters.find(row=>row.id===character_id);
  const master=masters.characters.get(character.master_character_id);
  const cap=masters.characterCaps.find(row=>row.rarity===master?.rarity)?.max_level;
  need(master&&character.limit_break===0&&integer(cap,1,100)&&character.level<cap,'Character cannot gain more EXP');
  const next=characterExperience(character,amount*potion.value,masters.levels,cap);
  Object.assign(character,{level:next.level,exp:next.exp,max_exp:next.max_exp});
  characters.push({character_id,level:next.level,exp:next.exp,max_exp:next.max_exp});
  quantity+=amount;
 }
 need(integer(quantity,1),'EXP potion quantity overflow');
 const paid=consumeMaterials(before.gold,{gold_cost:0,items:[{master_item_id:selection.item_id,amount:quantity}]},before.items);
 after.items=paid.items.filter(row=>row.amount>0);
 const item=paid.items.find(row=>row.master_item_id===selection.item_id);
 validateWitness(after);
 return {before,after,policy:GAMEPLAY_POLICY,awards:{potion_id:selection.item_id,consumed:quantity},native:{characters,item}};
}

export function planSkillSlot(request,masters,savedLevel){
 validateRequest(request);need(request.operation==='skill-slot','Invalid skill slot operation');
 const {before,selection}=request,after=structuredClone(before),slot=before.slot_skill;
 const character=before.characters.find(row=>row.id===selection.character_id);
 const definition=masters.slots?.slot_skills.find(row=>row.index===selection.slot);
 need(masters.slots?.id===character.master_character_id&&definition?.skill===slot.master_slot_skill_id&&
  definition.max_level===slot.max_level&&masters.skill?.slot_skill_id===definition.skill&&
  slot.level===savedLevel&&slot.level<slot.max_level,'Owned skill slot or level changed');
 const next=masters.skill.levels.find(row=>row.level===slot.level+1);
 need(next&&next.f011===0&&next.f013===0&&next.f014===0&&next.required_character_rarity===0,'Special slot requirements unavailable');
 need(Array.isArray(next.required_consumables)&&next.required_consumables.every(row=>integer(row.item_id,1)&&integer(row.amount,1)&&(row.selectable===0||row.selectable===1)),'Invalid original slot materials');
 const choices=next.required_consumables.filter(row=>row.selectable===1);
 need(choices.length?choices.some(row=>row.item_id===selection.choose_master_item_id):selection.choose_master_item_id===0,'Select an original slot material');
 const quantities=new Map();
 for(const row of next.required_consumables){
  if(row.selectable&&row.item_id!==selection.choose_master_item_id)continue;
  quantities.set(row.item_id,(quantities.get(row.item_id)??0)+row.amount);
 }
 const items=[...quantities].sort((a,b)=>a[0]-b[0]).map(([master_item_id,amount])=>({master_item_id,amount}));
 const paid=consumeMaterials(before.gold,{gold_cost:0,items},before.items);
 after.items=paid.items.filter(row=>row.amount>0);
 after.slot_skill.level=next.level;
 validateWitness(after);
 return {before,after,policy:GAMEPLAY_POLICY,awards:{master_character_id:character.master_character_id,slot:selection.slot,items},
  native:{data:{character_id:selection.character_id,slot:selection.slot,level:next.level,item:items}}};
}
