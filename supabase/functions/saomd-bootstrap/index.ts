/** Public bootstrap service (deployment requires verify_jwt=false). No draw writes. */
import postgres from 'postgres';
import {manifestFor, parseManifestRequest, parseRegistration, publicPlayer} from './contract.mjs';
import {entryDecision,entryPolicy,readEntryPolicy} from '../_shared/entry_policy.mjs';

const sql = postgres(Deno.env.get('SUPABASE_DB_URL')!, {
  prepare: false, max: 2, idle_timeout: 10, connect_timeout: 10, max_lifetime: 60,
  types: {bigint: {to:20,from:[20],serialize:String,parse:(s: string)=>{
    const value = Number(s);
    if (!Number.isSafeInteger(value)) throw new Error('Integer exceeds JSON range');
    return value;
  }}}
});
const DEFAULT_REGISTERED_PLAYER_CAP = 20;
const registeredPlayerCap = Number(Deno.env.get('SAOMD_NEW_PLAYER_CAP') ?? DEFAULT_REGISTERED_PLAYER_CAP);
const validRegisteredPlayerCap = Number.isSafeInteger(registeredPlayerCap) &&
  registeredPlayerCap >= 1 && registeredPlayerCap <= 2147483647;
console.info('SAOMD total and hourly registration cap', validRegisteredPlayerCap ? registeredPlayerCap : 'invalid configuration');
const JSON_HEADERS = {'Content-Type':'application/json','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'};
class ApiError extends Error {
  constructor(public status: number, message: string){super(message);}
}
function reject(status: number,message: string): never {throw new ApiError(status,message);}
function json(body: unknown, status=200): Response {
  return new Response(JSON.stringify(body),{status,headers:JSON_HEADERS});
}
async function hash(text: string): Promise<string> {
  const bytes = await crypto.subtle.digest('SHA-256',new TextEncoder().encode(text));
  return [...new Uint8Array(bytes)].map(n=>n.toString(16).padStart(2,'0')).join('');
}
async function readSmallObject(req: Request): Promise<unknown> {
  if (!(req.headers.get('content-type') ?? '').toLowerCase().startsWith('application/json')) reject(415,'JSON required');
  const reader=req.body?.getReader(); if (!reader) reject(422,'Body required');
  const chunks: Uint8Array[]=[]; let size=0;
  while(true){
    const {value,done}=await reader.read(); if(done)break;
    size+=value.byteLength; if(size>512){await reader.cancel();reject(413,'Body too large');}
    chunks.push(value);
  }
  const combined=new Uint8Array(size);let offset=0;
  for(const chunk of chunks){combined.set(chunk,offset);offset+=chunk.byteLength;}
  try {return JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(combined));}
  catch {return reject(422,'Invalid JSON');}
}
function setting(name:string, fallback:number, min:number, max:number):number {
  const raw=Deno.env.get(name);if(raw==null)return fallback;
  const parsed=Number(raw);
  if(!Number.isSafeInteger(parsed)||parsed<min||parsed>max) throw new Error('Invalid server configuration: '+name);
  return parsed;
}
function publicCode():string {
  const random=crypto.getRandomValues(new Uint8Array(10));
  return 'SAO-'+[...random].map(n=>n.toString(16).padStart(2,'0')).join('').toUpperCase();
}
async function register(req:Request):Promise<Response>{
  let data:ReturnType<typeof parseRegistration>;
  try{data=parseRegistration(await readSmallObject(req));}
  catch(e){if(e instanceof ApiError)throw e;return reject(422,'Invalid registration contract');}
  const tokenHash=await hash(data.credential);
  // Replaying the same credential never creates a second account, even if new
  // registration has subsequently been paused by the operator.
  const existing=await sql`select id,player_code from saomd.players where token_sha256=${tokenHash}`;
  if(existing.length)return json(publicPlayer(existing[0],false));
  if(Deno.env.get('SAOMD_ENABLE_PLAYER_REGISTRATION')!=='true')reject(503,'New registration is not enabled');
  const pepper=Deno.env.get('SAOMD_REGISTRATION_RATE_PEPPER');
  if(!pepper||pepper.length<32)reject(503,'Registration rate limiting is not configured');
  if(!validRegisteredPlayerCap) throw new Error('Invalid server configuration: SAOMD_NEW_PLAYER_CAP');
  const diamonds=setting('SAOMD_NEW_PLAYER_DIAMONDS',0,0,10000);
  // The platform must sanitize CF-Connecting-IP; if it is absent, all callers
  // share the conservative 'unknown' quota. This is defense in depth, not a WAF.
  const peer=(req.headers.get('CF-Connecting-IP')||'unknown').trim().slice(0,96);
  const ipBucket=await hash(pepper+'|peer|'+peer);
  const globalBucket=await hash(pepper+'|global');
  const now=new Date();const hour=new Date(Date.UTC(now.getUTCFullYear(),now.getUTCMonth(),now.getUTCDate(),now.getUTCHours()));
  const result=await sql.begin(async tx=>{
    // Serialize new account creation to enforce the global cap and quota under concurrency.
    await tx`select pg_advisory_xact_lock(555, 300)`;
    const retry=await tx`select id,player_code from saomd.players where token_sha256=${tokenHash}`;
    if(retry.length)return {row:retry[0],created:false};
    const count=await tx`select count(*)::integer as total from saomd.players where player_code is not null`;
    if(count[0].total>=registeredPlayerCap)reject(503,'Registration capacity reached');
    for (const bucket of [globalBucket,ipBucket]) {
      const updated=await tx`insert into saomd.registration_quota(bucket_sha256,window_start,hits)
        values(${bucket},${hour.toISOString()},1)
        on conflict(bucket_sha256,window_start) do update
        set hits=registration_quota.hits+1
        where registration_quota.hits<${registeredPlayerCap}
        returning hits`;
      if(!updated.length)reject(429,'Registration temporarily rate limited');
    }
    for(let attempts=0;attempts<5;attempts++){
      const code=publicCode();const id=crypto.randomUUID();
      const inserted=await tx`insert into saomd.players(id,display_name,token_sha256,diamonds,player_code)
        values(${id},${'Adventurer'},${tokenHash},${diamonds},${code})
        on conflict do nothing returning id,player_code`;
      if(inserted.length){
        // Publish both Scout permissions in the same transaction as the player.
        await tx`insert into saomd.registered_scout_rollout(player_id,enabled,max_count) values(${id},true,11)`;
        await tx`insert into saomd.weapon_scout_rollout(player_id,enabled,max_count) values(${id},true,11)`;
        return {row:inserted[0],created:true};
      }
      const concurrent=await tx`select id,player_code from saomd.players where token_sha256=${tokenHash}`;
      if(concurrent.length)return {row:concurrent[0],created:false};
    }
    return reject(503,'Could not allocate player code');
  });
  return json(publicPlayer(result.row,result.created),result.created?201:200);
}
async function manifest(url:URL):Promise<Response>{
  let query:ReturnType<typeof parseManifestRequest>;
  try{query=parseManifestRequest(url);}catch{return reject(422,'Invalid content manifest request');}
  const found=await sql`select channel,revision,min_client_build,max_client_build,required
    from saomd.content_releases where channel=${query.channel} and status='published'
      and min_client_build<=${query.build}
      and (max_client_build is null or max_client_build>=${query.build})
    order by revision desc limit 1`;
  if(!found.length)return json(manifestFor(null,[]));
  const release=found[0];
  const files=await sql`select logical_path,storage_key,byte_size,sha256,media_type
    from saomd.content_files where channel=${release.channel} and revision=${release.revision}
    order by logical_path`;
  // Metadata never contains bearer credentials. A pilot revision is published
  // separately from 'stable', preventing accidental automatic broad rollout.
  return json(manifestFor(release,files));
}

