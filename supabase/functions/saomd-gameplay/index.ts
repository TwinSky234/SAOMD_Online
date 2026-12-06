import postgres from 'postgres';
import {gameplayStore,rainbowEssenceState} from './store.mjs';
import {settleGameplay,cancelStrengthen} from './settlement.mjs';
import {questRandom} from './rolls.mjs';
import {readTreasureOptions} from './treasure.mjs';
import {exchangeOffers,rainbowEssenceOffer,expBoostOffer,colBoostOffer} from './exchange.mjs';
import {rankingEpExchangeStore,readRankingEpExchange,redeemRankingEpExchange} from './ranking-ep-exchange.mjs';
import {need,uuid,same,validateWitness,integer} from './contract.mjs';
import {minimumWeaponCrystalBuild,minimumWeaponCrystalScoutBuild,readEventWeaponCrystals,readWeaponCrystalScouts} from './event-weapon-crystals.mjs';
import {queueAreaCrystalReward} from './area-crystal-reward.mjs';
import {entryDecision,readEntryPolicy} from '../_shared/entry_policy.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10,
 types:{bigint:{to:20,from:[20],serialize:String,parse:(s:string)=>{const n=Number(s);need(Number.isSafeInteger(n),'Integer range');return n;}}}});
const reply=(value:unknown,status=200)=>new Response(JSON.stringify(value),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
async function body(req:Request){const reader=req.body?.getReader();need(reader,'Body required');let size=0;const chunks:Uint8Array[]=[];
 for(;;){const r=await reader!.read();if(r.done)break;size+=r.value.length;if(size>2097152){await reader!.cancel();throw Error('Body too large');}chunks.push(r.value);}
 const b=new Uint8Array(size);let at=0;for(const c of chunks){b.set(c,at);at+=c.length;}return JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(b));}
