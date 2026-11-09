import {dayWindow,missionRows,rewardRows} from './contract.mjs';
import {queueClosedRankingRewards} from '../saomd-rank/ranking_event_store.mjs';

export async function readState(tx,player,catalog,now){
 const w=dayWindow(now);
 await tx`insert into saomd.mission_login_days(player_id,day) values(${player},${w.day}) on conflict do nothing`;
 const claims=await tx`select kind,period,mission_id as id from saomd.mission_claims where player_id=${player}`;
 const clear=await tx`select quest_id from saomd.story_quest_clears where player_id=${player}`;
 const counts=await tx`select kind,count(*)::integer as n from saomd.mission_events
  where player_id=${player} and occurred_at>=${w.start} and occurred_at<${w.end} group by kind`;
 const logins=await tx`select count(*)::integer as n from saomd.mission_login_days where player_id=${player}`;
 const scout=await tx`select coalesce(sum(pull_count),0)::integer as n from saomd.draws where player_id=${player}`;
 const tutorial=await tx`select count(*)::integer as n from saomd.tutorial_scout_claims where player_id=${player}`;
 const rank=await tx`select player_rank from saomd.player_progress where player_id=${player}`;
 const q=await tx`select id,(payload->>'chapter_id')::bigint as chapter_id from saomd.quests where source_name='quest' and world_id in (1001,1002,1003)`;
 const chapters={};for(const row of q)(chapters[String(row.chapter_id)]??=[]).push(Number(row.id));
 const n=kind=>Number(counts.find(r=>r.kind===kind)?.n??0);
 return {window:w,rows:missionRows(catalog,{claimed:claims.map(r=>({...r,id:Number(r.id)})),clears:clear.map(r=>Number(r.quest_id)),chapters,
  playerRank:Number(rank[0]?.player_rank??0),loginDays:Number(logins[0].n),scouted:Number(scout[0].n)+Number(tutorial[0].n),questCount:n('quest'),supporterCount:n('supporter'),chatCount:n('chat')},w)};
}
async function wallet(tx,player){
 const p=await tx`select diamonds from saomd.players where id=${player} and player_code is not null for update`;
 if(p.length!==1)throw Error('Account unavailable');return Number(p[0].diamonds);
}
async function applyRewards(tx,player,rewards,key,balance){
 const items=new Map(),titles=[];let delta=0,col=0;
 for(const r of rewards){
  if(r.reward_type===3)delta+=r.amount;
  else if(r.reward_type===4)col+=r.amount;
  else if(r.reward_type===101){
   const inserted=await tx`insert into saomd.player_titles(player_id,title_id) values(${player},${r.reward_id})
    on conflict do nothing returning title_id`;
   if(inserted.length)titles.push({id:r.reward_id,master_title_id:r.reward_id});
  }else if(r.reward_type===1){
   const rows=await tx`insert into saomd.item_inventory(player_id,item_id,amount) values(${player},${r.reward_id},${r.amount})
    on conflict(player_id,item_id) do update set amount=saomd.item_inventory.amount+excluded.amount,updated_at=now()
    returning item_id,amount`;
   if(Number(rows[0].amount)>2147483647)throw Error('Item capacity');
   items.set(r.reward_id,{id:Number(rows[0].item_id),master_item_id:Number(rows[0].item_id),amount:Number(rows[0].amount)});
  }else throw Error('Unsupported reward type');
 }
 if(!Number.isSafeInteger(balance+delta)||balance+delta>2147483647)throw Error('Wallet capacity');
 if(delta){
  balance+=delta;await tx`update saomd.players set diamonds=${balance} where id=${player}`;
  await tx`insert into saomd.currency_ledger(id,player_id,delta,balance_after,reason,request_key)
   values(${crypto.randomUUID()},${player},${delta},${balance},'mission-gift-reward',${'mission-gift:'+key})`;
 }
 const current={diamond:balance,item:[...items.values()],title:titles};
 if(col){
  const rows=await tx`update saomd.gameplay_wallets set gold=gold+${col},updated_at=now()
   where player_id=${player} and gold+${col}<=2147483647 returning gold`;
  if(rows.length!==1)throw Error('Col wallet unavailable');
  current.gold=Number(rows[0].gold);
 }
 return current;
}
export async function action(sql,player,v,catalog,objectives,now=new Date(),supportsCol=false){
 return sql.begin(async tx=>{
  const balance=await wallet(tx,player);const state=await readState(tx,player,catalog,now);
  if(v.operation==='list')return {operation:'list',...state.rows,day:state.window.day,reset_at:state.window.end,diamonds:balance};
  if(v.operation==='event'){
   if(v.witness_at>now.getTime()+60000||v.witness_at<now.getTime()-86400000)throw Error('Stale witnessed event');
   const occurred=new Date(v.witness_at);
   if(v.kind!=='chat'){
    const q=await tx`select id from saomd.quests where id=${v.quest_id}`;
    if(q.length!==1)throw Error('Unknown completed quest');
   }
   const prior=await tx`select kind,quest_id from saomd.mission_events where player_id=${player} and request_key=${v.request_key}`;
   if(prior.length&&(prior[0].kind!==v.kind||Number(prior[0].quest_id)!==v.quest_id))throw Error('Event conflict');
   if(prior.length&&v.kind==='quest'){
    const support=await tx`select request_key from saomd.mission_events where player_id=${player} and request_key=${v.request_key+'_supporter'}`;
    if((support.length>0)!==v.has_supporter)throw Error('Event supporter conflict');
   }
   await tx`insert into saomd.mission_events(player_id,request_key,kind,quest_id,occurred_at) values(${player},${v.request_key},${v.kind},${v.quest_id},${occurred}) on conflict do nothing`;
   if(v.kind==='quest'&&v.has_supporter)await tx`insert into saomd.mission_events(player_id,request_key,kind,quest_id,occurred_at)
    values(${player},${v.request_key+'_supporter'},'supporter',${v.quest_id},${occurred}) on conflict do nothing`;
   return {operation:'event',accepted:true};
  }
  if(v.operation==='bonus'){
   const spec=objectives[String(v.stage_id)];if(!spec)throw Error('Unknown objective stage');
   const clears=await tx`select quest_id from saomd.story_quest_clears where player_id=${player} and native_stage_id=${v.stage_id}`;
   if(clears.length!==1)throw Error('Saved clear required');
   for(const slot of v.slots){
    const objective=spec.objectives.find(r=>r[0]===slot);
    if(!objective||objective[3]!==920101)throw Error('Unknown objective reward');
    // These are acknowledged local objective witnesses, not server-computed
    // battle simulations. Amount/type are exclusively from pinned masters.
    const r=catalog.rewards['920101'][0];
    await tx`insert into saomd.gifts(player_id,source_key,reason_id,reward_type,reward_id,amount)
     values(${player},${'story-bonus:'+v.stage_id+':'+slot},201,${r.reward_type},${r.reward_id},${r.amount}) on conflict(player_id,source_key) do nothing`;
   }
   return {operation:'bonus',accepted:true};
  }
  let allowCol=false;
  if(supportsCol&&(v.operation==='gifts'||v.kind==='gifts')){
   const [walletReady]=await tx`select
    exists(select 1 from saomd.gameplay_wallets where player_id=${player}) and
    not exists(select 1 from saomd.gameplay_receipts where player_id=${player} and acknowledged_at is null) as ready`;
   allowCol=walletReady.ready;
  }
  if(v.operation==='gifts'){
   await tx`select saomd.queue_fourth_bob_gifts(${player}::uuid)`;
   if(v.page===0){
    try{await tx.savepoint(rankingTx=>queueClosedRankingRewards(rankingTx,player));}
    catch{console.warn('Closed ranking rewards could not be queued');}
   }
   const pending=await tx`select id,reason_id,reward_type,reward_id,amount,expires_at from saomd.gifts
    where player_id=${player} and claimed_at is null and (expires_at is null or expires_at>${now}) and (reward_type<>4 or ${allowCol}) order by id limit 100 offset ${v.page*100}`;
   const total=await tx`select count(*)::integer as n from saomd.gifts where player_id=${player} and claimed_at is null and (expires_at is null or expires_at>${now}) and (reward_type<>4 or ${allowCol})`;
   return {operation:'gifts',diamonds:balance,count:Number(total[0].n),data:pending.map(r=>({id:Number(r.id),master_reason_id:Number(r.reason_id),type:Number(r.reward_type),
    item_id:Number(r.reward_id),level:1,amount:Number(r.amount),expire_date:r.expires_at?Math.floor(new Date(r.expires_at).getTime()/1000):-1}))};
  }
  const fingerprint={kind:v.kind,ids:[...v.ids].sort((a,b)=>a-b)};
  const prior=await tx`select request,response from saomd.mission_claim_receipts where player_id=${player} and request_key=${v.request_key}`;
  if(prior.length){
   if(JSON.stringify(prior[0].request)!==JSON.stringify(fingerprint)){
    if(prior[0].request.kind!==fingerprint.kind||JSON.stringify(prior[0].request.ids)!==JSON.stringify(fingerprint.ids))throw Error('Claim key conflict');
   }
   const credited=await tx`select coalesce(sum(delta),0)::integer as amount from saomd.currency_ledger where player_id=${player} and request_key=${'mission-gift:'+v.request_key} and reason='mission-gift-reward'`;
   const current={...prior[0].response.current,diamond:balance};
   if(current.gold!==undefined){
    if(!supportsCol)throw Error('Updated Gift Box required');
    const [saved]=await tx`select gold from saomd.gameplay_wallets where player_id=${player}`;
    if(!saved)throw Error('Col wallet unavailable');
    current.gold=Number(saved.gold);
   }
   return {...prior[0].response,current,received_diamonds:Number(credited[0].amount),replayed:true};
  }
  const rewards=[],ids=[];
  if(v.kind==='gifts'){
   // Caller supplies the exact IDs shown by the original Gift Box. Never
   // broaden a stale single-item request into a claim of newly arriving gifts.
   const gifts=v.ids.length?await tx`select id,reward_type,reward_id,amount from saomd.gifts where player_id=${player}
    and id in ${tx(v.ids)} and claimed_at is null and (expires_at is null or expires_at>${now}) order by id for update`:[];
   if(!allowCol&&gifts.some(g=>Number(g.reward_type)===4))throw Error('Col delivery unavailable');
   for(const g of gifts){rewards.push({reward_type:Number(g.reward_type),reward_id:Number(g.reward_id),amount:Number(g.amount)});ids.push(Number(g.id));}
   if(ids.length)await tx`update saomd.gifts set claimed_at=${now} where player_id=${player} and id in ${tx(ids)}`;
  }else{
   const period=v.kind==='daily'?state.window.day:'once';
   if(v.ids.some(id=>!state.rows[v.kind].some(r=>r.id===id&&r.status>0)))throw Error('Mission not complete');
   const eligible=state.rows[v.kind].filter(r=>r.status===1&&(v.ids.length===0||v.ids.includes(r.id)));
   for(const m of eligible){
    const r=rewardRows(catalog,v.kind,m.id);
    await tx`insert into saomd.mission_claims(player_id,kind,period,mission_id,rewards) values(${player},${v.kind},${period},${m.id},${tx.json(r)})`;
    ids.push(m.id);rewards.push(...r);
   }
  }
  const current=await applyRewards(tx,player,rewards,v.request_key,balance);
  const reply={operation:'claim',kind:v.kind,ids,current,received_diamonds:rewards.filter(r=>r.reward_type===3).reduce((n,r)=>n+r.amount,0),received_gift_count:v.kind==='gifts'?ids.length:0,
   cannot_receive_gifts:v.kind==='gifts'?v.ids.filter(id=>!ids.includes(id)):[],unreceived_gift_count:0,replayed:false};
  await tx`insert into saomd.mission_claim_receipts(player_id,request_key,request,response) values(${player},${v.request_key},${tx.json(fingerprint)},${tx.json(reply)})`;
  return reply;
 });
}
