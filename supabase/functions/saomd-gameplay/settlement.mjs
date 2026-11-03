import {need,validateRequest,same,planQuest,planStrengthen} from './contract.mjs';
// Adapter transactions must lock the existing player first. Receipt, balances
// and growth commit together; a lost HTTP reply never causes a second roll.
export async function settleGameplay(store,player,input,randomForRun){
 const request=validateRequest(input);
 return store.transaction(async tx=>{
  const owner=await tx.lockPlayer(player);need(owner?.registered&&owner.native_owner===request.before.native_owner,'Owned native account required');
  const old=await tx.receipt(player,request.request_key);
  if(old){need(same(old.request,request),'Saved gameplay request changed');return {...old,replayed:true};}
  need(!await tx.pending(player),'Previous reward delivery is pending');
  await tx.verifyAndSeed(player,request.before,owner);
  let plan;
  if(request.operation==='quest'){
   const run=await tx.completedRun(player,request.selection.run_id);need(run?.player_id===player,'Completed owned quest required');
   const master=await tx.questMasters(run,request);plan=planQuest(request,run,master,randomForRun(run));
  }else plan=planStrengthen(request,await tx.strengthenMasters(request));
  const receipt={version:1,build:555,scope:'registered-gameplay-reply',player_id:player,request_key:request.request_key,
   operation:request.operation,request,...plan,formation_changes:false};
  need(receipt.before.formation_digest===receipt.after.formation_digest&&same(receipt.before.assignments,receipt.after.assignments),'Gameplay must preserve formations and assignments');
  await tx.saveState(player,receipt);await tx.insertReceipt(player,receipt);
  return {...receipt,replayed:false};
 });
}
// Freeze a failed strengthening key before releasing the local journal. A late
// HTTP request with that key can never consume materials after cancellation.
// Committed rewards are never cancelled, even when their HTTP reply was lost.
export async function cancelStrengthen(store,player,input){
 const request=validateRequest(input);need(request.operation==='strengthen','Only strengthening may be cancelled');
 return store.transaction(async tx=>{
  const owner=await tx.lockPlayer(player);need(owner?.registered&&owner.native_owner===request.before.native_owner,'Owned native account required');
  const old=await tx.receipt(player,request.request_key);if(old)need(same(old.request,request),'Saved gameplay request changed');
  const cancelled=!old||old.scope==='registered-gameplay-cancelled';
  if(!old)await tx.insertCancellation(player,{version:1,build:555,scope:'registered-gameplay-cancelled',player_id:player,request_key:request.request_key,operation:'strengthen',request,cancelled:true});
  return {version:1,build:555,scope:'registered-gameplay-cancelled',player_id:player,request_key:request.request_key,cancelled};
 });
}
