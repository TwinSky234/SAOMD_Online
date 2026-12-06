import {rankCost,beginRankState,validateRankState,RANK_POLICY} from './reconstructed_rank.mjs';
import {settleRunRank} from './rank_awards.mjs';
import {requireUnusedDailyQuest} from './extra_quest_schedule.mjs';
import {isShadowyCastleQuest,readShadowyCastle,settleShadowyCastle,validShadowyCastleStage} from './shadowy_castle.mjs';
import {castleQuest,validGuildCastleStage} from '../_shared/guild_castles.mjs';
import {guildRankingQuest,validGuildRankingStage} from './guild_ranking_store.mjs';
const need=(ok,message)=>{if(!ok)throw Error(message);};
export const MASTER_SHA='a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc';
export function rankView(state){
 validateRankState(state);const total=state.legacy_rank_exp+state.total_new_exp;
 need(Number.isSafeInteger(total)&&total<=2147483647,'Native rank EXP limit reached');
 return {policy:RANK_POLICY,rank:state.rank,rank_exp:total,exp_into_rank:state.exp_into_rank,
  necessary_rank_point:rankCost(state.rank)??0};
}
export async function masterFor(tx,quest,difficulty){
 const rows=await tx`select m.payload,s.source_sha256,q.payload->>'type' as type,q.world_id
 from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
 join saomd.quests q on q.id=${quest} and q.source_name='quest'
 where m.source_name='quest_level' and m.collection='items' and m.record_key=${String(quest)}`;
 need(rows.length===1&&rows[0].source_sha256===MASTER_SHA&&['Quest','quest'].includes(rows[0].type),'Original battle master unavailable');
 const levels=rows[0].payload?.levels;need(Array.isArray(levels),'Original difficulty missing');
 const found=levels.filter(r=>r.quest_id===quest&&r.difficulty===difficulty);
 need(found.length>0&&found.every(r=>r.clear_rank_exp===found[0].clear_rank_exp),'Ambiguous original EXP');
 const exp=found[0].clear_rank_exp;need(Number.isSafeInteger(exp)&&exp>=0&&exp<=1000000000,'Original EXP missing');
 return {source:'original-quest-level',sha256:MASTER_SHA,quest_id:quest,difficulty,rank_exp:exp,extra_quest:Number(rows[0].world_id)===9001};
}
export async function readExtraQuestProgress(sql,player){
 return sql`select r.quest_id::integer,r.difficulty::integer,
   min((r.receipt#>>'{identity,duration_ms}')::integer) as best_duration_ms,
   coalesce(bit_or(case bonus->>'slot' when '1' then 1 when '2' then 2 when '3' then 4 end),0) as trophies
  from saomd.quest_rank_runs r
  join saomd.quests q on q.id=r.quest_id and q.source_name='quest' and q.world_id=9001
  left join saomd.gameplay_receipts g on g.player_id=r.player_id and g.request_key=r.run_id and g.operation='quest'
  left join lateral jsonb_array_elements(g.receipt#>'{awards,quest_bonuses}') bonus on true
  where r.player_id=${player} and r.completed_at is not null
   and r.receipt#>>'{identity,outcome}'='success'
  group by r.quest_id,r.difficulty order by r.quest_id,r.difficulty`;
}
export async function lockedPlayer(tx,player){
 const rows=await tx`select p.id,p.player_code,g.player_rank as rank,g.rank_exp
 from saomd.players p join saomd.player_progress g on g.player_id=p.id where p.id=${player} for update of p,g`;
 need(rows.length===1&&rows[0].player_code,'Registered rank profile required');return rows[0];
}
export async function readState(tx,player,existing){
 const rows=await tx`select policy,player_rank as rank,exp_into_rank,total_new_exp,legacy_rank_exp
 from saomd.player_rank_policy where player_id=${player}`;
 const state=rows[0]??beginRankState(existing.rank,existing.rank_exp);validateRankState(state);
 need(state.rank===existing.rank,'Rank changed outside its policy');return state;
}
export async function settleRank(sql,player,run,completion,lastStage){
 return sql.begin(async tx=>{
  const existing=await lockedPlayer(tx,player);
  const runs=await tx`select quest_id,difficulty,started_at,receipt from saomd.quest_rank_runs where player_id=${player} and run_id=${run} for update`;
  need(runs.length===1,'Owned started run required');const started=runs[0];
  const master=await masterFor(tx,Number(started.quest_id),Number(started.difficulty));
  const shadowy=isShadowyCastleQuest(master.quest_id);
  need(shadowy?validShadowyCastleStage(master.quest_id,lastStage,completion.outcome):
   castleQuest(master.quest_id)?validGuildCastleStage(master.quest_id,lastStage,completion.outcome):
   guildRankingQuest(master.quest_id)?validGuildRankingStage(master.quest_id,master.difficulty,lastStage):lastStage===undefined,
   'Invalid final stage for this quest');
  if(master.extra_quest&&completion.outcome==='success'&&!started.receipt)
   await requireUnusedDailyQuest(tx,player,run,master.quest_id,started.started_at);
  const floorBefore=shadowy?await readShadowyCastle(tx,player):null;
  const before=await readState(tx,player,existing);
  const receipt=await settleRunRank({transaction:async f=>f({
   lockPlayer:async()=>existing,
   hasStartedRun:async(p,r,q,d)=>p===player&&r===run&&q===Number(started.quest_id)&&d===Number(started.difficulty),
   readRankReceipt:async()=>{const r=await tx`select receipt from saomd.quest_rank_runs where player_id=${player} and run_id=${run}`;return r[0].receipt;},
   readRankState:async()=>before,
   writeRankState:async(p,state)=>{
    const view=rankView(state);
    await tx`insert into saomd.player_rank_policy(player_id,policy,player_rank,exp_into_rank,total_new_exp,legacy_rank_exp)
     values(${p},${state.policy},${state.rank},${state.exp_into_rank},${state.total_new_exp},${state.legacy_rank_exp})
     on conflict(player_id) do update set player_rank=excluded.player_rank,exp_into_rank=excluded.exp_into_rank,
     total_new_exp=excluded.total_new_exp,updated_at=now()`;
    await tx`update saomd.player_progress set player_rank=${view.rank},rank_exp=${view.rank_exp},updated_at=now() where player_id=${p}`;
   },
   insertRankReceipt:async(p,r,record)=>{
    const now=await readState(tx,p,(await lockedPlayer(tx,p)));
    record.before=rankView(before);record.after=rankView(now);
    await tx`update saomd.quest_rank_runs set receipt=${tx.json(record)},completed_at=now() where player_id=${p} and run_id=${r} and receipt is null`;
   }
  })},player,run,completion,master);
  const current=rankView(await readState(tx,player,await lockedPlayer(tx,player)));
  const floor=floorBefore?await settleShadowyCastle(tx,player,floorBefore):null;
  return {version:1,build:555,scope:'registered-quest-rank',player_id:player,run_id:run,receipt,current,
   extra_quest:master.extra_quest,formation_changes:false,...(floor?{floor_status:floor}:{})};
 });
}
