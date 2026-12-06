import {integer,need,validateWitness} from './contract.mjs';
import {GAMEPLAY_POLICY} from '../_shared/gameplay_economy.mjs';

// Reconstructed tiers using original reward groups and their native item art.
const bands = [
 {minimum:1, groups:[101,102,103,104,105,106,131]},
 {minimum:30, groups:[111,112,113,114,115,116,132]},
 {minimum:60, groups:[121,122,123,124,125,126,133]},
];

export async function readTreasureOptions(tx,player,runID,randomForRun) {
 const run=await tx.completedRun(player,runID);
 const clear=await tx.receipt(player,runID);
 // Earlier clients already offered an offline chest for their results.
 const selection=clear?.request?.selection;
 need(run?.player_id===player&&run.outcome==='success'&&clear?.acknowledged&&
  clear.operation==='quest'&&selection?.run_id===runID&&selection.treasure_offer===true,'Saved quest clear with a treasure offer required');
 const level=await tx.treasureLevel(run);
 const {enemy_level:enemyLevel=0,clear_s_rank_time:s=0,clear_a_rank_time:a=0,clear_b_rank_time:b=0,f017:timeMode}=level;
 const countdown=timeMode===2;
 need(integer(enemyLevel,0)&&[s,a,b].every(time=>integer(time,0))&&integer(run.duration_ms,1),'Treasure Rank unavailable');
 const seconds=run.duration_ms/1000;
 const meets=time=>countdown?180-seconds>time:seconds<time;
 const clearRank=meets(s)?1:meets(a)?2:meets(b)?3:4;
 const quantity=clearRank===1?3:clearRank===2?2:1;
 const groups=[...(bands.findLast(band=>enemyLevel>=band.minimum)??bands[0]).groups];
 const random=randomForRun(run,'treasure');
 const selected=Array.from({length:3},()=>groups.splice(random(groups.length),1)[0]*100+quantity);
 const rewards=await tx.treasureGroups(selected);
 const boxes=selected.map((group,offset)=>{
  const contents=rewards.get(group)?.contents;
  need(contents?.length===1&&contents[0].reward_type===1&&contents[0].amount===quantity&&
   integer(contents[0].reward_id,1)&&integer(contents[0].content_id,1),'Original treasure group unavailable');
  return {offset,master_reward_group_id:group,content_id:contents[0].content_id,
   item_id:contents[0].reward_id,amount:quantity};
 });
 return {clear_rank:clearRank,boxes};
}

export function planTreasure(request,options,startingItems=request.before.items) {
 const before=request.before,after=structuredClone(before);
 const reward=options.boxes[request.selection.offset];
 const items=new Map(startingItems.map(row=>[row.master_item_id,row.amount]));
 items.set(reward.item_id,(items.get(reward.item_id)??0)+reward.amount);
 after.items=[...items].sort((a,b)=>a[0]-b[0]).map(([master_item_id,amount])=>({master_item_id,amount}));
 validateWitness(after);
 return {before,after,awards:{treasure:reward},policy:GAMEPLAY_POLICY};
}
