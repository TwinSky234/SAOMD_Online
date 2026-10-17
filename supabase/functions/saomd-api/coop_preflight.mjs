/* Read-only build-555 preparation. This is NOT a room admission/reward ticket.
 * Unknown original fields stay opaque; native save IDs are never fabricated.
 */
import {ownedProfileFromRows} from './owned_profile_contract.mjs';

export const COOP_SOURCE_HASHES=Object.freeze({
 quest:'c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b',
 quest_level:'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc',
 quest_condition:'184cc944401c825b98648190804634456c37bc99ef325a45b0fe34464f90b409',
 event_quest_2:'8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4'
});
const requireValue=(ok,message)=>{if(!ok)throw Error(message);};
const id=v=>Number.isSafeInteger(v)&&v>0&&v<=2147483647;
export function parseCoopSelection(url){
 const values={};
 for(const key of ['quest_id','difficulty']){
  const all=url.searchParams.getAll(key);
  requireValue(all.length===1&&/^[1-9][0-9]{0,9}$/.test(all[0]),'Invalid '+key);
  values[key]=Number(all[0]);requireValue(id(values[key]),'Invalid '+key);
 }
 requireValue([...url.searchParams.keys()].every(k=>Object.hasOwn(values,k)),'Unknown selection field');
 requireValue(values.difficulty<=255,'Invalid difficulty');
 return values;
}

export function coopPreflight(snapshot,selection){
 requireValue(id(selection.quest_id)&&id(selection.difficulty)&&selection.difficulty<=255,'Invalid selection');
 requireValue(snapshot&&typeof snapshot==='object','Missing snapshot');
 const sources=snapshot.sources;
 requireValue(Array.isArray(sources)&&sources.length===4,'Incomplete catalog provenance');
 for(const [name,hash] of Object.entries(COOP_SOURCE_HASHES))
  requireValue(sources.filter(s=>s.name===name&&s.source_sha256===hash).length===1,'Catalog build mismatch');
 const quest=snapshot.quest;
 requireValue(quest?.id===selection.quest_id&&quest.source_name==='quest'&&typeof quest.name==='string','Unknown quest');
 requireValue(Array.isArray(snapshot.levels)&&snapshot.levels.length===1,'Missing or ambiguous quest levels');
 const levelRecord=snapshot.levels[0];
 requireValue(levelRecord.quest_id===quest.id&&Array.isArray(levelRecord.levels),'Invalid quest levels');
 const levels=levelRecord.levels.filter(l=>l.quest_id===quest.id&&l.difficulty===selection.difficulty);
 requireValue(levels.length===1,'Unknown or ambiguous difficulty');
 requireValue(Array.isArray(snapshot.events),'Missing event membership');
 const events=snapshot.events.filter(e=>id(e.id)&&Array.isArray(e.quests)&&e.quests.some(q=>q.quest_id===quest.id&&q.event_id===e.id));
 requireValue(events.length===1,'Unknown or ambiguous event');
 const profile=ownedProfileFromRows(snapshot.profile_rows);
 requireValue(Array.isArray(snapshot.conditions)&&snapshot.conditions.length<=1,'Ambiguous entry conditions');
 const conditionRecord=snapshot.conditions[0];
 if(conditionRecord)requireValue(conditionRecord.quest_id===quest.id&&Array.isArray(conditionRecord.conditions)&&conditionRecord.conditions.length<=64,'Invalid entry conditions');
 const conditions=conditionRecord?.conditions??[],requirements=[],seen=new Set(),unsupported=[];
 requireValue(Array.isArray(snapshot.items),'Incomplete entry inventory');
 const amounts=new Map();
 for(const item of snapshot.items){
  requireValue(id(item.item_id)&&Number.isSafeInteger(item.amount)&&item.amount>=0&&!amounts.has(item.item_id),'Invalid entry inventory');
  amounts.set(item.item_id,item.amount);
 }
 for(const row of conditions){
  requireValue(row.quest_id===quest.id&&Number.isSafeInteger(row.condition_type),'Invalid condition');
  // Only type 15 has been traced through the original room callback.
  if(row.condition_type!==15){unsupported.push(row.condition_type);continue;}
  requireValue(id(row.condition)&&id(row.item_amount)&&!seen.has(row.condition),'Ambiguous entry item');
  seen.add(row.condition);
  const available=amounts.get(row.condition)??0;
  requirements.push({item_id:row.condition,required:row.item_amount,available,satisfied:available>=row.item_amount});
 }
 const blockers=['event-publication-unverified','native-room-initialization-unverified'];
 if(unsupported.length)blockers.push('unsupported-entry-condition');
 if(requirements.some(r=>!r.satisfied))blockers.push('insufficient-entry-items');
 return {version:1,build:555,scope:'coop-preflight',read_only:true,
  selection:{...selection,event_id:events[0].id},catalog_ready:true,
  sources,quest,level:levels[0],event:events[0],profile,
  entry:{requirements,unsupported_condition_types:[...new Set(unsupported)],
   items_satisfied:requirements.every(r=>r.satisfied),items_consumed:false},
  // Catalog membership is historical data, not proof of an active schedule.
  connection_authorized:false,room_ticket:null,rewards_enabled:false,blockers};
}

