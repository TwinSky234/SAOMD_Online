import test from 'node:test';import assert from 'node:assert/strict';
import {characterExperience,equipmentUpgrade,consumeMaterials,abilityUnlock,questChestPlan} from './gameplay_economy.mjs';
const levels=[{level:1,max_exp:0},{level:2,max_exp:100},{level:3,max_exp:110},{level:4,max_exp:120}];
test('character EXP crosses exact original thresholds, multiple levels and cap',()=>{
 assert.deepEqual(characterExperience({level:1,exp:0},99,levels,4),{level:1,exp:99,max_exp:100,increased_level:[]});
 assert.deepEqual(characterExperience({level:1,exp:0},210,levels,4),{level:3,exp:0,max_exp:120,increased_level:[2,3]});
 assert.deepEqual(characterExperience({level:3,exp:119},1,levels,4),{level:4,exp:0,max_exp:0,increased_level:[4]});
 assert.throws(()=>characterExperience({level:1,exp:2147483647},1,levels,4));
 assert.throws(()=>characterExperience({level:5,exp:0},0,levels,4));
});
test('upgrade consumes every traversed level cost and groups materials atomically',()=>{
 const original={id:7,master_equipment_id:11,level:1,favorite:false};
 const master={id:11,rarity:1,strengthen_item_group_id:31};
 const prices={rarity:1,strengthen_prices:[{level:2,rarity:1,price:350},{level:3,rarity:1,price:700}]};
 const materials={item_group_id:31,strenghten_items:[{level:2,master_item_id:1001,amount:1},{level:3,master_item_id:1001,amount:2}]};
 const plan=equipmentUpgrade(original,3,master,prices,materials,10);
 assert.equal(original.level,1);assert.equal(plan.equipment.level,3);assert.equal(plan.gold_cost,1050);
 assert.deepEqual(consumeMaterials(1050,plan,[{master_item_id:1001,amount:3}]),{gold:0,items:[{master_item_id:1001,amount:0}]});
 assert.throws(()=>consumeMaterials(1049,plan,[{master_item_id:1001,amount:3}]));
 assert.throws(()=>consumeMaterials(1050,plan,[{master_item_id:1001,amount:2}]));
 assert.throws(()=>equipmentUpgrade(original,11,master,prices,materials,10));
});
test('ability parent, level and original costs remain mandatory',()=>{
 const masters={character:{id:11001,ability_board_id:1},board:{ability_board_id:1,nodes:[
  {node_id:1,local_node_id:100,parent_node_id:0,type:0,required_level:1},
  {node_id:2,local_node_id:101,parent_node_id:100,type:1,required_level:1},
  {node_id:3,local_node_id:102,parent_node_id:101,type:1,required_level:10}]},
 values:{character_id:11001,nodes:[{node_id:2,value:100},{node_id:3,value:196}]},
 costs:[{node_id:2,items:[{item_id:1001,amount:1}]},{node_id:3,items:[{item_id:1001,amount:2}]}]};
 assert.throws(()=>abilityUnlock({master_character_id:11001,level:1},[3],masters,[]));
 const plan=abilityUnlock({master_character_id:11001,level:10},[3,2],masters,[]);
 assert.deepEqual(plan.unlocked_nodes,[1,2,3]);assert.deepEqual(plan.items,[{master_item_id:1001,amount:3}]);
 assert.throws(()=>abilityUnlock({master_character_id:11001,level:10},[2],masters,[1,2]));
});
test('chests bind to quest, difficulty and defeated enemy; no cross-difficulty rewards',()=>{
 const stage={id:100100101,quest_id:1001001,f009:[
  {local_enemy_id:1,enemy_id:1020099,difficulty:1,drop_id:1},
  {local_enemy_id:1001,enemy_id:1020001,difficulty:2,drop_id:2}]};
 const drops=new Map([[1,{id:1,contents:[{f001:[{reward_group_id:10101,drop_rate:500}]}]}],
  [2,{id:2,contents:[{f001:[{reward_group_id:999,drop_rate:10000}]}]}]]);
 const rewards=new Map([[10101,{group_id:10101,contents:[{content_id:1010101,reward_type:1,reward_id:1001,amount:1}]}]]);
 const kills=[{stage_id:stage.id,enemy_id:1}];
 let rolls=0;const first=questChestPlan(1001001,1,[stage],drops,rewards,b=>{++rolls;assert.equal(b,10000);return 499;},kills);
 assert.equal(rolls,1);assert.equal(first.chests[0].contents[0].id,1001);assert.deepEqual(first.unresolved,[]);
 assert.equal(questChestPlan(1001001,1,[stage],drops,rewards,()=>500,kills).chests.length,0);
 assert.equal(questChestPlan(1001001,1,[stage],drops,rewards,()=>0,[]).chests.length,0);
 assert.throws(()=>questChestPlan(1001001,2,[stage],drops,rewards,()=>0,kills));
 assert.throws(()=>questChestPlan(1001001,1,[stage],drops,rewards,()=>0,[...kills,...kills]));
 assert.throws(()=>questChestPlan(1001001,1,[stage],drops,rewards,()=>10000,kills));
 assert.throws(()=>questChestPlan(1001001,1,[stage,stage],drops,rewards,()=>0,kills));
 assert.throws(()=>questChestPlan(1001001,1,[stage],new Map([[1,{id:2,contents:[]}]]),rewards,()=>0,kills));
 assert.throws(()=>questChestPlan(1001001,1,[stage],drops,new Map([[10101,{group_id:999,contents:[]}]]),()=>0,kills));
 assert.equal(questChestPlan(1001001,1,[stage],new Map(),rewards,()=>{throw Error('Missing definitions must not roll');},kills).unresolved[0].drop_id,1);
});

test('planning never changes owned formation, assignments, skills or favorite flags',()=>{
 const owned={level:1,exp:4,native_id:77,party_id:2,skill_levels:[1,0,0],equipment:[8,0,0]};
 const original=structuredClone(owned);characterExperience(owned,100,levels,4);assert.deepEqual(owned,original);
 const gear={id:8,master_equipment_id:11,level:1,favorite:true};
 const next=equipmentUpgrade(gear,2,{id:11,rarity:1,strengthen_item_group_id:31},
  {rarity:1,strengthen_prices:[{level:2,rarity:1,price:350}]},{item_group_id:31,strenghten_items:[]},10);
 assert.deepEqual(gear,{id:8,master_equipment_id:11,level:1,favorite:true});assert.equal(next.equipment.favorite,true);
});
