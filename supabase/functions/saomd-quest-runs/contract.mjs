// Server-owned run plans. Never accept rewards, costs or participant IDs from clients.
export const BUILD=555;
export const SOURCE_HASHES=Object.freeze({quest:'c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b',quest_level:'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc',quest_condition:'184cc944401c825b98648190804634456c37bc99ef325a45b0fe34464f90b409',event_quest_2:'8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4'});
const int=(n,min=0,max=2147483647)=>Number.isSafeInteger(n)&&n>=min&&n<=max;
const requireValue=(ok,why)=>{if(!ok)throw Error(why);};
export function validateFormationSnapshot(v){
 requireValue(v&&Object.keys(v).sort().join(',')==='id,members'&&int(v.id,1,4096)&&Array.isArray(v.members)&&v.members.length===6&&v.members.every(n=>int(n,0,4096))&&v.members[0]>0,'Invalid formation snapshot');
 return {id:v.id,members:[...v.members]};
}
export function compileQuestPlan(snapshot,selection,verified={}){
 requireValue(snapshot?.quest?.id===selection.quest_id&&int(selection.quest_id,1)&&int(selection.difficulty,1,255),'Unknown quest');
 const q=snapshot.quest;
 requireValue(q.payload?.type==='Quest'&&q.payload?.f005===3,'Unverified quest type');
 requireValue(Array.isArray(snapshot.levels),'Missing levels');
 const levels=snapshot.levels.filter(l=>l.quest_id===q.id&&l.difficulty===selection.difficulty);
 requireValue(levels.length===1,'Ambiguous quest difficulty');const level=levels[0];
 for(const field of ['clear_gold','clear_rank_exp','clear_character_exp'])requireValue(int(level[field],0,1000000000),'Invalid fixed reward');
 requireValue(Array.isArray(snapshot.conditions),'Missing entry conditions');
 const blockers=[],keys=[],entryRequirements=[],seen=new Set();
 if(Object.entries(SOURCE_HASHES).some(([k,v])=>snapshot.sources?.[k]!==v))blockers.push('catalog-provenance-unverified');
 for(const c of snapshot.conditions){
  requireValue(c.quest_id===q.id&&int(c.condition_type,1,255),'Invalid condition');
  if(c.condition_type!==15){blockers.push('unverified-condition-'+c.condition_type);continue;}
  requireValue(int(c.condition,1)&&int(c.item_amount),'Invalid key requirement');
  requireValue(!seen.has(c.condition),'Duplicate key requirement');seen.add(c.condition);
  entryRequirements.push({item_id:c.condition,master_amount:c.item_amount,scope:c.condition_scope,dynamic_amount:c.item_amount===0});
  if(c.item_amount===0){blockers.push('dynamic-key-amount-unverified');continue;}
  // Scope 5 is observed, but does not by itself identify who pays or when.
  const rule=verified.keyRules?.find(r=>r.quest_id===q.id&&r.item_id===c.condition&&r.scope===c.condition_scope&&r.amount===c.item_amount);
  if(!rule||!['host','each'].includes(rule.payer)||rule.consume_at!=='start'||typeof rule.evidence!=='string'||!rule.evidence.length){blockers.push('key-payer-or-consumption-unverified');continue;}
  keys.push({item_id:c.condition,amount:c.item_amount,payer:rule.payer,evidence:rule.evidence});
 }
 // A drop catalogue is not a verified quest-to-enemy-to-drop binding or RNG rule.
 const loot=verified.loot;
 if(!loot||loot.quest_id!==q.id||loot.difficulty!==selection.difficulty||loot.complete!==true||typeof loot.evidence!=='string'||!loot.evidence)blockers.push('quest-drop-binding-unverified');
 const items=[];
 if(loot?.complete===true){
  requireValue(Array.isArray(loot.items)&&loot.items.length<=128,'Invalid verified loot');
  const ids=new Set();
  for(const item of loot.items){requireValue(int(item.item_id,1)&&int(item.amount,1,1000000)&&!ids.has(item.item_id),'Invalid verified drop');ids.add(item.item_id);items.push({...item});}
 }
 if(q.payload.reward_group_id!==0)blockers.push('first-clear-group-unverified');
 return {version:1,build:BUILD,quest_id:q.id,difficulty:selection.difficulty,
  keys,entry_requirements:entryRequirements,rewards:{gold:level.clear_gold,rank_exp:level.clear_rank_exp,character_exp:level.clear_character_exp,items},
  blockers:[...new Set(blockers)],ready:blockers.length===0,
  formation_changes:false,client_claimed_rewards_accepted:false,
  provenance:{quest:snapshot.sources?.quest??null,levels:snapshot.sources?.quest_level??null,loot:loot?.evidence??null}};
}
export function validateRunManifest(v){
 requireValue(v?.version===1&&v.build===BUILD&&v.ready===true&&Array.isArray(v.blockers)&&v.blockers.length===0&&int(v.quest_id,1)&&int(v.difficulty,1,255),'Run plan is not verified');
 requireValue(v.provenance?.quest===SOURCE_HASHES.quest&&v.provenance?.levels===SOURCE_HASHES.quest_level&&typeof v.provenance?.loot==='string'&&v.provenance.loot.length>0,'Unverified run provenance');
 requireValue(Array.isArray(v.keys)&&v.keys.length<=32&&Array.isArray(v.rewards?.items)&&v.rewards.items.length<=128,'Invalid run plan');
 for(const k of v.keys)requireValue(int(k.item_id,1)&&int(k.amount,1,1000000)&&['host','each'].includes(k.payer)&&typeof k.evidence==='string'&&k.evidence.length>0,'Invalid key plan');
 requireValue(new Set(v.keys.map(k=>k.item_id)).size===v.keys.length,'Duplicate key plan');
 for(const k of ['gold','rank_exp','character_exp'])requireValue(int(v.rewards[k],0,1000000000),'Invalid fixed reward plan');
 for(const i of v.rewards.items)requireValue(int(i.item_id,1)&&int(i.amount,1,1000000),'Invalid item reward plan');
 requireValue(new Set(v.rewards.items.map(i=>i.item_id)).size===v.rewards.items.length,'Duplicate reward plan');
 return JSON.parse(JSON.stringify(v));
}
export function validateCompletion(v){
 requireValue(v&&Object.keys(v).sort().join(',')==='duration_ms,outcome'&&['success','give_up','failed'].includes(v.outcome)&&int(v.duration_ms,v.outcome==='success'?1:0,86400000),'Invalid completion');
 return {outcome:v.outcome,duration_ms:v.duration_ms};
}
