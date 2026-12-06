// Original master facts plus separately versioned, user-authorized roll/EXP rules.
// Pure planners: caller must authenticate, lock ownership and commit one receipt.
export const GAMEPLAY_POLICY='private-gameplay-v1';
const need=(ok,text)=>{if(!ok)throw Error(text);};
const int=(n,min=0,max=2147483647)=>Number.isSafeInteger(n)&&n>=min&&n<=max;
const clone=x=>structuredClone(x);
export function characterExperience(current,award,levels,rarityCap){
 need(current&&int(current.level,1,100)&&int(current.exp)&&int(award)&&int(rarityCap,1,100),'Invalid character EXP');
 need(current.level<=rarityCap,'Existing level exceeds supplied cap');
 const costs=new Map(levels.map(r=>[r.level,r.max_exp]));
 need(costs.size===levels.length&&costs.get(1)===0,'Original character levels missing');
 let level=current.level,exp=current.exp+award;
 need(int(exp),'Character EXP overflow');
 const increased=[];
 while(level<rarityCap){const cost=costs.get(level+1);need(int(cost,1),'Original next-level EXP missing');
  if(exp<cost)break;exp-=cost;++level;increased.push(level);}
 if(level===rarityCap)exp=0;
 return {level,exp,max_exp:level===rarityCap?0:costs.get(level+1),increased_level:increased};
}
export function equipmentUpgrade(equipment,target,master,prices,materialGroup,maxLevel){
 need(int(maxLevel,1,1000)&&equipment?.master_equipment_id===master?.id&&int(equipment.level,1,maxLevel)&&int(target,equipment.level+1,maxLevel),'Invalid equipment upgrade');
 need(prices?.rarity===master.rarity&&materialGroup?.item_group_id===master.strengthen_item_group_id,'Original upgrade masters missing');
 let gold=0;const items=new Map();
 for(let level=equipment.level+1;level<=target;++level){
  const rows=prices.strengthen_prices.filter(r=>r.level===level&&r.rarity===master.rarity);
  need(rows.length===1&&int(rows[0].price),'Original upgrade price missing');gold+=rows[0].price;
  for(const row of materialGroup.strenghten_items.filter(r=>r.level===level)){
   need(int(row.master_item_id,1)&&int(row.amount,1),'Invalid original upgrade material');
   const amount=(items.get(row.master_item_id)??0)+row.amount;need(int(amount),'Upgrade material overflow');items.set(row.master_item_id,amount);
  }
 }
 need(int(gold),'Upgrade Col overflow');
 return {gold_cost:gold,items:[...items].sort((a,b)=>a[0]-b[0]).map(([master_item_id,amount])=>({master_item_id,amount})),
  equipment:{...clone(equipment),level:target}};
}
export function consumeMaterials(balance,cost,inventory){
 need(int(balance)&&int(cost.gold_cost)&&balance>=cost.gold_cost,'Not enough Col');
 const quantities=new Map();for(const row of inventory){need(int(row.master_item_id,1)&&int(row.amount)&&!quantities.has(row.master_item_id),'Invalid material balance');quantities.set(row.master_item_id,row.amount);}
 for(const row of cost.items){const amount=quantities.get(row.master_item_id)??0;need(int(row.amount,1)&&amount>=row.amount,'Not enough upgrade materials');quantities.set(row.master_item_id,amount-row.amount);}
 return {gold:balance-cost.gold_cost,items:[...quantities].sort((a,b)=>a[0]-b[0]).map(([master_item_id,amount])=>({master_item_id,amount}))};
}
export function abilityUnlock(character,nodeIds,masters,unlocked){
 const {character:master,board,values,costs}=masters;
 need(character?.master_character_id===master?.id&&board?.ability_board_id===master.ability_board_id&&values?.character_id===master.id,'Original ability board unavailable');
 need(Array.isArray(nodeIds)&&nodeIds.length>0&&nodeIds.length<=100&&new Set(nodeIds).size===nodeIds.length,'Invalid ability selection');
 const nodes=new Map(board.nodes.map(r=>[r.node_id,r])),have=new Set(unlocked),remaining=new Set(nodeIds),effects=[],items=new Map();
 need(have.size===unlocked.length&&[...have].every(id=>nodes.has(id)),'Unknown existing ability node');
 // The original root is a zero-cost connection, not an earned attack/stat node.
 for(const node of board.nodes)if(node.type===0&&node.parent_node_id===0)have.add(node.node_id);
 while(remaining.size){let made=false;
  for(const id of remaining){const node=nodes.get(id);need(node&&int(character.level,1,100)&&int(node.required_level,0,100)&&character.level>=node.required_level,'Character level too low for ability');
   need(!have.has(id),'Ability already unlocked');
   const parent=board.nodes.find(r=>r.local_node_id===node.parent_node_id);
   if(node.parent_node_id&&(!parent||!have.has(parent.node_id)))continue;
   const required=costs.find(r=>r.node_id===id);need(required&&Array.isArray(required.items),'Original ability materials missing');
   for(const item of required.items){if(item.amount===0)continue;
    need(int(item.item_id,1)&&int(item.amount,1)&&!item.limit_break_item_type_1&&!item.limit_break_item_type_2&&!item.limit_break_item_type_3,'Unsupported limit-break conversion');
    const amount=(items.get(item.item_id)??0)+item.amount;need(int(amount),'Ability material overflow');items.set(item.item_id,amount);}
   const value=values.nodes.find(r=>r.node_id===id);
   effects.push({node_id:id,type:node.type,value:value?.value??null});have.add(id);remaining.delete(id);made=true;
  }
  need(made,'Parent ability is locked');
 }
 return {unlocked_nodes:[...have].sort((a,b)=>a-b),effects,items:[...items].sort((a,b)=>a[0]-b[0]).map(([master_item_id,amount])=>({master_item_id,amount})),gold_cost:0};
}
export function questChestPlan(quest,difficulty,stages,drops,rewards,random,defeated){
 need(int(quest,1)&&int(difficulty,1,255)&&Array.isArray(stages)&&typeof random==='function','Invalid quest chest selection');
 need(new Set(stages.map(s=>s.id)).size===stages.length&&stages.every(s=>int(s.id,1)&&s.quest_id===quest&&Array.isArray(s.f009)),'Invalid original quest stages');
 need(Array.isArray(defeated)&&defeated.length<=10000,'Defeated enemy proof required');
 const kills=new Set();for(const row of defeated){need(row&&int(row.stage_id,1)&&int(row.enemy_id,1),'Invalid defeated enemy');
  const stage=stages.find(s=>s.id===row.stage_id&&s.quest_id===quest);need(stage,'Foreign defeated stage');
  let candidates=stage.f009.filter(e=>e.difficulty===difficulty&&e.local_enemy_id===row.enemy_id);
  if(!candidates.length)candidates=stage.f009.filter(e=>e.difficulty===difficulty&&e.enemy_id===row.enemy_id);
  need(candidates.length===1,'Unknown or ambiguous defeated enemy');
  const key=stage.id+':'+candidates[0].local_enemy_id;need(!kills.has(key),'Duplicate defeated enemy');kills.add(key);
 }
 const chests=[],unresolved=[];let enemies=0;
 // Reconstruction: each difficulty-matching enemy's original bucket rolls once.
 // Original weights are retained; missing probability mass is an empty chest.
 // Above10,000 total weight is normalized by its sum, never independent grants.
 for(const stage of stages){need(stage.quest_id===quest,'Foreign quest stage');
  for(const enemy of stage.f009.filter(r=>r.difficulty===difficulty&&kills.has(stage.id+':'+r.local_enemy_id))){
   if(!enemy.drop_id)continue;++enemies;need(enemies<=10000,'Too many chest encounters');
   const drop=drops.get(enemy.drop_id);if(!drop){unresolved.push({stage_id:stage.id,drop_id:enemy.drop_id});continue;}
   need(drop.id===enemy.drop_id&&Array.isArray(drop.contents),'Foreign original drop master');
   for(let index=0;index<drop.contents.length;++index){
    const bucket=drop.contents[index];const rows=bucket.f001;let total=0;
    for(const row of rows){need(int(row.drop_rate,0,100000000)&&int(row.reward_group_id,1),'Invalid original chest weight');total+=row.drop_rate;}
    need(Number.isSafeInteger(total)&&total<=1000000000,'Chest weight overflow');if(!total)continue;
    const bound=Math.max(10000,total),ticket=random(bound);need(int(ticket,0,bound-1),'Invalid chest RNG');let cursor=0,selected=null;
    for(const row of rows){cursor+=row.drop_rate;if(ticket<cursor){selected=row;break;}}
    if(!selected)continue;
    const group=rewards.get(selected.reward_group_id);
    if(!group){unresolved.push({stage_id:stage.id,drop_id:drop.id,reward_group_id:selected.reward_group_id});continue;}
    need(group.group_id===selected.reward_group_id&&Array.isArray(group.contents)&&group.contents.length<=100&&new Set(group.contents.map(r=>r.content_id)).size===group.contents.length,'Invalid original chest content');
    chests.push({stage_id:stage.id,local_enemy_id:enemy.local_enemy_id,drop_id:drop.id,bucket:index,
     reward_group_id:group.group_id,contents:group.contents.map(r=>{
      need(int(r.content_id,1)&&int(r.reward_type,1,255)&&int(r.reward_id)&&int(r.amount,1),'Invalid original chest reward');
      return {content_id:r.content_id,type:r.reward_type,id:r.reward_id,amount:r.amount};})});
   }
  }
 }
 return {policy:GAMEPLAY_POLICY,quest_id:quest,difficulty,chests,unresolved};
}
