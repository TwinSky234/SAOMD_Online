import test from 'node:test';import assert from 'node:assert/strict';
import {validateRequest,planQuest,planStrengthen,planEquipmentEvolution,same,gameplayItemBaseline} from './contract.mjs';
import {planPotion,planSkillSlot} from './character-upgrade.mjs';
import {settleGameplay,cancelStrengthen} from './settlement.mjs';import {questRandom} from './rolls.mjs';
import {exchangeOffers,planExchange} from './exchange.mjs';
import {earnedExtraQuestBonuses} from './quest-bonuses.mjs';
import {readTreasureOptions} from './treasure.mjs';
test('Rainbow Essence is an opted-in offer and uses its own exact price',()=>{
 const before=witness();
 before.items.push({master_item_id:13002,amount:1000});
 assert.equal(exchangeOffers.some(row=>row.id===12050),false);
 const request={version:1,request_key:run,operation:'exchange',before,selection:{offer_id:12050}};
 const plan=planExchange(validateRequest(request));
 assert.deepEqual(plan.after.items,[{master_item_id:1001,amount:2},{master_item_id:12050,amount:1}]);
 assert.equal(plan.after.formation_digest,before.formation_digest);
 before.items[1].amount=999;
 assert.throws(()=>planExchange(validateRequest(request)),/Not enough Stardust/);
});
const owner='00000000-0000-4000-8000-000000000001',run='00000000-0000-4000-8000-000000000002';
const witness=()=>({native_owner:'100000838',formation_digest:'a'.repeat(64),gold:1000,diamond:125,capacity:200,
 characters:[{id:96,master_character_id:11001,level:1,exp:0,max_exp:0,limit_break:0}],
 items:[{master_item_id:1001,amount:2}],equipment:[{id:7,master_equipment_id:1100021,level:1,favorite:true}],assignments:[{character_id:96,equipment:[7,0,0]}]});
test('Archived boosts add one item and only spend their original Stardust price',()=>{
 for(const offer_id of [4001,5001]){
 const before=witness();
 before.items.push({master_item_id:offer_id,amount:2},{master_item_id:13002,amount:251});
 const request={version:1,request_key:run,operation:'exchange',before,selection:{offer_id}};
 assert.equal(exchangeOffers.some(row=>row.id===offer_id),false);
 assert.deepEqual(planExchange(validateRequest(request)).after,{
  ...before,items:[before.items[0],{master_item_id:offer_id,amount:3},{master_item_id:13002,amount:1}]
 });
 before.items[2].amount=249;
 assert.throws(()=>planExchange(validateRequest(request)),/Not enough Stardust/);
 }
});
const request=()=>({version:1,request_key:run,operation:'quest',before:witness(),selection:{run_id:run,party:[96],defeated:[{stage_id:100100101,enemy_id:1}]}});
const completed=()=>({player_id:owner,run_id:run,quest:1001001,difficulty:1,outcome:'success',drop_seed:'00000000-0000-4000-8000-000000000099'});
const masters=()=>({quest:{quest_id:1001001,difficulty:1,clear_gold:297,clear_character_exp:100},
 levels:[{level:1,max_exp:0},{level:2,max_exp:100},{level:3,max_exp:110}],characterCaps:[{rarity:1,max_level:3}],characters:new Map([[11001,{id:11001,rarity:1}]]),
 stages:[{quest_id:1001001,id:100100101,f009:[{local_enemy_id:1,enemy_id:1020099,difficulty:1,drop_id:1}]}],
 drops:new Map([[1,{id:1,contents:[{f001:[{reward_group_id:10101,drop_rate:5000},{reward_group_id:10102,drop_rate:5000}]}]}]]),
 rewards:new Map([[10101,{group_id:10101,contents:[{content_id:1010101,reward_type:1,reward_id:1001,amount:3}]}],
 [10102,{group_id:10102,contents:[{content_id:1010201,reward_type:2,reward_id:1100031,amount:1}]}]]),
 items:new Map([[1001,{master_item_id:1001}]]),equipment:new Map([[1100031,{id:1100031}]]),maxEquipmentId:102});
