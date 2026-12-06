// Master-derived rewards; classic Daily set and midnight SGT are an explicitly
// selected private-server schedule, not a recovered historical server schedule.
export function dayWindow(now=new Date()){
 const ms=now.getTime();if(!Number.isFinite(ms))throw Error('Invalid clock');
 const day=new Date(ms+8*3600000).toISOString().slice(0,10);
 const start=Date.parse(day+'T00:00:00+08:00');
 return {day,start:new Date(start).toISOString(),end:new Date(start+86400000).toISOString(),
  expires:Math.floor((start+86400000)/1000),timezone:'Asia/Singapore'};
}
export function parseRequest(v){
 if(!v||typeof v!=='object'||Array.isArray(v)||v.version!==1||v.build!==555||
    typeof v.operation!=='string'||!['list','gifts','claim','event','bonus'].includes(v.operation))throw Error('Invalid mission request');
 const allowed={list:[],gifts:['page'],claim:['kind','ids','request_key','equipment'],event:['kind','quest_id','stage_id','has_supporter','witness_at','request_key'],bonus:['stage_id','slots']};
 if(Object.keys(v).some(k=>!['version','build','operation',...allowed[v.operation]].includes(k)))throw Error('Unexpected field');
 if(v.operation==='gifts'&&(!Number.isSafeInteger(v.page)||v.page<0||v.page>100000))throw Error('Invalid page');
 if(['event','claim'].includes(v.operation)&&!/^[a-zA-Z0-9_-]{20,100}$/.test(v.request_key||''))throw Error('Invalid request key');
 if(v.operation==='claim'){
  if(!['normal','daily','gifts'].includes(v.kind)||!Array.isArray(v.ids)||v.ids.length>100||
   new Set(v.ids).size!==v.ids.length||v.ids.some(n=>!Number.isSafeInteger(n)||n<1||n>0xffffffff))throw Error('Invalid claim selection');
  if(v.equipment!==undefined){
   const gear=v.equipment;
   if(v.kind!=='gifts'||!gear||Object.keys(gear).sort().join(',')!=='capacity,count,max_id'||
      ![gear.count,gear.capacity,gear.max_id].every(Number.isSafeInteger)||
      gear.capacity<1||gear.capacity>10000||gear.count<0||gear.count>gear.capacity||
      gear.max_id<gear.count||gear.max_id>2147483647)throw Error('Invalid equipment capacity witness');
  }
 }
 if(v.operation==='event'){
  if(!['quest','chat'].includes(v.kind)||typeof v.has_supporter!=='boolean'||!Number.isSafeInteger(v.witness_at)||v.witness_at<1||!Number.isSafeInteger(v.quest_id)||!Number.isSafeInteger(v.stage_id)||
    (v.kind==='chat'?(v.quest_id!==0||v.stage_id!==0||v.has_supporter):(v.quest_id<1||Math.floor(v.stage_id/100)!==v.quest_id)))throw Error('Invalid witnessed event');
 }
 if(v.operation==='bonus'&&(!Number.isSafeInteger(v.stage_id)||v.stage_id<1||!Array.isArray(v.slots)||
  !v.slots.length||v.slots.length>3||new Set(v.slots).size!==v.slots.length||v.slots.some(n=>![1,2,3].includes(n))))throw Error('Invalid bonus witness');
 return v;
}
export function missionRows(catalog,state,window){
 const claimed=new Set(state.claimed.map(x=>x.kind+':'+x.period+':'+x.id));
 const clears=new Set(state.clears),chapters=state.chapters;
 const normal=[];
 for(const m of catalog.normal){
  const id=m.master_mission_id;
  if(m.required_mission&&!claimed.has('normal:once:'+m.required_mission))continue;
  let progress=0,target=Number(m.clear_conditions);
  if(m.mission_type===70||m.mission_type===82)target=1;
  if(!Number.isSafeInteger(target)||target<1)continue;
  if(m.mission_type===1){
   // Assault Team milestones use the same once-per-reset logins as the Special Login Bonus.
   const assaultCrystal=catalog.rewards[String(m.reward_id)]?.some(r=>r.reward_type===1&&r.reward_id===30006);
   progress=assaultCrystal?state.bonusLoginDays??0:state.loginDays;
  }
  else if(m.mission_type===2)progress=state.followCount??0;
  else if(m.mission_type===70)progress=state.joinedGuild?1:0;
  else if(m.mission_type===82)progress=state.issuedTransfer?1:0;
  else if(m.mission_type===6)progress=state.playerRank??0;
  else if(m.mission_type===8)progress=state.scouted;
  else if(m.mission_type===10){
   const quests=chapters[String(target)];
   if(!Array.isArray(quests)||!quests.length)continue;
   progress=quests.every(q=>clears.has(q))?1:0;target=1;
  }else continue;
  normal.push({id,status:claimed.has('normal:once:'+id)?2:progress>=target?1:0,
   progress:Math.min(progress,target),current_value:progress,target_value:target,expire_date:-1,is_guild:false});
 }
 const counts={2:state.supporterCount,3:state.questCount,4:state.chatCount};
 const daily=catalog.daily.filter(m=>m.master_mission_id!==1).map(m=>{
  const id=m.master_mission_id,target=id===3?3:1,progress=counts[id];
  if(!Number.isSafeInteger(progress)||progress<0)throw Error('Invalid daily count');
  return {id,status:claimed.has('daily:'+window.day+':'+id)?2:progress>=target?1:0,
   progress:Math.min(progress,target),current_value:progress,target_value:target,expire_date:window.expires,is_guild:false};
 });
 const done=daily.every(m=>m.status>0);
 daily.unshift({id:1,status:claimed.has('daily:'+window.day+':1')?2:done?1:0,
  progress:daily.filter(m=>m.status>0).length,current_value:daily.filter(m=>m.status>0).length,
  target_value:3,expire_date:window.expires,is_guild:false});
 return {normal,daily,challenge:[],guild:[]};
}
export function rewardRows(catalog,kind,id){
 const m=catalog[kind]?.find(m=>m.master_mission_id===id),r=m&&catalog.rewards[String(m.reward_id)];
 if(!r?.length||r.some(x=>![1,3,101].includes(x.reward_type)||!Number.isSafeInteger(x.amount)||x.amount<1))throw Error('Unsupported reward');
 return r;
}
