import postgres from 'postgres';
import {contentPlan} from '../_shared/content_packs.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10});
const json=(data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
// Gateway JWT verification stays enabled. Returns public content metadata only;
// no account credentials, progress, inventory or writable operations are used.
Deno.serve(async(req:Request)=>{
 if(req.method!=='GET')return json({error:'GET required'},405);
 const u=new URL(req.url),build=u.searchParams.get('build');
 if(!build||!/^\d{1,8}$/.test(build)||Number(build)<1||[...u.searchParams.keys()].some(k=>k!=='build'))return json({error:'Invalid build'},422);
 try{
  // One database statement gives one consistent snapshot and database time.
  // Choose the latest published supported revision; a disabled revision is an
  // explicit withdrawal and must not fall back to an older enabled revision.
  const [snapshot]=await sql`
   with selected as (
    select distinct on (id) * from saomd.ios_content_packs
    where status='published' and id not like 'preview-61106-%'
      and min_client_build<=${Number(build)} and max_client_build>=${Number(build)}
    order by id,revision desc
   )
   select to_char(statement_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') as server_time,
    coalesce((select jsonb_agg(jsonb_build_object(
     'id',p.id,'revision',p.revision,'kind',p.kind,'source_sha256',p.source_sha256,
     'min_client_build',p.min_client_build,'max_client_build',p.max_client_build,
     'enabled',p.enabled,'starts_at',p.starts_at,'ends_at',p.ends_at,
     'dependencies_verified',p.dependencies_verified,'dependencies',p.dependencies,
     'files',coalesce((select jsonb_agg(jsonb_build_object('path',f.logical_path,'bytes',f.byte_size,'sha256',f.sha256) order by f.logical_path)
       from saomd.ios_content_pack_files f where f.pack_id=p.id and f.revision=p.revision),'[]'::jsonb)
    ) order by p.id) from selected p),'[]'::jsonb) as packs`;
  const plan=contentPlan(snapshot.packs,snapshot.server_time,Number(build));
  // No published core means this is not a bootable downloadable release.
  const bootable=['core','tutorial','main'].every(kind=>plan.packs.some((p:{kind:string})=>p.kind===kind));
  return json({...plan,release_ready:bootable});
 }catch{return json({error:'Content release unavailable'},503);}
});
