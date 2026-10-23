import {compileQuestPlan} from './contract.mjs';
export async function readQuestRunSnapshot(sql,user,quest){
 const r=await sql`select jsonb_build_object(
  'sources',(select jsonb_object_agg(name,source_sha256) from saomd.asset_sources where name in ('quest','quest_level','quest_condition','event_quest_2')),
  'quest',(select jsonb_build_object('id',q.id,'payload',q.payload) from saomd.quests q where q.id=${quest}),
  'levels',(select coalesce(jsonb_agg(l),'[]'::jsonb) from saomd.master_records m cross join lateral jsonb_array_elements(m.payload->'levels') l where m.source_name='quest_level' and m.collection='items' and m.record_key=${String(quest)}),
  'conditions',(select coalesce(jsonb_agg(c),'[]'::jsonb) from saomd.master_records m cross join lateral jsonb_array_elements(m.payload->'conditions') c where m.source_name='quest_condition' and m.collection='quest_conditions' and m.record_key=${String(quest)}),
  'items',(select coalesce(jsonb_agg(jsonb_build_object('item_id',i.item_id,'amount',i.amount)),'[]'::jsonb) from saomd.item_inventory i where i.player_id=${user} and i.item_id in (select (c->>'condition')::bigint from saomd.master_records m cross join lateral jsonb_array_elements(m.payload->'conditions') c where m.source_name='quest_condition' and m.collection='quest_conditions' and m.record_key=${String(quest)} and c->>'condition_type'='15'))
 ) as snapshot`;
 return r[0]?.snapshot;
}
export function questRunPreflight(snapshot,selection){
 const plan=compileQuestPlan(snapshot,selection);
 if(!Array.isArray(snapshot.items))throw Error('Entry inventory missing');
 const items=new Map();
 for(const i of snapshot.items){if(!Number.isSafeInteger(i.item_id)||i.item_id<=0||!Number.isSafeInteger(i.amount)||i.amount<0||items.has(i.item_id))throw Error('Invalid entry inventory');items.set(i.item_id,i.amount);}
 return {version:1,build:555,scope:'quest-run-preflight',read_only:true,connection_authorized:false,keys_consumed:false,rewards_granted:false,
  plan,entry:plan.entry_requirements.map(r=>({...r,available:items.get(r.item_id)??0,quantity_satisfied:r.dynamic_amount?null:(items.get(r.item_id)??0)>=r.master_amount}))};
}
export function createPreflightHandler({authenticate,snapshot,health,inventory}){
 const json=(v,status=200)=>new Response(JSON.stringify(v),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'}});
 return async req=>{
  try{
   const u=new URL(req.url),path=u.pathname.split('/saomd-quest-runs').pop();
   if(req.method==='GET'&&path==='/health'&&!u.search){await health();return json({status:'ok',scope:'quest-run-preflight',mutations_enabled:false});}
   if(path!=='/preflight'&&!(path==='/inventory'&&inventory))return json({error:'Not found'},404);
   if(req.method!=='GET')return json({error:'Method not allowed'},405);
   const auth=req.headers.get('Authorization')??'';if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(auth))return json({error:'Authentication required'},401);
   const user=await authenticate(auth.slice(7));if(!user)return json({error:'Registered account required'},401);
   if(path==='/inventory'){
    if(u.search)return json({error:'Inventory takes no account or pagination parameters'},422);
    return json(await inventory(user));
   }
   const expected=['quest_id','difficulty'];if([...u.searchParams.keys()].some(k=>!expected.includes(k)))return json({error:'Invalid selection'},422);
   const v={};for(const k of expected){const xs=u.searchParams.getAll(k);if(xs.length!==1||!/^([1-9][0-9]{0,9})$/.test(xs[0]))return json({error:'Invalid selection'},422);v[k]=Number(xs[0]);}
   if(v.quest_id>2147483647||v.difficulty>255)return json({error:'Invalid selection'},422);
   try{return json(questRunPreflight(await snapshot(user,v.quest_id),v));}catch{return json({error:'Quest data unavailable or unverified type'},409);}
  }catch{return json({error:'Service unavailable'},503);}
 };
}
