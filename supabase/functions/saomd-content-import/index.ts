import postgres from "postgres";

const sql=postgres(Deno.env.get("SUPABASE_DB_URL")!,{
  prepare:false,max:1,idle_timeout:10,connect_timeout:10,max_lifetime:60
});

const json=(data:unknown,status=200)=>new Response(JSON.stringify(data),{
  status,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}
});

async function sha256Text(text:string){
  const bytes=new TextEncoder().encode(text);
  const hash=new Uint8Array(await crypto.subtle.digest("SHA-256",bytes));
  return Array.from(hash,b=>b.toString(16).padStart(2,"0")).join("");
}
async function sha256Bytes(bytes:Uint8Array){
  const hash=new Uint8Array(await crypto.subtle.digest("SHA-256",bytes));
  return Array.from(hash,b=>b.toString(16).padStart(2,"0")).join("");
}
function png(bytes:Uint8Array){
  const sig=[0x89,0x50,0x4e,0x47,0x0d,0x0a,0x1a,0x0a];
  return bytes.length>=8 && sig.every((v,i)=>bytes[i]===v);
}
async function auth(req:Request){
  const h=req.headers.get("Authorization")??"";
  if(!h.startsWith("Bearer ")) return null;
  const token=h.slice(7);
  if(token.length<32||token.length>256) return null;
  const digest=await sha256Text(token);
  const rows=await sql`
    select id,expires_at,active,uploaded_count,uploaded_bytes
    from saomd.content_source_import_jobs
    where token_sha256=${digest}
    limit 1
  `;
  if(rows.length!==1) return null;
  const row:any=rows[0];
  if(row.active!==true || new Date(row.expires_at).getTime()<=Date.now()) return null;
  return row;
}

Deno.serve(async(req)=>{
  try{
    const url=new URL(req.url);
    const path=url.pathname.split("/saomd-content-import").pop()||"/";
    const job=await auth(req);
    if(!job) return json({error:"unauthorized"},401);

    if(req.method==="GET"&&path==="/status"){
      const counts=await sql`
        select
          (select count(*) from saomd.content_source_catalog) as indexed,
          (select count(*) from saomd.content_source_assets) as seeded,
          (select count(*) from saomd.content_source_catalog c
             where not exists (select 1 from saomd.content_source_assets s where s.art_file=c.art_file)) as remaining
      `;
      return json({status:"ok",job_id:job.id,expires_at:job.expires_at,...counts[0]});
    }

    if(req.method==="GET"&&path==="/missing"){
      const rows=await sql`
        select c.art_file,c.sha256,c.size_bytes,c.source_archive,c.source_entry
        from saomd.content_source_catalog c
        where not exists (
          select 1 from saomd.content_source_assets s
          where s.art_file=c.art_file
            and s.sha256=c.sha256
            and s.size_bytes=c.size_bytes
        )
        order by c.source_archive,c.source_entry
      `;
      return json({status:"ok",count:rows.length,assets:rows});
    }

    if(req.method==="PUT"&&path==="/asset"){
      const name=url.searchParams.get("name")??"";
      if(!/^[A-Za-z0-9._-]+\.png$/.test(name)) return json({error:"invalid filename"},422);

      const catalog=await sql`
        select art_file,sha256,size_bytes,source_archive,source_entry
        from saomd.content_source_catalog
        where art_file=${name}
        limit 1
      `;
      if(catalog.length!==1) return json({error:"not indexed"},404);
      const expected:any=catalog[0];
      const contentLength=Number(req.headers.get("Content-Length")??"0");
      if(!Number.isSafeInteger(contentLength)||contentLength!==Number(expected.size_bytes))
        return json({error:"content length mismatch"},422);
      if(contentLength<=0||contentLength>8388608) return json({error:"invalid size"},413);

      const bytes=new Uint8Array(await req.arrayBuffer());
      if(bytes.byteLength!==Number(expected.size_bytes)) return json({error:"byte count mismatch"},422);
      if(!png(bytes)) return json({error:"not png"},422);
      const actualSha=await sha256Bytes(bytes);
      if(actualSha!==expected.sha256) return json({error:"sha256 mismatch"},422);

      const result=await sql.begin(async tx=>{
        const existing=await tx`
          select sha256,size_bytes from saomd.content_source_assets
          where art_file=${name}
          for update
        `;
        const already=existing.length===1 &&
          existing[0].sha256===expected.sha256 &&
          Number(existing[0].size_bytes)===Number(expected.size_bytes);

        if(!already){
          await tx`
            insert into saomd.content_source_assets(
              art_file,sha256,size_bytes,mime_type,data,source_archive,source_entry,updated_at
            ) values(
              ${name},${expected.sha256},${Number(expected.size_bytes)},'image/png',
              ${bytes},${expected.source_archive},${expected.source_entry},now()
            )
            on conflict(art_file) do update set
              sha256=excluded.sha256,size_bytes=excluded.size_bytes,mime_type='image/png',
              data=excluded.data,source_archive=excluded.source_archive,
              source_entry=excluded.source_entry,updated_at=now()
          `;
          await tx`
            update saomd.content_source_import_jobs
            set uploaded_count=uploaded_count+1,
                uploaded_bytes=uploaded_bytes+${Number(expected.size_bytes)}
            where id=${job.id}
          `;
        }
        return {already};
      });
      return json({ok:true,name,sha256:actualSha,size_bytes:bytes.byteLength,already_seeded:result.already});
    }

    if(req.method==="POST"&&path==="/finish"){
      const counts=await sql`
        select
          (select count(*) from saomd.content_source_catalog) as indexed,
          (select count(*) from saomd.content_source_assets) as seeded,
          (select count(*) from saomd.content_source_catalog c
            where not exists (
              select 1 from saomd.content_source_assets s
              where s.art_file=c.art_file and s.sha256=c.sha256 and s.size_bytes=c.size_bytes
            )) as remaining
      `;
      if(Number(counts[0].remaining)!==0)
        return json({error:"import incomplete",...counts[0]},409);
      const updated=await sql`
        update saomd.content_source_import_jobs
        set active=false,finished_at=now()
        where id=${job.id} and active
        returning id,uploaded_count,uploaded_bytes,finished_at
      `;
      return json({status:"finished",job:updated[0],...counts[0]});
    }

    return json({error:"not found"},404);
  }catch(error){
    console.error(error);
    return json({error:"import failure"},500);
  }
});