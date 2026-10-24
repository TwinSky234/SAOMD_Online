import catalog from './catalog.json' with { type: 'json' };
import importAuth from './import-auth.json' with { type: 'json' };
import lab from './lab-release.json' with { type: 'json' };
import { BUCKET, indexCatalog, sha256, authorized } from './contract.mjs';

const {aliases,objects}=indexCatalog(catalog);
const base=Deno.env.get('SUPABASE_URL')!;
const admin=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const adminHeaders={Authorization:'Bearer '+admin,apikey:admin};
const json=(data:unknown,status=200)=>new Response(JSON.stringify(data),{
  status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
const publicUrl=(file:any)=>base+'/storage/v1/object/public/'+BUCKET+'/'+file.storage_key;

Deno.serve(async(req)=>{
  try {
    const url=new URL(req.url);
    const prefix='/saomd-original-assets';
    const at=url.pathname.indexOf(prefix);
    const path=at<0?url.pathname:url.pathname.slice(at+prefix.length);
    if (req.method==='GET' && path==='/catalog') return json(catalog);
    // Immutable lab manifest names only. No bootstrap/stable release is changed.
    if ((req.method==='GET'||req.method==='HEAD') && Object.hasOwn(lab.routes,path)) {
      const body=(lab.routes as Record<string,string>)[path];
      return new Response(req.method==='HEAD'?null:body,{headers:{
        'Content-Type':'application/json','Cache-Control':/\/[a-f0-9]{32}\.manifest$/.test(path)?'public, max-age=31536000, immutable':'public, max-age=60',
        'X-SAOMD-Release-Scope':lab.scope,'X-Content-Type-Options':'nosniff'}});
    }
    if ((req.method==='GET'||req.method==='HEAD') && aliases.has(path)) {
      const file=aliases.get(path);
      const headers=new Headers();
      for(const key of ['range','if-range','if-none-match','if-modified-since']) {
        const value=req.headers.get(key); if(value) headers.set(key,value);
      }
      const upstream=await fetch(publicUrl(file),{method:req.method,headers});
      if(![200,206,304,416].includes(upstream.status)) return json({error:'asset unavailable'},404);
      const out=new Headers();
      for(const key of ['content-type','content-length','content-range','accept-ranges','etag','last-modified']) {
        const value=upstream.headers.get(key);if(value)out.set(key,value);
      }
      out.set('X-Content-SHA256',file.sha256);
      out.set('X-Content-Type-Options','nosniff');
      out.set('Cache-Control','public, max-age=31536000, immutable');
      return new Response(upstream.body,{status:upstream.status,headers:out});
    }
    if(req.method==='PUT' && path.startsWith('/objects/')) {
      if(!await authorized(req.headers.get('authorization'),importAuth)) return json({error:'unauthorized'},401);
      const file=objects.get(path.slice('/objects/'.length));
      if(!file)return json({error:'unlisted object'},404);
      if(Number(req.headers.get('content-length'))!==file.byte_size)return json({error:'size mismatch'},422);
      const reader=req.body?.getReader();if(!reader)return json({error:'empty body'},422);
      const bytes=new Uint8Array(file.byte_size);let count=0;
      while(true) {
        const {value,done}=await reader.read();if(done)break;
        if(count+value.length>bytes.length){await reader.cancel();return json({error:'size mismatch'},422);}
        bytes.set(value,count);count+=value.length;
      }
      if(count!==bytes.length || await sha256(bytes)!==file.sha256)return json({error:'identity mismatch'},422);
      // Immutable objects: never overwrite an existing storage object.
      const bucket=await fetch(base+'/storage/v1/bucket/'+BUCKET,{headers:adminHeaders});
      const bucketResult=await bucket.json().catch(()=>({}));
      const absent=bucket.status===404 || (bucket.status===400 &&
        (String(bucketResult.statusCode)==='404' || bucketResult.error==='Bucket not found'));
      if(absent) {
        const created=await fetch(base+'/storage/v1/bucket',{method:'POST',headers:{...adminHeaders,'Content-Type':'application/json'},
          body:JSON.stringify({id:BUCKET,name:BUCKET,public:true,file_size_limit:8388608})});
        if(!created.ok) return json({error:'bucket creation failed'},502);
      } else if(!bucket.ok) return json({error:'bucket unavailable',upstream_status:bucket.status},502);
      const uploaded=await fetch(base+'/storage/v1/object/'+BUCKET+'/'+file.storage_key,{
        method:'POST',headers:{...adminHeaders,'Content-Type':'application/octet-stream','Cache-Control':'31536000','x-upsert':'false'},body:bytes});
      if(!uploaded.ok) {
        // A retry is accepted only after verifying the already stored bytes.
        const existing=await fetch(publicUrl(file));
        if(!existing.ok || await sha256(new Uint8Array(await existing.arrayBuffer()))!==file.sha256)
          return json({error:'immutable upload failed'},502);
      }
      return json({ok:true,sha256:file.sha256,byte_size:count});
    }
    return json({error:'not found'},404);
  }catch {return json({error:'asset service failure'},500);}
});
