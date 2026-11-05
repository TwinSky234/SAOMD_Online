// Existing Android P4.26 read-only content contract; separate from iOS packs.
import postgres from 'postgres';
import {defaultScoutPath,defaultScoutResponse} from './default_scout_asset.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10});
const json=(data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
const valid=(p:unknown)=>typeof p==='string'&&/^banner-preview\/[A-Za-z0-9._-]+\.png$/.test(p);
Deno.serve(async(req:Request)=>{
 if(req.method!=='GET'&&req.method!=='HEAD')return json({error:'GET required'},405);
 const url=new URL(req.url),path=url.pathname.split('/saomd-content').pop();
 try{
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
   if(!row)return json({error:'Content not found'},404);
   const bytes=new Uint8Array(row.data);
   const hash=[...new Uint8Array(await crypto.subtle.digest('SHA-256',bytes))].map(b=>b.toString(16).padStart(2,'0')).join('');
   if(bytes.length!==Number(row.size_bytes)||bytes.length>8388608||hash!==row.sha256||row.mime_type!=='image/png')return json({error:'Content integrity failure'},503);
   return new Response(req.method==='HEAD'?null:bytes,{headers:{'Content-Type':'image/png','Content-Length':String(bytes.length),
    'X-Content-SHA256':hash,'X-Content-Type-Options':'nosniff','Cache-Control':'no-store'}});
  }
  return json({error:'Not found'},404);
 }catch{return json({error:'Content unavailable'},503);}
});
