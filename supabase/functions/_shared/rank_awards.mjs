import {beginRankState,advanceRank,validateRankState,RANK_POLICY} from './reconstructed_rank.mjs';
const uuid=x=>typeof x==='string'&&/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/.test(x);
const need=(ok,message)=>{if(!ok)throw Error(message);};
// SERVER core, not an HTTP endpoint. The adapter must lock the existing player
// and atomically store state + receipt. The authenticated run service supplies
// a frozen original-master award; client completion bodies cannot supply EXP.
// This is deliberately not connected to first-clear callbacks: replaying a quest
// and retrying its completion are different operations and require run identity.
export async function settleRunRank(store,player,run,completion,master){
 need(uuid(player)&&uuid(run),'Invalid run owner');
 need(completion&&Object.keys(completion).sort().join(',')==='duration_ms,outcome'&&['success','failed','give_up'].includes(completion.outcome)&&
  Number.isSafeInteger(completion.duration_ms)&&completion.duration_ms>=(completion.outcome==='success'?1:0)&&completion.duration_ms<=86400000,'Invalid completion');
 need(master&&master.source==='original-quest-level'&&master.sha256==='a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc'&&
  Number.isSafeInteger(master.quest_id)&&master.quest_id>0&&Number.isSafeInteger(master.difficulty)&&master.difficulty>0&&master.difficulty<=255&&
  Number.isSafeInteger(master.rank_exp)&&master.rank_exp>=0&&master.rank_exp<=1000000000,'Missing original rank reward');
 const identity={quest_id:master.quest_id,difficulty:master.difficulty,outcome:completion.outcome,duration_ms:completion.duration_ms};
 return store.transaction(async tx=>{
  // Lock order is player -> existing run membership -> rank receipt. The actual
  // adapter must verify this run belongs to this player and genuinely started.
  const existing=await tx.lockPlayer(player);need(existing,'Player unavailable');
  need(await tx.hasStartedRun(player,run,master.quest_id,master.difficulty),'Started owned run required');
  const receipt=await tx.readRankReceipt(player,run);
  if(receipt){
   need(Object.keys(identity).every(k=>receipt.identity[k]===identity[k])&&receipt.master_rank_exp===master.rank_exp&&receipt.policy===RANK_POLICY,'Completion retry changed');
   return {...receipt,replayed:true};
  }
  let state=await tx.readRankState(player);
  if(state)validateRankState(state);else state=beginRankState(existing.rank,existing.rank_exp);
  need(state.rank>=existing.rank,'Existing rank must not be downgraded');
  const award=completion.outcome==='success'?master.rank_exp:0;
  const next=advanceRank(state,award);
  const result={policy:RANK_POLICY,player_id:player,run_id:run,identity,master_rank_exp:master.rank_exp,awarded:award,rank_before:state.rank,rank_after:next.rank,exp_into_rank:next.exp_into_rank,formation_changes:false};
  // Failed/Give Up runs get an immutable zero-award receipt but never enroll
  // the player in a new policy or write their progression state.
  if(completion.outcome==='success')await tx.writeRankState(player,next);
  await tx.insertRankReceipt(player,run,result);
  return {...result,replayed:false};
 });
}
