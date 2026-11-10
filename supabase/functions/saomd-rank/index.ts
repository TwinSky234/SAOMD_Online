import postgres from 'postgres';
import {rankView,lockedPlayer,readState,masterFor,settleRank,readExtraQuestProgress} from './rank_store.mjs';
import {readRankingCatalog,readRankingEvent,saveRankingResult,validRankingEvidence,queueRankingRewards} from './ranking_event_store.mjs';
import {ExtraQuestUnavailable,readExtraQuestEvents,requireScheduledExtraQuest,requireUnusedDailyQuest} from './extra_quest_schedule.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10,
 types:{bigint:{to:20,from:[20],serialize:String,parse:(x:string)=>{const n=Number(x);if(!Number.isSafeInteger(n))throw Error('Integer range');return n;}}}});
const response=(value:unknown,status=200)=>new Response(JSON.stringify(value),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
const need=(ok:unknown,message:string)=>{if(!ok)throw Error(message);};
const uuid=(v:unknown)=>typeof v==='string'&&/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/.test(v);
async function body(req:Request){
 const reader=req.body?.getReader();need(reader,'Missing body');let count=0;const parts:Uint8Array[]=[];
 while(true){const r=await reader!.read();if(r.done)break;count+=r.value.length;if(count>2048){await reader!.cancel();throw Error('Body too large');}parts.push(r.value);}
 const bytes=new Uint8Array(count);let offset=0;for(const p of parts){bytes.set(p,offset);offset+=p.length;}
 const value=JSON.parse(new TextDecoder().decode(bytes));need(value&&typeof value==='object'&&!Array.isArray(value),'Object required');return value;
}
Deno.serve(async req=>{try{
 const token=req.headers.get('Authorization')??'';
 if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(token))return response({error:'Authentication required'},401);
 const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(token.slice(7))))).map(x=>x.toString(16).padStart(2,'0')).join('');
 const users=await sql`select id from saomd.players where token_sha256=${hash}`;if(users.length!==1)return response({error:'Authentication required'},401);
 const player=users[0].id,path=new URL(req.url).pathname.split('/saomd-rank').pop();
 if(req.method==='GET'&&path==='/ranking/catalog'){
  const params=new URL(req.url).searchParams,build=params.get('build');
  need(params.size===1&&build&&/^\d{1,8}$/.test(build)&&Number(build)>0,'Invalid ranking build');
  const events=await readRankingCatalog(sql,Number(build));
  return response({version:1,scope:'registered-ranking-catalog',player_id:player,events,
   ...(Number(build)>=61020 ? {extra_quests:await readExtraQuestEvents(sql,Number(build),player,events)} : {})});
 }
 const event=path?.match(/^\/ranking\/(\d{1,10})$/);
 if(req.method==='GET'&&event){
  const id=Number(event[1]);need(id>0&&id<=4294967295,'Invalid event');
  const run=new URL(req.url).searchParams.get('run_id');
  need(run===null||uuid(run),'Invalid run identity');
  const row=await readRankingEvent(sql,player,id,run);
  return row?response(row):response({error:'Ranking event unavailable'},404);
 }
 if(req.method==='POST'&&path==='/ranking-rewards'){
  const b=await body(req);need(Object.keys(b).join(',')==='event_id'&&Number.isSafeInteger(b.event_id)&&b.event_id>0&&b.event_id<=4294967295,'Invalid event');
  const queued=await sql.begin(async tx=>{await lockedPlayer(tx,player);return queueRankingRewards(tx,player,b.event_id);});
  return response({version:1,scope:'registered-ranking-rewards',player_id:player,event_id:b.event_id,queued});
 }
 if(req.method==='POST'&&path==='/ranking-result'){
  const b=await body(req);
  need(Object.keys(b).sort().join(',')==='evidence,run_id'&&uuid(b.run_id)&&validRankingEvidence(b.evidence),'Invalid ranking evidence');
  const result=await sql.begin(async tx=>{
   await lockedPlayer(tx,player);
   return saveRankingResult(tx,player,b.run_id,b.evidence);
  });
  return response({version:1,scope:'registered-ranking-event-result',player_id:player,run_id:b.run_id,result});
 }
 if(req.method==='GET'&&path==='/extra-progress')return response({
  version:1,scope:'registered-extra-quest-progress',player_id:player,clears:await readExtraQuestProgress(sql,player)
 });
 if(req.method==='GET'&&path==='/profile')return response(await sql.begin(async tx=>{
  const existing=await lockedPlayer(tx,player);return {version:1,build:555,scope:'registered-quest-rank',player_id:player,
   current:rankView(await readState(tx,player,existing)),formation_changes:false};
 }));
 need(req.method==='POST'&&(path==='/start'||path==='/complete'),'Unsupported operation');const b=await body(req);
 need(uuid(b.run_id),'Invalid run identity');
 try{
 if(path==='/start'){
  need(Object.keys(b).sort().join(',')==='difficulty,quest_id,run_id'&&Number.isSafeInteger(b.quest_id)&&b.quest_id>0&&b.quest_id<=21474836&&Number.isSafeInteger(b.difficulty)&&b.difficulty>=1&&b.difficulty<=255,'Invalid original quest selection');
  return response(await sql.begin(async tx=>{
   const existing=await lockedPlayer(tx,player);
   const master=await masterFor(tx,b.quest_id,b.difficulty);
   const [previous]=await tx`select quest_id,difficulty from saomd.quest_rank_runs where player_id=${player} and run_id=${b.run_id}`;
   if(!previous&&master.extra_quest){
    const [clock]=await tx`select statement_timestamp() as server_time`;
    const build=new URL(req.url).searchParams.get('build');
    await requireUnusedDailyQuest(tx,player,b.run_id,b.quest_id,clock.server_time);
    if(build&&/^\d{1,8}$/.test(build)&&Number(build)>=61020)
     await requireScheduledExtraQuest(tx,player,b.quest_id,Number(build),readRankingCatalog);
   }
   // Main-story prerequisites remain authoritative; rank never clears a quest.
   const gate=await tx`select (m.payload->>'required_cleared_quest')::bigint as required from saomd.master_records m
    join saomd.quests q on q.id=${b.quest_id} and q.world_id in (1001,1002,1003)
    where m.source_name='quest_appearance' and m.collection='items' and (m.payload->>'quest_id')::bigint=q.id
      and (m.payload->>'f002')::integer=${b.difficulty}`;
   for(const row of gate)if(Number(row.required)>0){const clear=await tx`select 1 from saomd.story_quest_clears where player_id=${player} and quest_id=${row.required}`;need(clear.length===1,'Quest prerequisite not cleared');}
   await tx`insert into saomd.quest_rank_runs(player_id,run_id,quest_id,difficulty) values(${player},${b.run_id},${b.quest_id},${b.difficulty}) on conflict(player_id,run_id) do nothing`;
   const rows=await tx`select quest_id,difficulty from saomd.quest_rank_runs where player_id=${player} and run_id=${b.run_id}`;
   need(Number(rows[0].quest_id)===b.quest_id&&Number(rows[0].difficulty)===b.difficulty,'Run identity already used');
   return {version:1,build:555,scope:'registered-quest-rank',player_id:player,run_id:b.run_id,started:true,
    current:rankView(await readState(tx,player,existing)),formation_changes:false};
  }));
 }
 need(Object.keys(b).sort().join(',')==='duration_ms,outcome,run_id','Unexpected completion fields');
 return response(await settleRank(sql,player,b.run_id,{duration_ms:b.duration_ms,outcome:b.outcome}));
 }catch(e){
  if(!(e instanceof ExtraQuestUnavailable))throw e;
  return response({scope:'registered-extra-quest-denial',player_id:player,run_id:b.run_id,message:e.message});
 }
 }catch(e){console.warn('rank operation rejected');return response({error:e instanceof Error?e.message:'Rank operation unavailable'},409);}});
