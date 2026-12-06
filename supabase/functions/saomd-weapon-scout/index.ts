import postgres from 'postgres';
import archive from './archive.json' with {type: 'json'};
import featured from './featured.json' with {type: 'json'};
import wind from './wind.json' with {type: 'json'};
import normalArchive from './restored-normal.json' with {type: 'json'};
import stepUpArchive from './restored-step-up.json' with {type: 'json'};
import {WeaponScoutError, validatePool, validateDraw, sha256, drawWeapon, acknowledgeWeapon, validateAcknowledgement, uuid, windRotation, featuredRotation, restoredNormalRotation, restoredStepUpRotation, weaponStepQuote, weaponStepGroups} from './contract.mjs';
import {readPromisedSwordPreview} from './promised-sword-preview.mjs';
import {scoutDisplayWindow} from '../_shared/scout_display_window.mjs';
// Existing SAOMD uses private opaque bearer credentials rather than Auth JWTs.
// Deploy with platform JWT verification disabled ONLY for this authenticated
// handler; every route except health resolves the token hash to its own player.
const sql = postgres(Deno.env.get('SUPABASE_DB_URL')!, {prepare:false,max:1,idle_timeout:10,connect_timeout:10,max_lifetime:60,
  types:{bigint:{to:20,from:[20],serialize:String,parse:(s:string)=>{const n=Number(s);if(!Number.isSafeInteger(n))throw Error('Integer outside JSON range');return n;}}}});
const source = validatePool(archive), catalogue = {source,digest:await sha256(source)};
const rotation = await windRotation(source,wind);
const restored = await Promise.all(featured.map(row=>featuredRotation(source,row)));
const restoredNormal=await Promise.all(normalArchive.map(row=>restoredNormalRotation(source,row)));
const restoredNormalByID=new Map(restoredNormal.map(r=>[r.source.clientId,r]));
const restoredNormalByDigest=new Map(restoredNormal.map(r=>[r.digest,r]));
const restoredNormalIDs=[...restoredNormalByID.keys()];
if(restoredNormalByID.size!==restoredNormal.length||restoredNormalByDigest.size!==restoredNormal.length)
 throw Error('Duplicate restored Weapon Scout');
const stepUp=await Promise.all(stepUpArchive.map(row=>restoredStepUpRotation(source,row)));
const stepUpByID=new Map(stepUp.map(r=>[r.source.clientId,r]));
const stepUpByDigest=new Map(stepUp.map(r=>[r.digest,r]));
const stepUpIDs=[...stepUpByID.keys()];
if(stepUpByID.size!==stepUp.length||stepUpByDigest.size!==stepUp.length)
 throw Error('Duplicate restored Weapon Step-Up');
