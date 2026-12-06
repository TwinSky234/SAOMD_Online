// Existing Android P4.26 read-only content contract; separate from iOS packs.
import postgres from 'postgres';
import {defaultScoutPath,defaultScoutResponse} from './default_scout_asset.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10});
const json=(data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
const valid=(p:unknown)=>typeof p==='string'&&/^banner-preview\/[A-Za-z0-9._-]+\.png$/.test(p);
const scoutArtKey=/^[A-Za-z0-9][A-Za-z0-9_.-]{0,123}[.]png$/;
async function scoutArtPins(url: URL) {
 const keys=url.searchParams.getAll('key');
 if(url.searchParams.size!==keys.length||keys.length<1||keys.length>32||
    new Set(keys).size!==keys.length||keys.some(key=>!scoutArtKey.test(key)))
  return json({error:'Invalid Scout artwork keys'},422);
 const rows=await sql`with requested(key) as (select unnest(${keys}::text[])),
  archived as (
   select r.key,min(a.archive_path) as archive_path,min(a.sha256) as sha256,min(a.byte_size) as bytes
   from requested r join saomd.scout_archive_urls a on regexp_replace(a.archive_path,'^.*/','')=r.key
   where a.archive_path ~ '^([A-Za-z0-9_-]+/)*[A-Za-z0-9][A-Za-z0-9_.-]*[.]png$'
    and a.byte_size between 1 and 4194304
   group by r.key having count(distinct (a.sha256,a.byte_size))=1
  )
  select r.key,
   coalesce(c.sha256,a.sha256) as sha256,coalesce(c.size_bytes,a.bytes)::integer as bytes,
   case when c.path is null then a.archive_path end as archive_path
  from requested r left join archived a on a.key=r.key
  left join saomd.content_assets c on c.path='banner-preview/'||r.key
   and c.active and c.mime_type='image/png' and c.data is not null and c.size_bytes between 1 and 4194304
  where c.path is not null or a.key is not null`;
 const files=Object.fromEntries(rows.filter(r=>/^[a-f0-9]{64}$/.test(r.sha256))
  .map(r=>[r.key,{sha256:r.sha256,bytes:r.bytes,source:r.archive_path?'archive':'asset',
   ...(r.archive_path?{path:r.archive_path}:{})}]));
 return json({schema:1,version:'ios-scout-art-live-1',files});
}
async function archiveImage(req: Request, url: URL) {
 const entry=url.searchParams.get('path'), digest=url.searchParams.get('sha256');
 if(url.searchParams.size!==2||!entry||entry.length>256||!digest||!/^[a-f0-9]{64}$/.test(digest))
  return json({error:'Invalid archive URL'},422);
 return await archiveResponse(req,entry,digest);
}
async function archiveResponse(req: Request, entry: string, digest: string) {
 const [file]=await sql`select origin,location,byte_size from saomd.scout_archive_urls
  where archive_path=${entry} and sha256=${digest}`;
 if(!file)return json({error:'Archive image not found'},404);
 const size=Number(file.byte_size);
 let bytes: Uint8Array;
 if(file.origin==='database'){
  const [source]=await sql`select data from saomd.content_source_assets
   where art_file=${file.location} and sha256=${digest} and size_bytes=${size}`;
  if(!source)return json({error:'Archive image unavailable'},503);
  bytes=new Uint8Array(source.data);
 }else{
  const origin=Deno.env.get('SUPABASE_URL'), key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if(!origin||!key)throw Error('Archive storage unavailable');
  const object=file.location.split('/').map(encodeURIComponent).join('/');
  const result=await fetch(`${origin}/storage/v1/object/authenticated/saomd-scout-archive/${object}`,{
   headers:{Authorization:`Bearer ${key}`,apikey:key},redirect:'error',signal:AbortSignal.timeout(10000)
  });
  if(!result.ok||Number(result.headers.get('Content-Length'))!==size){
   await result.body?.cancel();
   return json({error:'Archive image unavailable'},503);
  }
  bytes=new Uint8Array(await result.arrayBuffer());
 }
 const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)))
  .map(b=>b.toString(16).padStart(2,'0')).join('');
 if(bytes.length!==size||hash!==digest)return json({error:'Archive image integrity failure'},503);
 return new Response(req.method==='HEAD'?null:bytes,{headers:{
  'Content-Type':'image/png','Content-Length':String(size),'X-Content-SHA256':hash,
  'X-Content-Type-Options':'nosniff','Cache-Control':'public, max-age=31536000, immutable'
 }});
}
async function releasedEventBanner(req: Request, filename: string) {
 const matches=await sql`select distinct sha256,byte_size from saomd.event_rotation_art
  where regexp_replace(logical_path,'^.*/','')=${filename} limit 2`;
 if(matches.length!==1)return json({error:'Content not found'},404);
 const {sha256:digest,byte_size:size}=matches[0];
 const root='https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/';
 const res=await fetch(root+digest+'/'+encodeURIComponent(filename),{
  redirect:'error',signal:AbortSignal.timeout(8000)
 });
 if(!res.ok||Number(res.headers.get('Content-Length'))!==size){
  await res.body?.cancel();
  return json({error:'Event artwork unavailable'},503);
 }
 const bytes=new Uint8Array(await res.arrayBuffer());
 const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)))
  .map(b=>b.toString(16).padStart(2,'0')).join('');
 if(bytes.length!==size||hash!==digest)return json({error:'Event artwork integrity failure'},503);
 return new Response(req.method==='HEAD'?null:bytes,{headers:{
  'Content-Type':'image/png','Content-Length':String(size),'X-Content-SHA256':hash,
  'X-Content-Type-Options':'nosniff','Cache-Control':'public, max-age=3600'
 }});
}
Deno.serve(async(req:Request)=>{
 if(req.method!=='GET'&&req.method!=='HEAD')return json({error:'GET required'},405);
 const url=new URL(req.url),path=url.pathname.split('/saomd-content').pop();
 try{
  if(path==='/archive')return await archiveImage(req,url);
  if(path==='/scout-pins'&&req.method==='GET')return await scoutArtPins(url);
  if(path==='/manifest'){
   const assets=await sql`select path,sha256,size_bytes,mime_type,revision from saomd.content_assets where active and data is not null order by path limit 129`;
   const total=assets.reduce((n,r)=>n+Number(r.size_bytes),0);
   if(assets.length>128||total>64*1024*1024||assets.some(r=>!valid(r.path)||r.mime_type!=='image/png'||Number(r.size_bytes)<1||Number(r.size_bytes)>8388608||!/^[a-f0-9]{64}$/.test(r.sha256)))return json({error:'Content catalogue unavailable'},503);
   return json({scope:'saomd-content-manifest-v1',revision:assets.reduce((n,r)=>Math.max(n,Number(r.revision)),0),
    min_client_build:555,max_client_build:555,assets,total_download_bytes:total});
  }
  if(path==='/asset'){
   const name=url.searchParams.get('path');if(name===defaultScoutPath)return defaultScoutResponse(req.method);
   if(!valid(name))return json({error:'Invalid content path'},422);
   const [row]=await sql`select data,sha256,size_bytes,mime_type from saomd.content_assets where path=${name} and active and data is not null`;
   if(!row){
    if(name==='banner-preview/10011_weapon_top_s.png')return await archiveResponse(req,
     '001/10011_weapon_top_s.png','77ee9a55f8963327883679cf900c18fd722db54b2b47ab2f51218f0daf471b2d');
    return await releasedEventBanner(req,name!.slice('banner-preview/'.length));
   }
   const bytes=new Uint8Array(row.data);
   const hash=[...new Uint8Array(await crypto.subtle.digest('SHA-256',bytes))].map(b=>b.toString(16).padStart(2,'0')).join('');
   if(bytes.length!==Number(row.size_bytes)||bytes.length>8388608||hash!==row.sha256||row.mime_type!=='image/png')return json({error:'Content integrity failure'},503);
   return new Response(req.method==='HEAD'?null:bytes,{headers:{'Content-Type':'image/png','Content-Length':String(bytes.length),
    'X-Content-SHA256':hash,'X-Content-Type-Options':'nosniff','Cache-Control':'no-store'}});
  }
  return json({error:'Not found'},404);
 }catch{return json({error:'Content unavailable'},503);}
});
