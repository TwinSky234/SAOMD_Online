// Unrouted candidate: a trusted service supplies the verified manifest, not the client.
// db.transaction()/query() use bound parameters. There are no formation writes.
import {validateRunManifest,validateFormationSnapshot,validateCompletion} from './contract.mjs';
const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/.test(v);
const requireValue=(ok,why)=>{if(!ok)throw Error(why);};
const canonical=v=>JSON.stringify(v,(_k,x)=>x&&typeof x==='object'&&!Array.isArray(x)?Object.fromEntries(Object.keys(x).sort().map(k=>[k,x[k]])):x);
const rows=async(db,sql,args=[])=> (await db.query(sql,args)).rows;
async function runFor(db,id,user,session){
 requireValue(uuid(id)&&uuid(user)&&uuid(session),'Invalid run identity');
 const r=(await rows(db,'select * from saomd.quest_runs_v88 where id=$1 for update',[id]))[0];
 requireValue(r,'Run unavailable');
 const m=(await rows(db,'select * from saomd.quest_run_members_v88 where run_id=$1 and player_id=$2 and session_id=$3',[id,user,session]))[0];
 requireValue(m,'Run membership required');return {r,m};
}
async function checkOwned(db,user,snapshot){
 const owned=await rows(db,'select native_id from saomd.inventory where player_id=$1',[user]);
 const ids=new Set(owned.map(x=>x.native_id));requireValue(snapshot.members.every(id=>id===0||ids.has(id)),'Formation contains unowned character');
}
export async function prepareRun(db,user,request,manifest){
 requireValue(uuid(user)&&request&&Object.keys(request).sort().join(',')==='request_key,room_number,session_id'&&uuid(request.session_id)&&/^[0-9]{5}$/.test(request.room_number)&&typeof request.request_key==='string'&&/^[A-Za-z0-9_-]{8,100}$/.test(request.request_key),'Invalid preparation');
 const plan=validateRunManifest(manifest);
 return db.transaction(async tx=>{
  await rows(tx,'select pg_advisory_xact_lock(hashtextextended($1,0))',['quest-run:'+user+':'+request.request_key]);
  const old=(await rows(tx,'select * from saomd.quest_runs_v88 where host_player_id=$1 and request_key=$2',[user,request.request_key]))[0];
  if(old){requireValue(old.room_number===request.room_number&&old.host_session===request.session_id&&canonical(old.manifest)===canonical(plan),'Preparation key reused with different request');return {run_id:old.id,state:old.state,replayed:true};}
  const room=(await rows(tx,"select * from saomd.coop_rooms where room_number=$1 and host_player_id=$2 and session_id=$3 and phase='open' and expires_at>now() for update",[request.room_number,user,request.session_id]))[0];
  requireValue(room&&Number(room.quest_id)===plan.quest_id&&room.difficulty===plan.difficulty,'Live matching host room required');
  const guests=await rows(tx,'select player_id,session_id from saomd.coop_members where room_number=$1 and expires_at>now() order by player_id',[request.room_number]);
  requireValue(guests.length<=2&&guests.every(g=>g.player_id!==user),'Invalid live roster');
  const participants=[{player_id:user,session_id:request.session_id},...guests];
  requireValue(new Set(participants.map(p=>p.player_id)).size===participants.length,'Duplicate roster');
  const id=crypto.randomUUID();
  await rows(tx,"insert into saomd.quest_runs_v88(id,host_player_id,room_number,host_session,request_key,quest_id,difficulty,manifest,state) values($1,$2,$3,$4,$5,$6,$7,$8::jsonb,'prepared') returning id",[id,user,request.room_number,request.session_id,request.request_key,plan.quest_id,plan.difficulty,JSON.stringify(plan)]);
  for(const p of participants)await rows(tx,'insert into saomd.quest_run_members_v88(run_id,player_id,session_id) values($1,$2,$3)',[id,p.player_id,p.session_id]);
  return {run_id:id,state:'prepared',participants:participants.length,replayed:false};
 });
}
export async function enrollRun(db,user,id,session,snapshot){
 const formation=validateFormationSnapshot(snapshot);
 return db.transaction(async tx=>{
  const {r,m}=await runFor(tx,id,user,session);
  if(r.state!=='prepared'){requireValue(canonical(m.formation_snapshot)===canonical(formation),'Started formation snapshot is immutable');return {state:r.state,replayed:true};}
  await checkOwned(tx,user,formation);
  await rows(tx,'update saomd.quest_run_members_v88 set formation_snapshot=$1::jsonb where run_id=$2 and player_id=$3',[JSON.stringify(formation),id,user]);
  return {state:'prepared',formation_changes:false};
 });
}
export async function startRun(db,user,id,session){
 return db.transaction(async tx=>{
  const {r}=await runFor(tx,id,user,session);requireValue(r.host_player_id===user&&r.host_session===session,'Host start required');
  if(['started','finished'].includes(r.state))return {state:r.state,replayed:true};
  requireValue(r.state==='prepared','Run cannot start');
  const room=(await rows(tx,"select * from saomd.coop_rooms where room_number=$1 and host_player_id=$2 and session_id=$3 and phase='open' and expires_at>now() for update",[r.room_number,user,session]))[0];
  requireValue(room&&Number(room.quest_id)===Number(r.quest_id)&&room.difficulty===r.difficulty,'Room expired or changed');
  const members=await rows(tx,'select * from saomd.quest_run_members_v88 where run_id=$1 order by player_id',[id]);
  const current=await rows(tx,'select player_id,session_id from saomd.coop_members where room_number=$1 and expires_at>now() order by player_id',[r.room_number]);
  requireValue(current.length===members.length-1&&current.every(c=>members.some(m=>m.player_id===c.player_id&&m.session_id===c.session_id)),'Roster changed after preparation');
  const plan=validateRunManifest(r.manifest);
  // Every operation uses run lock -> stable player order -> item order.
  await rows(tx,'select id from saomd.players where id=any($1::uuid[]) order by id for update',[members.map(m=>m.player_id)]);
  for(const m of members){requireValue(m.formation_snapshot,'Participant has not enrolled');await checkOwned(tx,m.player_id,validateFormationSnapshot(m.formation_snapshot));}
  for(const m of members)for(const k of [...plan.keys].sort((a,b)=>a.item_id-b.item_id)){
   if(k.payer==='host'&&m.player_id!==user)continue;
   const changed=await rows(tx,'update saomd.item_inventory set amount=amount-$1,updated_at=now() where player_id=$2 and item_id=$3 and amount>=$1 returning amount',[k.amount,m.player_id,k.item_id]);
   requireValue(changed.length===1,'Insufficient entry item');
   await rows(tx,'insert into saomd.quest_run_keys_v88(run_id,player_id,item_id,amount) values($1,$2,$3,$4)',[id,m.player_id,k.item_id,k.amount]);
  }
  await rows(tx,"update saomd.quest_runs_v88 set state='started',started_at=now() where id=$1",[id]);
  return {state:'started',replayed:false,formation_changes:false};
 });
}
export async function completeRun(db,user,id,session,body){
 const completion=validateCompletion(body);
 return db.transaction(async tx=>{
  const {r,m}=await runFor(tx,id,user,session);
  if(m.outcome){requireValue(m.outcome===completion.outcome&&Number(m.duration_ms)===completion.duration_ms,'Completion retry changed');return {...m.receipt,replayed:true};}
  requireValue(r.state==='started','Started run required');
  const plan=validateRunManifest(r.manifest);let grants=null;
  if(completion.outcome==='success'){
   // Values come exclusively from the frozen server plan; no client loot field exists.
   grants=plan.rewards;
   await rows(tx,'select id from saomd.players where id=$1 for update',[user]);
   for(const item of grants.items)await rows(tx,'insert into saomd.item_inventory(player_id,item_id,amount,updated_at) values($1,$2,$3,now()) on conflict(player_id,item_id) do update set amount=saomd.item_inventory.amount+excluded.amount,updated_at=now()',[user,item.item_id,item.amount]);
   await rows(tx,'insert into saomd.quest_run_rewards_v88(run_id,player_id,grants) values($1,$2,$3::jsonb)',[id,user,JSON.stringify(grants)]);
   await rows(tx,'insert into saomd.quest_run_progress_v88(player_id,quest_id,difficulty,clear_count,best_duration_ms) values($1,$2,$3,1,$4) on conflict(player_id,quest_id,difficulty) do update set clear_count=saomd.quest_run_progress_v88.clear_count+1,best_duration_ms=least(saomd.quest_run_progress_v88.best_duration_ms,excluded.best_duration_ms)',[user,plan.quest_id,plan.difficulty,completion.duration_ms]);
  }
  const receipt={run_id:id,...completion,grants,delivery_state:grants?'pending-native':'none',formation_changes:false};
  await rows(tx,'update saomd.quest_run_members_v88 set outcome=$1,duration_ms=$2,receipt=$3::jsonb where run_id=$4 and player_id=$5',[completion.outcome,completion.duration_ms,JSON.stringify(receipt),id,user]);
  const pending=await rows(tx,'select player_id from saomd.quest_run_members_v88 where run_id=$1 and outcome is null',[id]);
  if(!pending.length)await rows(tx,"update saomd.quest_runs_v88 set state='finished' where id=$1",[id]);
  return {...receipt,replayed:false};
 });
}
export async function cancelPreparedRun(db,user,id,session){
 return db.transaction(async tx=>{
  const {r}=await runFor(tx,id,user,session);requireValue(r.host_player_id===user&&r.host_session===session,'Host cancellation required');
  if(r.state==='cancelled')return {state:'cancelled',replayed:true};
  requireValue(r.state==='prepared','Started runs require a verified abandonment/refund rule');
  await rows(tx,"update saomd.quest_runs_v88 set state='cancelled' where id=$1",[id]);
  return {state:'cancelled',keys_consumed:false};
 });
}
