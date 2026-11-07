import postgres from 'postgres';
import archive from './archive.json' with {type: 'json'};
import wind from './wind.json' with {type: 'json'};
import {WeaponScoutError, validatePool, validateDraw, sha256, drawWeapon, acknowledgeWeapon, validateAcknowledgement, uuid, windRotation, weaponRotationState} from './contract.mjs';
// Existing SAOMD uses private opaque bearer credentials rather than Auth JWTs.
// Deploy with platform JWT verification disabled ONLY for this authenticated
// handler; every route except health resolves the token hash to its own player.
const sql = postgres(Deno.env.get('SUPABASE_DB_URL')!, {prepare:false,max:1,idle_timeout:10,connect_timeout:10,max_lifetime:60,
  types:{bigint:{to:20,from:[20],serialize:String,parse:(s:string)=>{const n=Number(s);if(!Number.isSafeInteger(n))throw Error('Integer outside JSON range');return n;}}}});
const source = validatePool(archive), catalogue = {source,digest:await sha256(source)};
const rotation = await windRotation(source,wind);
const json = (data:unknown,status=200) => new Response(JSON.stringify(data), {status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
const fail = (status:number,message:string):never => {throw new WeaponScoutError(status,message);};
async function body(req:Request) {
  const reader=req.body?.getReader();if(!reader)fail(422,'Missing body');let length=0;const chunks:Uint8Array[]=[];
  while(true){const {done,value}=await reader.read();if(done)break;length+=value.length;if(length>2*1024*1024){await reader.cancel();fail(413,'Request too large');}chunks.push(value);}
  const bytes=new Uint8Array(length);let offset=0;for(const c of chunks){bytes.set(c,offset);offset+=c.length;}
  try{const result=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(bytes));if(!result||Array.isArray(result)||typeof result!=='object')fail(422,'Object required');return result;}
  catch(e){if(e instanceof WeaponScoutError)throw e;return fail(422,'Invalid JSON');}
}
function transaction(tx:any){return {
  lockPlayer:async(owner:string)=>{
    const rows=await tx`select p.diamonds,p.player_code,
      (select i.native_user_id::text from saomd.multiplayer_identities i where i.player_id=p.id) as native_owner
      from saomd.players p where p.id=${owner} for update of p`;
    return rows.length===1?{registered:!!rows[0].player_code,diamonds:Number(rows[0].diamonds),native_owner:rows[0].native_owner}:null;
  },
  findDraw:async(owner:string,key:string)=>{const rows=await tx`select request_fingerprint,receipt,native_after_digest from saomd.weapon_scout_draws where player_id=${owner} and request_key=${key}`;return rows.length?{fingerprint:rows[0].request_fingerprint,receipt:rows[0].receipt,nativeAfterDigest:rows[0].native_after_digest}:null;},
  pendingDraw:async(owner:string)=>(await tx`select 1 from saomd.weapon_scout_draws where player_id=${owner} and acknowledged_at is null limit 1`).length>0,
  rollout:async(owner:string)=>(await tx`select enabled,max_count from saomd.weapon_scout_rollout where player_id=${owner}`)[0],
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
  if(path==='/catalog'&&req.method==='GET'){
    const gate=(await sql`select enabled,max_count from saomd.weapon_scout_rollout where player_id=${owner}`)[0];
    const tutorial=transaction(sql);
    const eligible=await tutorial.tutorialEligible(owner),claimed=await tutorial.tutorialClaimed(owner);
    const maxCount=gate?.enabled===true?Number(gate.max_count):0;
    const prices=[{count:1,cost:15},{count:11,cost:150}];
    const selected=maxCount>0&&weaponRotationState(rotation,Date.now())==='active';
    return json({version:1,build:555,scope:'registered-weapon-scout-catalog',owner,clientId:555101,catalogDigest:catalogue.digest,
      name:source.title,ruleStatus:source.ruleStatus,drawsEnabled:maxCount>0,maxCount,
      prices,art:{kind:'bundled-default',key:'dream_stage_default.jpg'},groups:source.groups,
      ...(selected?{rotation:{version:1,build:555,scope:'registered-weapon-scout-catalog',owner,
        clientId:rotation.source.clientId,catalogDigest:rotation.digest,name:rotation.source.title,ruleStatus:source.ruleStatus,
        drawsEnabled:true,maxCount,prices,art:rotation.source.art,groups:rotation.source.groups}}:{}),
      tutorial:{version:1,mode:'tutorial-equipment-v1',clientId:555105,type:5,cost:0,eligible,claimed,ruleStatus:source.ruleStatus}});
  }
  if(path==='/draw'&&req.method==='POST'){
    const request=validateDraw(await body(req)),fingerprint=await sha256(request);
    const receipt=await sql.begin(async tx=>{
      await tx`set local statement_timeout='5s'`;
      const selected=request.catalog_digest===rotation.digest?
        {...rotation,rotationState:()=>weaponRotationState(rotation,Date.now())}:catalogue;
      return drawWeapon(transaction(tx),owner,request,selected,fingerprint);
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