export async function readCoopSnapshot(sql,user,questId){
 // A single statement gives catalog, formation and item balances one snapshot.
 // All account predicates come from authenticated server identity, never input.
 const rows=await sql`select jsonb_build_object(
  'sources',(select coalesce(jsonb_agg(jsonb_build_object('name',name,'source_sha256',source_sha256)),'[]'::jsonb)
    from saomd.asset_sources where name in ('quest','quest_level','quest_condition','event_quest_2')),
  'quest',(select to_jsonb(q) from saomd.quests q where id=${questId}),
  'levels',(select coalesce(jsonb_agg(payload),'[]'::jsonb) from saomd.master_records
    where source_name='quest_level' and collection='items' and record_key=${String(questId)}),
  'conditions',(select coalesce(jsonb_agg(payload),'[]'::jsonb) from saomd.master_records
    where source_name='quest_condition' and collection='quest_conditions' and record_key=${String(questId)}),
  'events',(select coalesce(jsonb_agg(payload),'[]'::jsonb) from saomd.master_records
    where source_name='event_quest_2' and collection='items'
    and payload @> jsonb_build_object('quests',jsonb_build_array(jsonb_build_object('quest_id',${questId}::bigint)))),
  'items',(select coalesce(jsonb_agg(jsonb_build_object('item_id',i.item_id,'amount',i.amount)),'[]'::jsonb)
    from saomd.item_inventory i where i.player_id=${user}
    and i.item_id in (select (condition->>'condition')::bigint
      from saomd.master_records r cross join lateral jsonb_array_elements(r.payload->'conditions') condition
      where r.source_name='quest_condition' and r.collection='quest_conditions' and r.record_key=${String(questId)}
      and condition->>'condition_type'='15')),
  'profile_rows',(select coalesce(jsonb_agg(to_jsonb(owned)),'[]'::jsonb) from (
    select p.id as player_id,p.player_code,p.display_name,p.diamonds,
      progress.player_rank,progress.rank_exp,profile.favorite_character_id,
      formation.revision as formation_revision,i.character_id,i.native_id,i.level,i.copies,
      c.name as character_name,c.rarity,c.sprite_image,party.slot as party_slot
    from saomd.players p
    join saomd.player_progress progress on progress.player_id=p.id
    join saomd.player_profile profile on profile.player_id=p.id
    join saomd.player_formation_revisions formation on formation.player_id=p.id
    left join saomd.inventory i on i.player_id=p.id
    left join saomd.characters c on c.id=i.character_id
    left join saomd.player_party_slots party on party.player_id=p.id and party.character_id=i.character_id
    where p.id=${user} order by i.native_id
   ) owned)
 ) as snapshot`;
 return rows[0]?.snapshot;
}
