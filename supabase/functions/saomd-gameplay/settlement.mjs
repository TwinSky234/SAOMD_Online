import {need,validateRequest,same,planQuest,planStrengthen,isTutorialStrengthen,planEquipmentSale,planEquipmentEvolution} from './contract.mjs';
import {planPotion,planSkillSlot} from './character-upgrade.mjs';
import {planAbility} from './ability.mjs';
import {planExchange} from './exchange.mjs';
// Adapter transactions must lock the existing player first. Receipt, balances
// and growth commit together; a lost HTTP reply never causes a second roll.
export async function settleGameplay(store,player,input,randomForRun){
 const request=validateRequest(input);
 return store.transaction(async tx=>{
  const owner=await tx.lockPlayer(player);need(owner?.registered&&owner.native_owner===request.before.native_owner,'Owned native account required');
  const old=await tx.receipt(player,request.request_key);
  if(old){
   const acknowledgedQuest=old.acknowledged&&old.operation==='quest'&&request.operation==='quest'&&
    old.request.before.native_owner===request.before.native_owner&&same(old.request.selection,request.selection);
   // After native acknowledgement its local request file is retired. The rank
   // journal may still retry this same completed run with the now-grown native
   // snapshot. Return the old acknowledged receipt read-only; never award again.
   need(same(old.request,request)||acknowledgedQuest,'Saved gameplay request changed');return {...old,replayed:true};
  }
  need(!await tx.pending(player),'Previous reward delivery is pending');
  const startingItems=await tx.verifyAndSeed(player,request.before,owner,request.operation);
  let plan;
  if(request.operation==='quest'){
   const run=await tx.completedRun(player,request.selection.run_id);need(run?.player_id===player,'Completed owned quest required');
   const master=await tx.questMasters(run,request);plan=planQuest(request,run,master,randomForRun(run),startingItems);
   // Quest settlement only credits diamonds. Native UI snapshots may predate
   // an objective/gift credit, so retain the locked server balance and add only
   // this receipt's chest delta. Never treat a stale native wallet as a debit.
   if(Number.isSafeInteger(owner.diamonds)){
    const diamond=owner.diamonds+plan.awards.diamond;need(diamond>=0&&diamond<=2147483647,'Reward wallet overflow');plan.after.diamond=diamond;
   }
  }else if(request.operation==='ability'){const model=await tx.abilityMasters(request,player);plan=planAbility(request,model.masters,model.state);}
  else if(request.operation==='exchange'){
   plan=planExchange(request);
   await tx.verifyExchangeFunds(player,plan.awards.offer);
  }
  else if(request.operation==='sell-equipment')plan=planEquipmentSale(request,await tx.saleMasters(request));
  else if(request.operation==='evolve-equipment')plan=planEquipmentEvolution(request,await tx.evolutionMasters(request));
  else if(request.operation==='potion')plan=planPotion(request,await tx.potionMasters(request));
  else if(request.operation==='skill-slot'){const model=await tx.skillSlotMasters(player,request);plan=planSkillSlot(request,model,model.savedLevel);}
  else {
   const masters=await tx.strengthenMasters(request);
   const tutorial=isTutorialStrengthen(request)&&await tx.tutorialStrengthenEligible(player,request.selection.equipment_id);
   plan=planStrengthen(request,masters,tutorial);
  }
  const receipt={version:1,build:555,scope:'registered-gameplay-reply',player_id:player,request_key:request.request_key,
   operation:request.operation,request,...plan,formation_changes:false};
  need(receipt.before.formation_digest===receipt.after.formation_digest&&same(receipt.before.assignments,receipt.after.assignments),'Gameplay must preserve formations and assignments');
  await tx.saveState(player,receipt,owner);await tx.insertReceipt(player,receipt);
  return {...receipt,replayed:false};
 });
}
// Freeze a failed strengthening key before releasing the local journal. A late
// HTTP request with that key can never consume materials after cancellation.
// Committed rewards are never cancelled, even when their HTTP reply was lost.
export async function cancelStrengthen(store,player,input){
 const request=validateRequest(input);need(['strengthen','ability','exchange','sell-equipment','evolve-equipment','potion','skill-slot'].includes(request.operation),'Only uncommitted inventory operations may be cancelled');
 return store.transaction(async tx=>{
  const owner=await tx.lockPlayer(player);need(owner?.registered&&owner.native_owner===request.before.native_owner,'Owned native account required');
  const old=await tx.receipt(player,request.request_key);if(old)need(same(old.request,request),'Saved gameplay request changed');
  const cancelled=!old||old.scope==='registered-gameplay-cancelled';
  if(!old)await tx.insertCancellation(player,{version:1,build:555,scope:'registered-gameplay-cancelled',player_id:player,request_key:request.request_key,operation:request.operation,request,cancelled:true});
  return {version:1,build:555,scope:'registered-gameplay-cancelled',player_id:player,request_key:request.request_key,cancelled};
 });
}