export async function handler(req:Request){try{
 const authorization=req.headers.get('Authorization')??'';if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(authorization))return reply({error:'Authentication required'},401);
 const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(authorization.slice(7))))).map(x=>x.toString(16).padStart(2,'0')).join('');
 const users=await sql`select id,player_code from saomd.players where token_sha256=${hash}`;if(users.length!==1)return reply({error:'Authentication required'},401);
 const owner=users[0].id;need(users[0].player_code,'Registered account required');const url=new URL(req.url),path=url.pathname.split('/saomd-gameplay').pop();
 if(path==='/ranking-ep-exchange'&&req.method==='GET'){
  const eventId=url.searchParams.get('event_id')??'',build=req.headers.get('X-SAOMD-Client-Build')??'';
  need(url.searchParams.size===1&&/^[1-9][0-9]{0,9}$/.test(eventId)&&/^[1-9][0-9]{0,7}$/.test(build)&&Number(build)>=61098,'Invalid EP exchange event');
  return reply(await readRankingEpExchange(rankingEpExchangeStore(sql),owner,Number(eventId),Number(build)));
 }
 if(path==='/ranking-ep-exchange/redeem'&&req.method==='POST'){
  const build=req.headers.get('X-SAOMD-Client-Build')??'';
  need(url.searchParams.size===0&&/^[1-9][0-9]{0,7}$/.test(build)&&Number(build)>=61098,'Invalid EP exchange build');
  return reply(await redeemRankingEpExchange(rankingEpExchangeStore(sql),owner,Number(build),await body(req)));
 }
 if(path==='/event-weapon-crystals'&&req.method==='GET'){
  const event=url.searchParams.get('event_id')??'',build=req.headers.get('X-SAOMD-Client-Build')??'';
  need(url.searchParams.size===1&&/^[1-9][0-9]{0,9}$/.test(event)&&/^[1-9][0-9]{0,7}$/.test(build)&&
   Number(build)>=minimumWeaponCrystalBuild,'Invalid Weapon Record Crystal event');
  const entry=entryDecision(req.headers,await readEntryPolicy(sql,Deno.env.get('SAOMD_ENTRY_POLICY')));
  if(entry.status!==200)return reply(entry,entry.status);
  return reply(await readEventWeaponCrystals(gameplayStore(sql),owner,Number(event),Number(build)));
 }
 if(path==='/weapon-crystal-scouts'&&req.method==='GET'){
  const build=req.headers.get('X-SAOMD-Client-Build')??'';
  need(url.searchParams.size===0&&/^[1-9][0-9]{0,7}$/.test(build)&&
   Number(build)>=minimumWeaponCrystalScoutBuild,'Invalid Weapon Record Crystal Scout build');
  const entry=entryDecision(req.headers,await readEntryPolicy(sql,Deno.env.get('SAOMD_ENTRY_POLICY')));
  if(entry.status!==200)return reply(entry,entry.status);
  return reply(await readWeaponCrystalScouts(gameplayStore(sql),owner,Number(build)));
 }
 if(path==='/exchange-offers'&&req.method==='GET'){
  const catalog=req.headers.get('X-SAOMD-Exchange-Catalog');
  const offers=[...exchangeOffers];
  if(catalog==='2'||catalog==='3')offers.push({...rainbowEssenceOffer,...await rainbowEssenceState(sql,owner)});
  if(catalog==='3')offers.push(expBoostOffer,colBoostOffer);
  return reply({version:1,build:555,scope:'registered-gameplay-exchange-offers',player_id:owner,offers});
 }
 if(path==='/execute'&&req.method==='POST'){
  const build=req.headers.get('X-SAOMD-Client-Build')??'';
  const clientBuild=/^[1-9][0-9]{0,7}$/.test(build)?Number(build):0;
  const input=await body(req);
  if(input?.operation==='weapon-crystal'){
   const entry=entryDecision(req.headers,await readEntryPolicy(sql,Deno.env.get('SAOMD_ENTRY_POLICY')));
   if(entry.status!==200)return reply(entry,entry.status);
  }
  return reply(await settleGameplay(gameplayStore(sql),owner,input,questRandom,{reconcileQuestMaterials:clientBuild>=61097,clientBuild}));
 }
 if(path==='/treasure'&&req.method==='GET'){
  const params=new URL(req.url).searchParams,run=params.get('run_id');
  need(params.size===1&&uuid(run),'Invalid treasure run');
  return reply(await gameplayStore(sql).transaction(async tx=>{
   need((await tx.lockPlayer(owner))?.registered,'Registered account required');
   const options=await readTreasureOptions(tx,owner,run,questRandom);
   const opened=await tx.treasureClaim(owner,run);
   return {version:1,build:555,scope:'registered-quest-treasure',player_id:owner,run_id:run,
    clear_rank:options.clear_rank,free_open_count:opened?0:1,pay_open_count:0,opened,boxes:options.boxes};
  }));
 }
 if(path==='/cancel-strengthen'&&req.method==='POST')return reply(await cancelStrengthen(gameplayStore(sql),owner,await body(req)));
 if(path==='/ability-profile'&&req.method==='POST'){
  const b=await body(req);need(b&&Object.keys(b).join(',')==='master_character_id'&&integer(b.master_character_id,1),'Invalid ability profile');
  const native=await gameplayStore(sql).transaction(async (tx:{lockPlayer:(id:string)=>Promise<unknown>,abilityProfile:(id:string,master:number)=>Promise<unknown>})=>{await tx.lockPlayer(owner);return tx.abilityProfile(owner,b.master_character_id);});
  return reply({version:1,build:555,scope:'registered-gameplay-ability-profile',player_id:owner,master_character_id:b.master_character_id,native});
 }
 if(path==='/pending'&&req.method==='GET'){
  const [state]=await sql`select
    (select receipt from saomd.gameplay_receipts where player_id=${owner} and acknowledged_at is null order by created_at limit 1) as receipt,
    exists(select 1 from saomd.gameplay_wallets where player_id=${owner}) as initialized,
    (select coalesce(jsonb_agg(jsonb_build_object('master_item_id',item_id,'amount',amount) order by item_id),'[]')
     from saomd.item_inventory where player_id=${owner} and amount>0) as items`;
  return reply({version:1,build:555,scope:'registered-gameplay-pending',player_id:owner,pending:!!state.receipt,receipt:state.receipt,
   ...(!state.receipt&&state.initialized?{saved_materials:state.items}:{})});
 }
 if(path==='/ack'&&req.method==='POST'){
  const b=await body(req);need(b&&Object.keys(b).sort().join(',')==='request_key,witness'&&uuid(b.request_key),'Invalid gameplay acknowledgement');const witness=validateWitness(b.witness);
  const build=req.headers.get('X-SAOMD-Client-Build')??'';
  const clientBuild=/^[1-9][0-9]{0,7}$/.test(build)?Number(build):0;
  return reply(await sql.begin(async tx=>{
   await tx`select id from saomd.players where id=${owner} for update`;
   const row=(await tx`select receipt from saomd.gameplay_receipts where player_id=${owner} and request_key=${b.request_key} for update`)[0];
   need(row&&same(row.receipt.after,witness),'Native reward checkpoint changed');
   await tx`update saomd.gameplay_receipts set acknowledged_at=coalesce(acknowledged_at,now()) where player_id=${owner} and request_key=${b.request_key}`;
   if(row.receipt.operation==='quest')await queueAreaCrystalReward(tx,owner,b.request_key,clientBuild);
   return {version:1,build:555,scope:'registered-gameplay-ack',player_id:owner,request_key:b.request_key,acknowledged:true};
  }));
 }
 return reply({error:'Unsupported operation'},404);
 }catch(e){const message=e instanceof Error?e.message:'Gameplay unavailable';console.warn('Gameplay operation rejected:',message.slice(0,180));return reply({error:message},409);}}
Deno.serve(handler);