test('Guild combat metadata preserves rewards and resolves defeated master identities',()=>{
 const req=request();
 req.selection.guild_combat={parries:3,combo:9,coop_session:owner};
 req.selection.defeated.push({stage_id:100100101,enemy_id:99999});
 const plan=planQuest(req,completed(),masters(),questRandom(completed()));
 assert.deepEqual(plan.awards.guild_defeated_master_ids,[1020099]);
 assert.equal(plan.awards.guild_party_max_rarity,1);
 assert.deepEqual(plan.after,planQuest(request(),completed(),masters(),questRandom(completed())).after);
 assert.throws(()=>validateRequest({...req,selection:{...req.selection,guild_combat:{parries:-1,combo:9}}}),
  /Invalid Guild combat evidence/);
});
test('Extra Quest clear pays original first-clear and earned objectives together with drops and EXP',()=>{
 const run={...completed(),quest:4001091,world_id:9001,duration_ms:120000};
 const model=masters();
 model.quest={quest_id:run.quest,difficulty:1,clear_gold:954,clear_character_exp:228,
  bonus_missions_id:1,clear_s_rank_time:120,clear_a_rank_time:150,clear_b_rank_time:180};
 model.stages[0].id=400109101;model.stages[0].quest_id=run.quest;
 const req=request();
 req.selection.defeated=[{stage_id:400109101,enemy_id:1}];
 req.selection.native_drops=[1010101];
 req.selection.objective_evidence={deaths:0,all_enemies_defeated:true};
 const groups=earnedExtraQuestBonuses(run,model.quest,req.selection.objective_evidence,new Set());
 assert.deepEqual(groups.map(b=>b.slot),[0,1,2,3]);
 model.questBonuses=groups.map(b=>({...b,contents:[{content_id:b.reward_group_id*100+1,type:3,id:0,amount:b.slot?1:2}]}));
 const plan=planQuest(req,run,model,questRandom(run));
 assert.equal(plan.awards.character_exp,228);
 assert.equal(plan.after.characters[0].level,3);
 assert.equal(plan.awards.gold,954);
 assert.equal(plan.after.items[0].amount,5);
 assert.equal(plan.awards.diamond,5);
 assert.deepEqual(plan.awards.quest_bonuses.map(b=>b.slot),[0,1,2,3]);
 assert.equal(plan.after.formation_digest,plan.before.formation_digest);
 assert.deepEqual(plan.after.assignments,plan.before.assignments);
 assert.deepEqual(earnedExtraQuestBonuses(run,model.quest,req.selection.objective_evidence,new Set([0,1,2,3])),[]);
 assert.deepEqual(earnedExtraQuestBonuses({...run,duration_ms:120001},model.quest,undefined,new Set([0])),[]);
 assert.deepEqual(earnedExtraQuestBonuses({...run,outcome:'give_up'},model.quest,req.selection.objective_evidence,new Set()),[]);
 assert.deepEqual(earnedExtraQuestBonuses({...run,world_id:1001},model.quest,req.selection.objective_evidence,new Set()),[]);
 assert.throws(()=>validateRequest({...req,selection:{...req.selection,objective_evidence:{deaths:0,all_enemies_defeated:1}}}),/Invalid objective evidence/);
});
function store(initial=witness()){let state={value:structuredClone(initial),receipts:{},pending:null,commits:0},tail=Promise.resolve();const db={fail:false,serverDiamonds:125,serverStardust:0,tutorialEligible:false,
 treasureEnemyLevel:15,treasureDuration:10000,
 snapshot:()=>structuredClone(state),ack:()=>{state.receipts[state.pending].acknowledged=true;state.pending=null;},
 transaction:async f=>{let unlock;const next=new Promise(r=>unlock=r),prior=tail;tail=next;await prior;const before=structuredClone(state);
  try{return await f({lockPlayer:async p=>p===owner?{registered:true,native_owner:state.value.native_owner,diamonds:db.serverDiamonds}:null,
   receipt:async(p,k)=>state.receipts[k],pending:async()=>state.pending,
   verifyAndSeed:async(p,b,_owner,operation,reconcileQuestMaterials)=>{
    if(!db.savedItems){assert(same(state.value,b),'State changed');return;}
    assert(same({...state.value,items:b.items},b),'State changed');
    return gameplayItemBaseline(b.items,db.savedItems,true,operation,reconcileQuestMaterials);
   },completedRun:async(p,k)=>p===owner&&k===run?{...completed(),duration_ms:db.treasureDuration}:null,
   treasureClaim:async(p,k)=>Object.values(state.receipts).find(r=>r.player_id===p&&r.operation==='treasure'&&r.request.selection.run_id===k&&r.awards)?.awards.treasure,
   treasureLevel:async()=>({enemy_level:db.treasureEnemyLevel,clear_s_rank_time:20,clear_a_rank_time:30,clear_b_rank_time:40}),
   treasureGroups:async ids=>new Map(ids.map(id=>{
    const family=Math.floor(id/100);
    const item=family>=131?3000+family-130:1000+family-100;
    return [id,{contents:[{content_id:id*100+1,reward_type:1,reward_id:item,amount:id%100}]}];
   })),
   verifyExchangeFunds:async(p,offer)=>{assert.equal(p,owner);assert(db.serverStardust>=offer.cost.amount,'Not enough server-saved Stardust');},
   tutorialStrengthenEligible:async(p,id)=>p===owner&&db.tutorialEligible&&state.value.equipment.some(r=>r.id===id&&r.level===1)&&
    !Object.values(state.receipts).some(r=>r.awards?.tutorial_upgrade),
   saleMasters:async()=>new Map([[1100021,{id:1100021,base_selling_price:101}]]),
   questMasters:async()=>masters(),strengthenMasters:async()=>({equipment:{id:1100021,rarity:1,strengthen_item_group_id:11},
    prices:{rarity:1,strengthen_prices:Array.from({length:9},(_,i)=>({level:i+2,rarity:1,price:350*(i+1)}))},materials:{item_group_id:11,strenghten_items:[{level:2,master_item_id:1001,amount:1}]},maxLevel:10}),
   saveState:async(p,r)=>{state.value=structuredClone(r.after);++state.commits;},
   insertReceipt:async(p,r)=>{if(db.fail)throw Error('Simulated DB write failure');state.receipts[r.request_key]=structuredClone(r);state.pending=r.request_key;},
   insertCancellation:async(p,r)=>{state.receipts[r.request_key]=structuredClone({...r,acknowledged:true});}
  });}catch(e){state=before;throw e;}finally{unlock();}}
 };return db;}