Deno.serve(async req=>{
  try {
    const url=new URL(req.url);
    const path=url.pathname.split('/saomd-bootstrap').pop()||'/';
    if(req.method==='GET'&&path==='/entry/status'){
      const raw=await readEntryPolicy(sql,Deno.env.get('SAOMD_ENTRY_POLICY'));
      const policy=entryPolicy(raw);
      const {maintenance,minimum_build,maintenance_start_unix,maintenance_end_unix}=policy;
      const response=json({maintenance,minimum_build,maintenance_start_unix,maintenance_end_unix,
        message:maintenance?entryDecision(req.headers,raw).message:undefined});
      response.headers.set('Access-Control-Allow-Origin','https://saomd-live.vercel.app');
      return response;
    }
    if(req.method==='GET'&&path==='/entry')return json(entryDecision(req.headers,await readEntryPolicy(sql,Deno.env.get('SAOMD_ENTRY_POLICY'))));
    if(req.method==='POST'&&path==='/register'){
      const entry=entryDecision(req.headers,await readEntryPolicy(sql,Deno.env.get('SAOMD_ENTRY_POLICY')));
      return entry.status===200?await register(req):json(entry,entry.status);
    }
    if(req.method==='GET'&&path==='/manifest')return await manifest(url);
    return json({error:'Not found'},404);
  } catch(e) {
    if(e instanceof ApiError){
      const response=json({error:e.message},e.status);
      if(e.status===429)response.headers.set('Retry-After','3600');
      return response;
    }
    // Never print the request body, secret credential, token hash or SQL query.
    console.error('SAOMD bootstrap failure', e instanceof Error?e.name:'unknown');
    return json({error:'Bootstrap unavailable'},503);
  }
});