const weaponPromo = {
 555101: [6,10011,'10011_weapon_banner.png'],
 1555101: [16,10031,'10031_weapon_banner.png'],
 1555102: [11,10021,'10021_weapon_banner.png'],
 1555103: [110041,10041,'10041_weapon_banner.png'],
} as const;
async function featuredWindow(db: typeof sql | postgres.TransactionSql, clientId:number) {
 const [row]=await db`select case
   when statement_timestamp()<starts_at then 'upcoming'
   when statement_timestamp()<ends_at then 'active'
   else 'ended' end as state, floor(extract(epoch from starts_at))::integer as starts_at,
   floor(extract(epoch from ends_at))::integer as ends_at
  from (
   select starts_at,ends_at from saomd.weapon_scout_windows where client_id=${clientId}
   union all
   select starts_at,ends_at from saomd.banners
    where active and registered_live_draw_enabled
      and starts_at>=timestamptz '2026-11-26 00:00:00+00'
      and ((${clientId}=1555102 and id='historical-alo-reborn-20023-v1') or
           (${clientId}=1555103 and historical_source_id in (20041,20042,20043)
            and provenance='personal_standard_fallback'))
  ) windows
  where ends_at>statement_timestamp()
  order by starts_at limit 1`;
 return row??{state:'ended'};
}
async function characterScoutWindow(db: typeof sql | postgres.TransactionSql, bannerId:string) {
 const [row]=await db`select case
   when not active or not registered_live_draw_enabled or starts_at is null or ends_at is null then 'ended'
   when statement_timestamp()<starts_at then 'upcoming'
   when statement_timestamp()<ends_at then 'active'
   else 'ended' end as state, floor(extract(epoch from starts_at))::integer as starts_at,
   floor(extract(epoch from ends_at))::integer as ends_at
  from saomd.banners where id=${bannerId} for share`;
 return row??{state:'ended'};
}
async function openNormalWindows(db:typeof sql|postgres.TransactionSql,clientIDs:number[],owner?:string,build=0) {
 const publicWindows=await db`select distinct on(client_id) client_id, 'active' as state,
   floor(extract(epoch from starts_at))::integer as starts_at,
   floor(extract(epoch from ends_at))::integer as ends_at
   from saomd.weapon_scout_windows
   where client_id=any(${clientIDs}::integer[]) and starts_at<=statement_timestamp()
     and ends_at>statement_timestamp()
   order by client_id,starts_at desc`;
 const preview=await readPromisedSwordPreview(db,clientIDs,owner,build);
 return preview?[...publicWindows.filter(row=>row.client_id!==preview.client_id),preview]:publicWindows;
}
async function activeStepWindow(db:postgres.TransactionSql,clientID:number,owner:string,build:number) {
 const preview=await readPromisedSwordPreview(db,[clientID],owner,build);
 if(preview)return preview.starts_at;
 const [row]=await db`select floor(extract(epoch from starts_at))::integer as starts_at
   from saomd.weapon_scout_windows where client_id=${clientID}
     and starts_at<=statement_timestamp() and ends_at>statement_timestamp()
   order by starts_at desc limit 1 for share`;
 return row?.starts_at??null;
}
const json = (data:unknown,status=200) => new Response(JSON.stringify(data), {status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
const fail = (status:number,message:string):never => {throw new WeaponScoutError(status,message);};
async function body(req:Request) {
  const reader=req.body?.getReader();if(!reader)fail(422,'Missing body');let length=0;const chunks:Uint8Array[]=[];
  while(true){const {done,value}=await reader.read();if(done)break;length+=value.length;if(length>2*1024*1024){await reader.cancel();fail(413,'Request too large');}chunks.push(value);}
  const bytes=new Uint8Array(length);let offset=0;for(const c of chunks){bytes.set(c,offset);offset+=c.length;}
  try{const result=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(bytes));if(!result||Array.isArray(result)||typeof result!=='object')fail(422,'Object required');return result;}
  catch(e){if(e instanceof WeaponScoutError)throw e;return fail(422,'Invalid JSON');}
}
function paidGate(row:any,nativeOwner:unknown,release:boolean){
 return row??(release&&nativeOwner?{enabled:true,max_count:11}:null);
}
function transaction(tx:any,release=false){return {
  lockPlayer:async(owner:string)=>{
    const rows=await tx`select p.diamonds,p.player_code,
      (select i.native_user_id::text from saomd.multiplayer_identities i where i.player_id=p.id) as native_owner
      from saomd.players p where p.id=${owner} for update of p`;
    return rows.length===1?{registered:!!rows[0].player_code,diamonds:Number(rows[0].diamonds),native_owner:rows[0].native_owner}:null;
  },
  findDraw:async(owner:string,key:string)=>{const rows=await tx`select request_fingerprint,receipt,native_after_digest from saomd.weapon_scout_draws where player_id=${owner} and request_key=${key}`;return rows.length?{fingerprint:rows[0].request_fingerprint,receipt:rows[0].receipt,nativeAfterDigest:rows[0].native_after_digest}:null;},
  pendingDraw:async(owner:string)=>(await tx`select 1 from saomd.weapon_scout_draws where player_id=${owner} and acknowledged_at is null limit 1`).length>0,
  stepDrawCount:async(owner:string,digest:string,windowStart:number)=>{
    const [row]=await tx`select count(*)::integer as steps from saomd.weapon_scout_draws
      where player_id=${owner} and request ? 'step_up' and request->>'catalog_digest'=${digest}
        and request->'step_up'->>'window_start'=${String(windowStart)}`;
    return row.steps;
  },
  rollout:async(owner:string)=>{
   const [row]=await tx`select enabled,max_count from saomd.weapon_scout_rollout where player_id=${owner}`;
   const [identity]=release&&!row?await tx`select native_user_id from saomd.multiplayer_identities where player_id=${owner}`:[];
   return paidGate(row,identity?.native_user_id,release);
  },
  tutorialEligible:async(owner:string)=>(await tx`select 1 from saomd.tutorial_scout_claims c join saomd.registered_starter_grants s on s.player_id=c.player_id where c.player_id=${owner}`).length===1,
  tutorialClaimed:async(owner:string)=>(await tx`select 1 from saomd.weapon_scout_draws where player_id=${owner} and request->>'mode'='tutorial-equipment-v1' limit 1`).length>0,
  maxNativeID:async(owner:string)=>Number((await tx`select coalesce(max(native_id),0) as id from saomd.weapon_scout_inventory where player_id=${owner}`)[0].id),
  saveDraw:async(owner:string,key:string,fingerprint:string,receipt:any,results:any[],request:any)=>{
    await tx`insert into saomd.weapon_scout_draws(player_id,request_key,draw_id,request_fingerprint,request,receipt)
      values(${owner},${key},${receipt.draw_id},${fingerprint},${tx.json(request)},${tx.json(receipt)})`;
    for(const r of results)await tx`insert into saomd.weapon_scout_inventory(player_id,native_id,master_equipment_id,draw_id)
      values(${owner},${r.native_id},${r.master_equipment_id},${receipt.draw_id})`;
  },
  debit:async(owner:string,cost:number,before:number)=>{
    const rows=await tx`update saomd.players set diamonds=diamonds-${cost} where id=${owner} and diamonds=${before} and diamonds>=${cost} returning id`;
    if(rows.length!==1)fail(409,'Wallet changed');
  },
  markAcknowledged:async(owner:string,key:string,draw:string,digest:string)=>{
    const rows=await tx`update saomd.weapon_scout_draws set acknowledged_at=coalesce(acknowledged_at,now()),native_after_digest=${digest}
      where player_id=${owner} and request_key=${key} and draw_id=${draw} returning draw_id`;
    if(rows.length!==1)fail(409,'Weapon acknowledgement changed');
  }
};}
Deno.serve(async req=>{try{
  const url=new URL(req.url),path=url.pathname.split('/saomd-weapon-scout').pop()||'/';
  if(path==='/health'&&req.method==='GET')return json({status:'ok',version:1,build:555,scope:'private-weapon-scout',ruleStatus:source.ruleStatus});
  const authorization=req.headers.get('Authorization')??'';
  if(!authorization.startsWith('Bearer ')||authorization.length<39||authorization.length>263)fail(401,'Private account credential required');
  const users=await sql`select id,player_code from saomd.players where token_sha256=${await sha256(authorization.slice(7))}`;
  if(users.length!==1)fail(401,'Invalid private account credential');const owner=String(users[0].id);
  if(!users[0].player_code)fail(409,'Registered account required');
  const installedBuild=req.headers.get('X-SAOMD-Client-Build')??'';
  const build=/^\d{1,8}$/.test(installedBuild)?Number(installedBuild):0;
  const supportsFeatured=build>=61067,supportsRestoredNormal=build>=61105,supportsStepUp=build>=61106;
  if(path==='/catalog'&&req.method==='GET'){
    const gate=await transaction(sql,supportsFeatured).rollout(owner);
    const tutorial=transaction(sql);
    const eligible=await tutorial.tutorialEligible(owner),claimed=await tutorial.tutorialClaimed(owner);
    const maxCount=gate?.enabled===true?Number(gate.max_count):0;
    const prices=[{count:1,cost:15},{count:11,cost:150}];
    const windDates=await characterScoutWindow(sql,'historical-refreshing-wind-20033-v1'),selected=maxCount>0&&windDates.state==='active';
    const townPromoFor=(id:keyof typeof weaponPromo,dates:any)=>{
      if(!supportsFeatured||dates.state!=='active'||!(id in weaponPromo))return {};
      const [master,source,key]=weaponPromo[id];
      return {townPromo:{kind:'weapon',master_banner_id:master,source_target_id:source,
       image_file:key,cache_path:'banner-preview/'+key,manifest_revision:1,starts_at:dates.starts_at,ends_at:dates.ends_at}};
    };
    const describe=(r:Pick<typeof rotation,'source'|'digest'>,dates:any)=>({version:1,build:555,scope:'registered-weapon-scout-catalog',owner,
      clientId:r.source.clientId,catalogDigest:r.digest,name:r.source.title,ruleStatus:source.ruleStatus,
      drawsEnabled:true,maxCount,prices,art:r.source.art,groups:r.source.groups,
      ...scoutDisplayWindow(dates.starts_at,dates.ends_at),
      ...townPromoFor(r.source.clientId as keyof typeof weaponPromo,dates)});
    const startDashDates=supportsFeatured&&maxCount>0?
      await characterScoutWindow(sql,'historical-start-dash-20011-v1'):{state:'ended'};
    const rotations:any[]=selected?[describe(rotation,windDates)]:[];
    if(supportsFeatured&&maxCount>0)for(const r of restored){
      const dates=await featuredWindow(sql,r.source.clientId);
      if(dates.state==='active')rotations.push(describe(r,dates));
    }
    if(supportsRestoredNormal&&maxCount>0)for(const dates of await openNormalWindows(sql,restoredNormalIDs)){
      const candidate=restoredNormalByID.get(Number(dates.client_id));
      if(candidate)rotations.push(describe(candidate,dates));
    }
    if(supportsStepUp&&maxCount===11)for(const dates of await openNormalWindows(sql,stepUpIDs,owner,build)){
      const candidate=stepUpByID.get(Number(dates.client_id));
      if(!candidate)continue;
      const sequence=await transaction(sql).stepDrawCount(owner,candidate.digest,dates.starts_at);
      const quote=weaponStepQuote(candidate.source,dates.starts_at,sequence);
      if(!quote)continue;
      const step=candidate.source.steps[quote.step-1];
      rotations.push({...describe(candidate,dates), prices:[{count:11,cost:step.cost}],
        art:{kind:'scheduled-original',key:step.artKey},groups:weaponStepGroups(candidate.source,step),step_up:quote,
        featuredEquipmentIds:candidate.source.featured.map((weapon:{equipmentId:number})=>weapon.equipmentId)});
    }
    return json({version:1,build:555,scope:'registered-weapon-scout-catalog',owner,clientId:555101,catalogDigest:catalogue.digest,
      name:source.title,ruleStatus:source.ruleStatus,drawsEnabled:maxCount>0,maxCount,
      prices,art:{kind:'bundled-default',key:'dream_stage_default.jpg'},groups:source.groups,
      ...townPromoFor(555101,startDashDates),
      ...(selected?{rotation:describe(rotation,windDates)}:{}),
      ...(supportsFeatured?{rotations}:{}),
      tutorial:{version:1,mode:'tutorial-equipment-v1',clientId:555105,type:5,cost:0,eligible,claimed,ruleStatus:source.ruleStatus}});
  }
  if(path==='/draw'&&req.method==='POST'){
    const request=validateDraw(await body(req)),fingerprint=await sha256(request);
    const receipt=await sql.begin(async tx=>{
      await tx`set local statement_timeout='5s'`;
      const extra=restored.find(r=>r.digest===request.catalog_digest);
      const normal=restoredNormalByDigest.get(request.catalog_digest);
      const step=stepUpByDigest.get(request.catalog_digest);
      const selected=request.catalog_digest===rotation.digest?rotation:extra??normal??step;
      const state=selected===rotation?(await characterScoutWindow(tx,'historical-refreshing-wind-20033-v1')).state:
       extra?(supportsFeatured?(await featuredWindow(tx,extra.source.clientId)).state:'ended'):
       normal?(supportsRestoredNormal&&(await openNormalWindows(tx,[normal.source.clientId])).length?'active':'ended'):
       step&&!supportsStepUp?'ended':null;
      const priced=selected?{...selected,rotationState:()=>state,
        ...(step?{stepWindow:()=>activeStepWindow(tx,step.source.clientId,owner,build)}:{})}:catalogue;
      return drawWeapon(transaction(tx,supportsFeatured),owner,request,priced,fingerprint);
    });
    return json(receipt);
  }
  if((path==='/pending'||path==='/status')&&req.method==='GET'){
    const key=url.searchParams.get('request_key');if(path==='/status'&&!uuid(key))fail(422,'Invalid request key');
    const rows=path==='/pending'?
      await sql`select receipt,acknowledged_at from saomd.weapon_scout_draws where player_id=${owner} and acknowledged_at is null limit 1`:
      await sql`select receipt,acknowledged_at from saomd.weapon_scout_draws where player_id=${owner} and request_key=${key}`;
    return json({version:1,build:555,scope:'registered-weapon-scout-status',owner,pending:rows.length>0&&!rows[0].acknowledged_at,
      acknowledged:rows.length>0&&!!rows[0].acknowledged_at,receipt:rows[0]?.receipt??null});
  }
  if(path==='/ack'&&req.method==='POST'){
    const input=validateAcknowledgement(await body(req));
    return json(await sql.begin(async tx=>{await tx`set local statement_timeout='5s'`;return acknowledgeWeapon(transaction(tx),owner,input);}));
  }
  fail(404,'Not found');
}catch(e){return json({error:e instanceof WeaponScoutError?e.message:'Weapon Scout unavailable'},e instanceof WeaponScoutError?e.status:500);}});