test('the free Treasure Rank choice uses the quest enemy level and opens only once',async()=>{
 const req=request();
 req.selection.treasure_offer=true;
 const db=store(req.before);
 const options=()=>db.transaction(tx=>readTreasureOptions(tx,owner,run,questRandom));
 await assert.rejects(options(),/Saved quest clear/);
 const clear=await settleGameplay(db,owner,req,questRandom);
 await assert.rejects(options(),/Saved quest clear/);
 db.ack();
 const easy=await options();
 assert.deepEqual(await options(),easy);
 db.treasureEnemyLevel=0;
 assert.deepEqual(await options(),easy);
 assert.equal(new Set(easy.boxes.map(b=>b.master_reward_group_id)).size,3);
 assert(easy.boxes.every(b=>b.amount===3&&(b.item_id===3001||b.item_id>=1001&&b.item_id<=1006)));
 db.treasureEnemyLevel=30;
 assert((await options()).boxes.every(b=>b.item_id===3002||b.item_id>=1011&&b.item_id<=1016));
 db.treasureEnemyLevel=60;
 const hard=await options();
 assert(hard.boxes.every(b=>b.amount===3&&(b.item_id===3003||b.item_id>=1021&&b.item_id<=1026)));
 db.treasureDuration=25000;
 assert((await options()).boxes.every(b=>b.amount===2));
 db.treasureDuration=20000;
 assert.equal((await options()).clear_rank,2); // Original time comparison is strict.
 db.treasureDuration=10000;
 const claim={version:1,request_key:'00000000-0000-4000-8000-000000000003',operation:'treasure',
  before:clear.after,selection:{run_id:run,offset:1}};
 const abandoned={...claim,request_key:'00000000-0000-4000-8000-000000000005'};
 assert.equal((await cancelStrengthen(db,owner,abandoned)).cancelled,true);
 assert.equal((await settleGameplay(db,owner,abandoned,questRandom)).scope,'registered-gameplay-cancelled');
 const [opened,retry]=await Promise.all([settleGameplay(db,owner,claim,questRandom),settleGameplay(db,owner,claim,questRandom)]);
 assert.deepEqual(opened.awards.treasure,hard.boxes[1]);
 assert.equal(opened.after.items.find(row=>row.master_item_id===hard.boxes[1].item_id).amount,3);
 assert.deepEqual(opened.after.assignments,clear.after.assignments);
 assert.equal(opened.after.formation_digest,clear.after.formation_digest);
 assert.equal(retry.replayed,true);
 db.ack();
 await assert.rejects(settleGameplay(db,owner,{...claim,before:opened.after,
  request_key:'00000000-0000-4000-8000-000000000004',selection:{run_id:run,offset:2}},questRandom),/already opened/);
 assert.equal(db.snapshot().commits,2);
});
test('an earlier clear with an offline chest cannot claim another chest',async()=>{
 const req=request(),db=store(req.before);
 await settleGameplay(db,owner,req,questRandom);
 db.ack();
 await assert.rejects(db.transaction(tx=>readTreasureOptions(tx,owner,run,questRandom)),/with a treasure offer/);
});
test('a stale quest inventory recovers saved materials and credits the new drops once',async()=>{
 const req=request();req.selection.native_drops=[1010101];
 const db=store(req.before);
 db.savedItems=[{master_item_id:1001,amount:5},{master_item_id:1002,amount:4}];
 const submit=()=>settleGameplay(db,owner,req,questRandom);
 const [r,replay]=await Promise.all([submit(),submit()]);
 assert.deepEqual(r.before.items,[{master_item_id:1001,amount:2}]);
 assert.deepEqual(r.after.items,[{master_item_id:1001,amount:8},{master_item_id:1002,amount:4}]);
 assert.equal(replay.replayed,true);assert.equal(db.snapshot().commits,1);
 assert.throws(()=>gameplayItemBaseline(req.before.items,db.savedItems,true,'strengthen'),/Material balance changed/);
 assert.throws(()=>gameplayItemBaseline([{master_item_id:1001,amount:6}],db.savedItems,true,'quest'),/Material balance changed/);
});
test('a supported quest retry replaces an unsaved material with the saved inventory and awards once',async()=>{
 const req=request();req.before.items=[{master_item_id:50004,amount:1000}];req.selection.native_drops=[1010101];
 const db=store(req.before);
 db.savedItems=[{master_item_id:1001,amount:8},{master_item_id:3001,amount:5}];
 await assert.rejects(settleGameplay(db,owner,req,questRandom),/Material balance changed/);
 assert.throws(()=>gameplayItemBaseline(req.before.items,db.savedItems,true,'potion',true),/Material balance changed/);
 const submit=()=>settleGameplay(db,owner,req,questRandom,{reconcileQuestMaterials:true});
 const [r,replay]=await Promise.all([submit(),submit()]);
 assert.deepEqual(r.before.items,req.before.items);
 assert.deepEqual(r.reconciled_items,db.savedItems);
 assert.deepEqual(r.after.items,[{master_item_id:1001,amount:11},{master_item_id:3001,amount:5}]);
 assert.deepEqual(r.before.assignments,r.after.assignments);
 assert.deepEqual(replay,{...r,replayed:true});
 assert.equal(db.snapshot().commits,1);
});
test('original Iron Sword tutorial is free once, without changing the party or inventory balances',async()=>{
 const before=witness();before.equipment.push({...before.equipment[0],id:8});
 const req={version:1,request_key:run,operation:'strengthen',before,selection:{equipment_id:7,level:10,use_diamond:false}};
 const db=store(before);
 const submit=input=>settleGameplay(db,owner,input,questRandom);
 await assert.rejects(submit(req),/Not enough Col/);
 db.tutorialEligible=true;db.fail=true;
 await assert.rejects(submit(req),/Simulated DB write failure/);
 assert.deepEqual(db.snapshot().value,before);
 db.fail=false;
 const [r,replay]=await Promise.all([submit(req),submit(req)]);
 assert.equal(r.awards.tutorial_upgrade,true);
 assert.equal(r.native.new_level,10);assert.equal(r.native.gold_cost,0);
 assert.equal(r.after.gold,before.gold);assert.equal(r.after.diamond,before.diamond);
 assert.deepEqual(r.after.items,before.items);assert.deepEqual(r.after.assignments,before.assignments);
 assert.equal(r.after.formation_digest,before.formation_digest);
 assert.deepEqual(r.after.equipment,[{...before.equipment[0],level:10},before.equipment[1]]);
 assert.equal(replay.replayed,true);assert.equal(db.snapshot().commits,1);
 db.ack();
 await assert.rejects(submit({...req,request_key:'00000000-0000-4000-8000-000000000003',before:r.after,selection:{...req.selection,equipment_id:8}}),/Not enough Col/);
 assert.equal(db.snapshot().commits,1);
});
test('equipment sale uses the native level adjustment, protects equipped and favorite gear, and credits once',async()=>{
 const before=witness();
 before.equipment[0].favorite=false;
 before.equipment.push({...before.equipment[0],id:8,level:10},{...before.equipment[0],id:9},{...before.equipment[0],id:10,favorite:true});
 const db=store(before);
 const req={version:1,request_key:run,operation:'sell-equipment',before,selection:{equipment_ids:[8,9]}};
 const submit=ids=>settleGameplay(db,owner,{...req,selection:{equipment_ids:ids}},questRandom);
 await assert.rejects(submit([7]),/unequipped and unfavorited/);
 await assert.rejects(submit([8,8]),/Invalid equipment sale selection/);
 await assert.rejects(submit([10]),/unequipped and unfavorited/);
 await assert.rejects(submit([11]),/unequipped and unfavorited/);
 db.fail=true;
 await assert.rejects(submit([8,9]),/Simulated DB write failure/);
 assert.deepEqual(db.snapshot().value,before);
 db.fail=false;
 const [r,replay]=await Promise.all([submit([8,9]),submit([8,9])]);
 assert.deepEqual(r.native,{sold:['8','9'],totalGold:247});
 assert.equal(r.after.gold,1247);assert.equal(r.after.diamond,before.diamond);
 assert.deepEqual(r.after.equipment,[before.equipment[0],before.equipment[3]]);
 assert.deepEqual(r.after.assignments,before.assignments);assert.deepEqual(r.after.items,before.items);
 assert.equal(r.after.formation_digest,before.formation_digest);
 assert.equal(replay.replayed,true);assert.equal(db.snapshot().commits,1);
});
test('evolution spends the native recipe once and keeps the base identity and formation',async()=>{
 const before=witness();before.gold=10000;before.items=[{master_item_id:10002,amount:1}];
 const base={id:7,master_equipment_id:3101662,level:20,favorite:true};
 before.equipment=[base,{...base,id:8,level:1,favorite:false},{...base,id:9,level:1}];
 const request={version:1,request_key:run,operation:'evolve-equipment',before,selection:{equipment_id:7,
  material_equipment:[8],material_item:[{master_item_id:10002,amount:1}],use_diamond:false}};
 const equipment={id:3101662,category:3,type:31,rarity:2,max_rarity:4,evolution_master_equipment_id:3101663,f022:0};
 const original={equipment,target:{...equipment,id:3101663,rarity:3},price:{rarity:2,price:8640},maxLevel:20,
  items:new Map([[10002,{master_item_id:10002,f001:10,value:2,f011:0}]])};
 const db=store(before),transaction=db.transaction;
 db.transaction=fn=>transaction(tx=>fn({...tx,evolutionMasters:async()=>original}));
 const submit=()=>settleGameplay(db,owner,request,questRandom);
 const verify=(selection={},witness={},masters={})=>planEquipmentEvolution({...request,selection:{...request.selection,...selection},before:{...before,...witness}},{...original,...masters});
 assert.throws(()=>verify({material_equipment:[9]}),/unfavorited/);
 assert.throws(()=>verify({},{assignments:[{character_id:96,equipment:[7,8,0]}]}),/unequipped/);
 assert.throws(()=>verify({material_equipment:[7]}),/Invalid equipment evolution selection/);
 assert.throws(()=>verify({material_equipment:[]}),/Incorrect number/);
 assert.throws(()=>verify({},{gold:8639}),/Not enough Col/);
 assert.throws(()=>verify({},{items:[]}),/Not enough upgrade materials/);
 assert.throws(()=>verify({},{},{maxLevel:21}),/maximum level/);
 assert.throws(()=>verify({},{},{items:new Map([[10002,{...original.items.get(10002),f011:1}]])}),/Ingot is incompatible/);
 assert.throws(()=>verify({use_diamond:true}),/Invalid equipment evolution selection/);
 db.fail=true;await assert.rejects(submit(),/Simulated DB write failure/);assert.deepEqual(db.snapshot().value,before);
 db.fail=false;
 const [receipt,replay]=await Promise.all([submit(),submit()]);
 assert.equal(receipt.after.gold,1360);assert.equal(receipt.after.diamond,125);
 assert.deepEqual(receipt.after.equipment,[{...base,master_equipment_id:3101663,level:1},before.equipment[2]]);
 assert.deepEqual(receipt.after.items,[]);assert.deepEqual(receipt.native,{gold_cost:8640,remain_items:{master_item_id:10002,amount:0}});
 assert.deepEqual(receipt.after.assignments,before.assignments);assert.equal(receipt.after.formation_digest,before.formation_digest);
 assert.equal(replay.replayed,true);assert.equal(db.snapshot().commits,1);
});
test('quest settles original EXP/Col/items together without replacing party or assignments',async()=>{
 const db=store(),req=request(),before=structuredClone(req),r=await settleGameplay(db,owner,req,()=>()=>0);
 assert.equal(r.after.gold,1297);assert.equal(r.after.diamond,125);assert.equal(r.after.characters[0].level,2);assert.equal(r.after.characters[0].exp,0);
 assert.equal(r.after.items[0].amount,5);assert.deepEqual(r.after.equipment,req.before.equipment);assert.deepEqual(r.after.assignments,req.before.assignments);assert.deepEqual(req,before);
 assert.equal(db.snapshot().commits,1);assert.equal(r.formation_changes,false);
});
test('observed drops settle their exact eligible contents once without another roll',async()=>{
 const req=request(),fixture=masters(),db=store();
 req.selection.native_drops=[1010201,1010202,1010203,1010201,9999999];
 fixture.rewards.get(10102).contents.push({content_id:1010202,reward_type:4,reward_id:0,amount:20},
  {content_id:1010203,reward_type:9,reward_id:900730,amount:50},
  {content_id:1010204,reward_type:1,reward_id:1001,amount:3});
 const transaction=db.transaction;db.transaction=f=>transaction(tx=>f({...tx,questMasters:async()=>fixture}));
 const settle=()=>settleGameplay(db,owner,req,()=>()=>{throw Error('Native evidence must not roll');});
 const [first,replay]=await Promise.all([settle(),settle()]);
 assert.equal(db.snapshot().commits,1);
 assert.equal(first.after.gold,1317);
 assert.deepEqual(first.after.items,req.before.items);
 assert.deepEqual(first.after.assignments,req.before.assignments);
 assert.deepEqual(first.awards.chests.flatMap(row=>row.contents.map(content=>content.content_id)),[1010201,1010202]);
 assert.deepEqual(first.awards.unresolved.map(row=>row.reason),['native-drop-exceeds-eligible-buckets','native-drop-not-in-defeated-enemy-pool','unrecovered-reward-definition-or-type']);
 assert.equal(first.after.equipment[1].master_equipment_id,1100031);
 assert.deepEqual(replay.after,first.after);
});
test('different observed groups can share a bucket but repeats require an eligible encounter',()=>{
 const req=request(),fixture=masters(),stage=fixture.stages[0];
 req.selection.defeated.push({stage_id:stage.id,enemy_id:2});
 req.selection.native_drops=[1010101,1010201,1010101,1010201];
 stage.f009.push({difficulty:1,local_enemy_id:2,enemy_id:1020098,drop_id:2},{difficulty:2,local_enemy_id:3,enemy_id:1020097,drop_id:1});
 fixture.drops.set(2,{id:2,contents:[{f001:[{reward_group_id:10101,drop_rate:10000}]}]});
 const plan=()=>planQuest(req,completed(),fixture,()=>{throw Error('Native evidence must not roll');});
 const result=plan();
 assert.deepEqual(result.awards.chests.map(row=>[row.local_enemy_id,row.reward_group_id]),[[1,10101],[1,10102],[2,10101]]);
 assert.deepEqual(result.awards.unresolved,[{reward_group_id:10102,reason:'native-drop-exceeds-eligible-buckets'}]);
 req.selection.defeated=[{stage_id:stage.id,enemy_id:3}];
 assert.equal(plan().awards.chests.length,0);
 req.selection.native_drops=[];
 assert.equal(plan().awards.chests.length,0);
 req.selection.native_drops=[false];
 assert.throws(plan,/Invalid native drop evidence/);
});
test('all observed groups from a nine-enemy run settle with their original quantities',()=>{
 const req=request(),fixture=masters(),stage=fixture.stages[0];
 const pools=[[2,6,6,2],[1,2,6,1],[3,1,11,1]];
 req.selection.defeated=[];
 req.selection.native_drops=[];
 stage.f009=[];
 for(const [dropId,enemies,groups,amount] of pools){
  const contents=[{f001:[]}];
  fixture.drops.set(dropId,{id:dropId,contents});
  const ids=[];
  for(let n=1;n<=groups;++n){
   const group=dropId*100+n,content=group*100+1;
   contents[0].f001.push({reward_group_id:group,drop_rate:500});
   fixture.rewards.set(group,{group_id:group,contents:[{content_id:content,reward_type:1,reward_id:1001,amount}]});
   ids.push(content);
  }
  for(let n=0;n<enemies;++n){
   const enemy=stage.f009.length+1;
   stage.f009.push({difficulty:1,local_enemy_id:enemy,drop_id:dropId});
   req.selection.defeated.push({stage_id:stage.id,enemy_id:enemy});
   req.selection.native_drops.push(...ids);
  }
 }
 const result=planQuest(req,completed(),fixture,()=>{throw Error('Native evidence must not roll');});
 assert.equal(result.awards.chests.length,59);
 assert.equal(result.after.items[0].amount-req.before.items[0].amount,95);
 assert.deepEqual(result.awards.unresolved,[]);
});
test('unverified limit-break EXP does not block other party members or drop delivery',async()=>{
 const req=request(),unverified=req.before.characters[0];
 unverified.limit_break=1;
 req.before.characters.push({id:97,master_character_id:11002,level:1,exp:0,max_exp:0,limit_break:0});
 req.selection.party.push(97);
 req.before.assignments.push({character_id:97,equipment:[0,0,0]});
 const fixture=masters();
 fixture.characters.set(11002,{id:11002,rarity:1});
 const db=store(req.before);
 const transaction=db.transaction;
 db.transaction=f=>transaction(tx=>f({...tx,questMasters:async()=>fixture}));
 const settle=()=>settleGameplay(db,owner,req,()=>()=>0);
 const [first,replay]=await Promise.all([settle(),settle()]);
 assert.equal(first.after.items[0].amount,5);
 assert.equal(first.after.gold,1297);
 assert.deepEqual(first.after.characters[0],unverified);
 assert.equal(first.after.characters[1].level,2);
 assert.deepEqual(first.awards.unresolved,[{character_id:11001,reason:'limit-break-exp-cap-unverified'}]);
 assert.deepEqual(replay.after,first.after);
 assert.equal(db.snapshot().commits,1);
});
test('exchange uses the pinned price once and preserves the party on concurrent retries',async()=>{
 const req={version:1,request_key:run,operation:'exchange',before:witness(),selection:{offer_id:12004}};
 req.before.items.push({master_item_id:12004,amount:5},{master_item_id:13002,amount:100});
 const db=store(req.before);db.serverStardust=100;
 const settle=()=>settleGameplay(db,owner,req,()=>{throw Error('Exchange must not roll');});
 const results=await Promise.all([settle(),settle()]);
 assert.equal(db.snapshot().commits,1);
 assert.equal(results.filter(result=>result.replayed).length,1);
 assert.deepEqual(results[0].after,{...req.before,items:[{master_item_id:1001,amount:2},{master_item_id:12004,amount:15}]});
 assert.equal((await cancelStrengthen(db,owner,req)).cancelled,false);
});
test('exchange rejects fabricated Stardust and rolls back a failed receipt',async()=>{
 const req={version:1,request_key:run,operation:'exchange',before:witness(),selection:{offer_id:12004}};
 req.before.items.push({master_item_id:13002,amount:100});
 const db=store(req.before),initial=db.snapshot();
 await assert.rejects(settleGameplay(db,owner,req),/server-saved Stardust/);
 assert.deepEqual(db.snapshot(),initial);
 db.serverStardust=100;db.fail=true;
 await assert.rejects(settleGameplay(db,owner,req),/Simulated DB write failure/);
 assert.deepEqual(db.snapshot(),initial);
});
test('quest receipt retains a newer server wallet and retries never remove its existing credit',async()=>{
 const db=store();db.serverDiamonds=137;const req=request();
 const first=await settleGameplay(db,owner,req,()=>()=>0);assert.equal(first.before.diamond,125);assert.equal(first.after.diamond,137);
 const replay=await settleGameplay(db,owner,req,()=>()=>0);assert.equal(replay.after.diamond,137);assert.equal(db.snapshot().commits,1);
 assert.deepEqual(first.after.assignments,first.before.assignments);
});
test('acknowledged quest replay accepts its grown checkpoint without applying or rolling again',async()=>{
 const db=store(),req=request();let rolls=0;const first=await settleGameplay(db,owner,req,()=>()=>{++rolls;return 0;});db.ack();
 const resumed=structuredClone(req);resumed.before=structuredClone(first.after);
 const replay=await settleGameplay(db,owner,resumed,()=>()=>{++rolls;return 0;});assert.equal(replay.acknowledged,true);assert.equal(replay.replayed,true);
 assert.deepEqual(replay.request,req);assert.equal(rolls,1);assert.equal(db.snapshot().commits,1);
 resumed.selection.defeated=[];await assert.rejects(settleGameplay(db,owner,resumed,()=>()=>0));
});
test('cancelled strengthening cannot consume materials through a late or repeated request',async()=>{
 const db=store(),req={version:1,request_key:run,operation:'strengthen',before:witness(),selection:{equipment_id:7,level:2,use_diamond:false}};
 const before=db.snapshot().value;assert.equal((await cancelStrengthen(db,owner,req)).cancelled,true);
 assert.equal((await cancelStrengthen(db,owner,req)).cancelled,true);
 const late=await settleGameplay(db,owner,req,()=>()=>0);assert.equal(late.scope,'registered-gameplay-cancelled');
 assert.deepEqual(db.snapshot().value,before);assert.equal(db.snapshot().commits,0);assert.equal(db.snapshot().pending,null);
 await assert.rejects(cancelStrengthen(db,owner,request()));
});
test('lost strengthening reply retains committed delivery instead of cancelling it',async()=>{
 const db=store(),req={version:1,request_key:run,operation:'strengthen',before:witness(),selection:{equipment_id:7,level:2,use_diamond:false}};
 await settleGameplay(db,owner,req,()=>()=>0);assert.equal((await cancelStrengthen(db,owner,req)).cancelled,false);
 assert.equal(db.snapshot().commits,1);assert.equal(db.snapshot().pending,run);assert.equal(db.snapshot().value.gold,650);
});
test('concurrent retries reuse one receipt without another roll or award',async()=>{
 const db=store();let rolls=0;const result=await Promise.all(Array.from({length:8},()=>settleGameplay(db,owner,request(),()=>()=>{++rolls;return 0;})));
 assert.equal(rolls,1);assert.equal(db.snapshot().commits,1);assert.equal(result.filter(r=>r.replayed===false).length,1);
 const changed=request();changed.selection.party=[];await assert.rejects(settleGameplay(db,owner,changed,()=>()=>0));
 const alter=request();alter.selection.defeated=[];await assert.rejects(settleGameplay(db,owner,alter,()=>()=>0));
});
test('receipt write failure rolls back all balances and levels',async()=>{
 const db=store(),before=db.snapshot();db.fail=true;await assert.rejects(settleGameplay(db,owner,request(),()=>()=>0));assert.deepEqual(db.snapshot(),before);
 db.fail=false;await settleGameplay(db,owner,request(),()=>()=>0);assert.equal(db.snapshot().commits,1);
});
test('owner mismatch and unowned party do not mutate',async()=>{
 const db=store(),before=db.snapshot();await assert.rejects(settleGameplay(db,'00000000-0000-4000-8000-000000000003',request(),()=>()=>0));
 const req=request();req.selection.party=[1000];assert.throws(()=>validateRequest(req));
 assert.deepEqual(db.snapshot(),before);
});
test('equipment drops allocate beyond retired IDs and preserve favorite equipped gear',()=>{
 const r=planQuest(request(),completed(),masters(),()=>5000);assert.equal(r.after.equipment[1].id,103);assert.equal(r.after.equipment[1].master_equipment_id,1100031);assert.equal(r.after.equipment[0].favorite,true);
 const req=request();req.before.capacity=1;assert.throws(()=>planQuest(req,completed(),masters(),()=>5000));
});
test('private per-run rolls are reproducible and bounded across rollback retries',()=>{
 const a=questRandom(completed()),b=questRandom(completed());for(let i=0;i<100;++i){const bound=i%3===0?1:10000,x=a(bound);assert(x>=0&&x<bound);assert.equal(x,b(bound));}
 assert.throws(()=>questRandom({...completed(),drop_seed:null}));assert.throws(()=>a(0));
});
test('failed quest awards nothing and never rolls drops',()=>{
 const r=planQuest(request(),{...completed(),outcome:'failed'},masters(),()=>{throw Error('No failed-run roll');});assert.deepEqual(r.after,r.before);assert.equal(r.awards.gold,0);
});
test('material strengthening debits exact cost, updates original gear and keeps assignments',async()=>{
 const db=store(),req={version:1,request_key:run,operation:'strengthen',before:witness(),selection:{equipment_id:7,level:2,use_diamond:false}};
 const r=await settleGameplay(db,owner,req,()=>()=>0);assert.equal(r.after.gold,650);assert.equal(r.after.items[0].amount,1);assert.equal(r.after.equipment[0].level,2);assert.equal(r.native.new_level,2);assert.deepEqual(r.after.assignments,r.before.assignments);
 await settleGameplay(db,owner,req,()=>()=>{throw Error('Upgrade must not roll');});assert.equal(db.snapshot().commits,1);
});
test('new operation waits for the previous native checkpoint acknowledgement',async()=>{
 const db=store(),r=await settleGameplay(db,owner,request(),()=>()=>0);
 const req={version:1,request_key:'00000000-0000-4000-8000-000000000003',operation:'strengthen',before:r.after,selection:{equipment_id:7,level:2,use_diamond:false}};
 await assert.rejects(settleGameplay(db,owner,req,()=>()=>0));db.ack();await settleGameplay(db,owner,req,()=>()=>0);assert.equal(db.snapshot().commits,2);
});

