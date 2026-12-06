import {need,integer,validateRequest,validateWitness} from './contract.mjs';
import {abilityUnlock,consumeMaterials,GAMEPLAY_POLICY} from '../_shared/gameplay_economy.mjs';
export const ATTRIBUTE_KEYS=['ability_hp','ability_mp','ability_defense','ability_mental','ability_critical_chance','ability_movement_speed','ability_attack','ability_attack_speed'];
export function planAbility(request,masters,state){
 validateRequest(request);need(request.operation==='ability','Invalid ability operation');
 const before=request.before,after=structuredClone(before),s=request.selection,character=before.characters.find(r=>r.id===s.character_id),old=before.attributes.find(r=>r.id===s.character_id);
 need(masters.character?.id===character.master_character_id&&masters.board?.ability_board_id===masters.character.ability_board_id,'Original character board unavailable');
 const released=[...new Set([...(state?.nodes??[]),...masters.board.nodes.filter(n=>n.type===0&&n.parent_node_id===0).map(n=>n.node_id)])].sort((a,b)=>a-b),selected=s.node_ids.map(id=>masters.board.nodes.find(n=>n.local_node_id===id));need(selected.every(Boolean),'Unknown local ability node');
 need(selected.every(n=>[1,2,3,4,5,11,12].includes(n.type)),'Limit-break ability requires original verification');
 const plan=selected.length?abilityUnlock(character,selected.map(n=>n.node_id),masters,released):{unlocked_nodes:released,effects:[],items:[],gold_cost:0};
 const paid=consumeMaterials(after.gold,plan,after.items);after.items=paid.items.filter(r=>r.amount>0);const next=after.attributes.find(r=>r.id===s.character_id);
 const indices={1:0,2:1,3:6,4:2,5:4};for(const effect of plan.effects)if(indices[effect.type]!==undefined){need(integer(effect.value),'Original attribute amount missing');const i=indices[effect.type];next.values[i]+=effect.value;need(integer(next.values[i]),'Attribute overflow');}
 const nodes=plan.unlocked_nodes,types=masters.board.nodes.filter(n=>nodes.includes(n.node_id));
 const rank=Math.max(1,...old.active,1+types.filter(n=>n.type===11).length);need(rank<=100,'Skill rank overflow');next.active=[rank,rank,rank];
 const passiveCount=types.filter(n=>n.type===12).length;next.passive=old.passive.map((value,i)=>Math.max(value,i<passiveCount&&masters.character.passive_skills[i]?1:0));
 const items=paid.items.map(r=>({item_id:r.master_item_id,remained_item_count:r.amount}));
 const total_value=Object.fromEntries(ATTRIBUTE_KEYS.map((key,i)=>[key,next.values[i]]));
 const active_skill=masters.character.sword_skills.filter(Boolean).map(master_active_skill_id=>({master_active_skill_id,level:rank}));
 const passive_skill=masters.character.passive_skills.flatMap((master_passive_skill_id,i)=>master_passive_skill_id?[{master_passive_skill_id,status:next.passive[i]}]:[]);
 validateWitness(after);return {before,after,policy:GAMEPLAY_POLICY,awards:{items:plan.items,character_id:s.character_id,nodes},
  native:{local_node_id:s.node_ids.at(-1)??0,item:items,total_value,total_diamond:after.diamond,active_skill,passive_skill}};
}
