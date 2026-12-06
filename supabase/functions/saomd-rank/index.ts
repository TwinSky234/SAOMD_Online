import postgres from 'postgres';
import {rankView,lockedPlayer,readState,masterFor,settleRank,readExtraQuestProgress} from './rank_store.mjs';
import {readRankingCatalog,readRankingEvent,readRankingStoryPoints,saveRankingResult,validRankingEvidence,queueRankingRewards} from './ranking_event_store.mjs';
import {ExtraQuestUnavailable,readExtraQuestEvents,requireScheduledExtraQuest,requireUnusedDailyQuest} from './extra_quest_schedule.mjs';
import {isShadowyCastleQuest,readShadowyCastle,requireShadowyCastleCheckpoint,shadowyCastleBuild,shadowyCastleEvent} from './shadowy_castle.mjs';
import {castleQuest,readCastleStatuses,requireCastleDeparture,GuildCastleError} from '../_shared/guild_castles.mjs';
import {bindGuildRankingDeparture,guildRankingQuest,requireGuildRankingDeparture} from './guild_ranking_store.mjs';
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
  const extra=Number(build)>=61020 ? await readExtraQuestEvents(sql,Number(build),player,events) : null;
  const castles=await readCastleStatuses(sql,player,Number(build));
  if(extra)for(const {event_id,seconds_left,banner,top} of castles)extra.events.push({event_id,seconds_left,banner,top});
  return response({version:1,scope:'registered-ranking-catalog',player_id:player,events,
   ...(castles.length ? {guild_castles:castles} : {}),
   ...(Number(build)>=61067 ? {story_points:await readRankingStoryPoints(sql,player)} : {}),
   ...(extra ? {extra_quests:extra} : {}),
   ...(Number(build)>=shadowyCastleBuild && extra?.events.some(e=>e.event_id===shadowyCastleEvent) ?
    {floor_status:await readShadowyCastle(sql,player)} : {})});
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
  const guildCastle=castleQuest(b.quest_id);
  const guildRanking=guildRankingQuest(b.quest_id);
  need(Object.keys(b).sort().join(',')===((guildCastle||guildRanking)?'coop_session,difficulty,quest_id,run_id':'difficulty,quest_id,run_id')&&Number.isSafeInteger(b.quest_id)&&b.quest_id>0&&b.quest_id<=21474836&&Number.isSafeInteger(b.difficulty)&&b.difficulty>=1&&b.difficulty<=255,'Invalid original quest selection');
  return response(await sql.begin(async tx=>{
   const existing=await lockedPlayer(tx,player);
   const master=await masterFor(tx,b.quest_id,b.difficulty);
   const [previous]=await tx`select r.quest_id,r.difficulty,p.local_session_id from saomd.quest_rank_runs r
     left join saomd.guild_ranking_runs gr on (gr.player_id,gr.run_id)=(r.player_id,r.run_id)
     left join saomd.guild_coop_participants p on p.session_id=coalesce(r.guild_castle_session_id,gr.session_id) and p.player_id=r.player_id
     where r.player_id=${player} and r.run_id=${b.run_id}`;
   const build=new URL(req.url).searchParams.get('build');
   const version=build&&/^\d{1,8}$/.test(build)?Number(build):0;
   const castleSession=guildCastle&&!previous?await requireCastleDeparture(tx,player,b.quest_id,b.difficulty,version,b.coop_session):null;
   const rankingDeparture=guildRanking&&!previous?await requireGuildRankingDeparture(tx,player,b.quest_id,b.difficulty,version,b.coop_session):null;
   if((guildCastle||guildRanking)&&previous)need(previous.local_session_id===b.coop_session,'Guild departure changed');
   if(!previous&&!guildCastle&&!guildRanking&&master.extra_quest){
    if(isShadowyCastleQuest(b.quest_id)){
     const active=version>=shadowyCastleBuild ? (await readExtraQuestEvents(tx,version,player,[])).events : [];
     await requireShadowyCastleCheckpoint(tx,player,b.quest_id,b.difficulty,version,active);
    }else{
     const [clock]=await tx`select statement_timestamp() as server_time`;
     await requireUnusedDailyQuest(tx,player,b.run_id,b.quest_id,clock.server_time);
     if(version>=61020)await requireScheduledExtraQuest(tx,player,b.quest_id,version,readRankingCatalog);
    }
   }
   // Main-story prerequisites remain authoritative; rank never clears a quest.
   const gate=await tx`select (m.payload->>'required_cleared_quest')::bigint as required from saomd.master_records m
    join saomd.quests q on q.id=${b.quest_id} and q.world_id in (1001,1002,1003)
    where m.source_name='quest_appearance' and m.collection='items' and (m.payload->>'quest_id')::bigint=q.id
      and (m.payload->>'f002')::integer=${b.difficulty}`;
   for(const row of gate)if(Number(row.required)>0){const clear=await tx`select 1 from saomd.story_quest_clears where player_id=${player} and quest_id=${row.required}`;need(clear.length===1,'Quest prerequisite not cleared');}
   await tx`insert into saomd.quest_rank_runs(player_id,run_id,quest_id,difficulty,guild_castle_session_id)
    values(${player},${b.run_id},${b.quest_id},${b.difficulty},${castleSession}) on conflict(player_id,run_id) do nothing`;
   if(rankingDeparture)await bindGuildRankingDeparture(tx,player,b.run_id,rankingDeparture);
   const rows=await tx`select quest_id,difficulty from saomd.quest_rank_runs where player_id=${player} and run_id=${b.run_id}`;
   need(Number(rows[0].quest_id)===b.quest_id&&Number(rows[0].difficulty)===b.difficulty,'Run identity already used');
   return {version:1,build:555,scope:'registered-quest-rank',player_id:player,run_id:b.run_id,started:true,
    current:rankView(await readState(tx,player,existing)),formation_changes:false};
  }));
 }
 const fields=Object.keys(b).sort().join(',');
 need(fields==='duration_ms,outcome,run_id'||fields==='duration_ms,last_stage_id,outcome,run_id','Unexpected completion fields');
 return response(await settleRank(sql,player,b.run_id,{duration_ms:b.duration_ms,outcome:b.outcome},b.last_stage_id));
 }catch(e){
  if(!(e instanceof ExtraQuestUnavailable)&&!(e instanceof GuildCastleError))throw e;
  return response({scope:'registered-extra-quest-denial',player_id:player,run_id:b.run_id,message:e.message});
 }
 }catch(e){console.warn('rank operation rejected');return response({error:e instanceof Error?e.message:'Rank operation unavailable'},409);}});