test('EXP potion pays one inventory debit across multiple owned characters and replays once',async()=>{
 const before=witness();
 before.characters.push({...before.characters[0],id:97,master_character_id:12001},{...before.characters[0],id:98,master_character_id:12002});
 before.assignments.push({character_id:97,equipment:[0,0,0]},{character_id:98,equipment:[0,0,0]});
 before.items.push({master_item_id:3001,amount:2});
 const req={version:1,request_key:run,operation:'potion',before,selection:{item_id:3001,consumption:[{character_id:96,amount:1},{character_id:97,amount:1}]}};
 const model={...masters(),potion:{master_item_id:3001,f001:3,item_type:10,value:310}};
 model.characters.set(12001,{id:12001,rarity:1});
 const db=store(before),tx=db.transaction;
 db.transaction=fn=>tx(ops=>fn({...ops,potionMasters:async()=>model}));
 const execute=()=>settleGameplay(db,owner,req,questRandom);
 db.fail=true;await assert.rejects(execute(),/Simulated DB write failure/);assert.deepEqual(db.snapshot().value,before);
 db.fail=false;const [r,replay]=await Promise.all([execute(),execute()]);
 assert.equal(replay.replayed,true);assert.equal(db.snapshot().commits,1);
 assert.deepEqual(r.native,{characters:[{character_id:96,level:3,exp:0,max_exp:0},{character_id:97,level:3,exp:0,max_exp:0}],item:{master_item_id:3001,amount:0}});
 assert.deepEqual(r.after.characters[2],before.characters[2]);assert.deepEqual(r.after.items,[before.items[0]]);
 for(const key of ['formation_digest','assignments','equipment','gold','diamond'])assert.deepEqual(r.after[key],before[key]);
 assert.throws(()=>planPotion({...req,selection:{...req.selection,consumption:[{character_id:96,amount:3}]}},model),/Not enough upgrade materials/);
 assert.throws(()=>planPotion({...req,selection:{...req.selection,consumption:[{character_id:96,amount:1},{character_id:96,amount:1}]}},model),/Invalid EXP potion selection/);
});

test('skill-slot claim consumes the original fixed materials and one selected alternative',async()=>{
 const before=witness();before.slot_skill={character_id:96,slot:1,master_slot_skill_id:11001,level:0,max_level:10};
 before.items=[{master_item_id:1001,amount:2},{master_item_id:12001,amount:1},{master_item_id:12002,amount:3}];
 const req={version:1,request_key:run,operation:'skill-slot',before,selection:{character_id:96,slot:1,choose_master_item_id:12001}};
 const model={slots:{id:11001,slot_skills:[{index:1,skill:11001,max_level:10}]},savedLevel:0,skill:{slot_skill_id:11001,levels:[{
  level:1,required_character_rarity:0,f011:0,f013:0,f014:0,
  required_consumables:[{item_id:1001,amount:1,selectable:0},{item_id:12001,amount:1,selectable:1},{item_id:12002,amount:2,selectable:1}]
 }]}};
 assert.throws(()=>planSkillSlot(req,model,1),/Owned skill slot or level changed/);
 assert.throws(()=>planSkillSlot({...req,selection:{...req.selection,choose_master_item_id:0}},model,0),/Select an original slot material/);
 const db=store(before),tx=db.transaction;
 db.transaction=fn=>tx(ops=>fn({...ops,skillSlotMasters:async()=>model}));
 const submit=()=>settleGameplay(db,owner,req,questRandom);
 const [r,replay]=await Promise.all([submit(),submit()]);
 assert.equal(replay.replayed,true);assert.equal(db.snapshot().commits,1);
 assert.deepEqual(r.after.slot_skill,{...before.slot_skill,level:1});
 assert.deepEqual(r.native.data,{character_id:96,slot:1,level:1,item:[{master_item_id:1001,amount:1},{master_item_id:12001,amount:1}]});
 assert.deepEqual(r.after.items,[{master_item_id:1001,amount:1},before.items[2]]);
 for(const key of ['formation_digest','assignments','characters','equipment','gold','diamond'])assert.deepEqual(r.after[key],before[key]);
});
