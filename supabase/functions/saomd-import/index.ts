import postgres from "postgres";
const sql = postgres(Deno.env.get("SUPABASE_DB_URL")!, { prepare: false, max: 1, idle_timeout: 10, connect_timeout: 10, max_lifetime: 60 });
const reply = (value: unknown, status = 200) => new Response(JSON.stringify(value), { status, headers: { "Content-Type": "application/json" } });
async function sha(data: Uint8Array) {
  return Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", data as BufferSource))).map(x => x.toString(16).padStart(2, "0")).join("");
}
Deno.serve(async req => {
  if (req.method !== "POST") return reply({error:"POST required"},405);
  const token = req.headers.get("Authorization")?.replace(/^Bearer /, "") ?? "";
  const job = req.headers.get("X-Import-Job") ?? "";
  if (token.length < 32 || token.length > 256 || !/^[0-9a-f-]{36}$/.test(job)) return reply({error:"Unauthorized"},401);
  try {
    const digest = await sha(new TextEncoder().encode(token));
    const jobs = await sql`select id from saomd.import_jobs where id=${job}::uuid and token_sha256=${digest} and expires_at>now()`;
    if (!jobs.length) return reply({error:"Unauthorized or expired"},401);
    const reader = req.body?.getReader();
    if (!reader) return reply({error:"Missing body"},400);
    const chunks: Uint8Array[] = []; let length=0;
    while (true) {
      const {done,value}=await reader.read(); if(done) break;
      length+=value.length;
      if(length>1_000_000) { await reader.cancel(); return reply({error:"Batch too large"},413); }
      chunks.push(value);
    }
    const raw=new Uint8Array(length);let offset=0;
    for(const part of chunks){raw.set(part,offset);offset+=part.length;}
    const bodyHash=await sha(raw);
    return await sql.begin(async tx => {
      const batches=await tx`select batch_index,completed_at,row_count from saomd.import_batches where job_id=${job}::uuid and sha256=${bodyHash} for update`;
      if(!batches.length) return reply({error:"Batch is not authorized"},403);
      const batch=batches[0];
      if(batch.completed_at) return reply({batch:batch.batch_index,status:"already_imported"});
      const body=JSON.parse(new TextDecoder().decode(raw));
      if(!Array.isArray(body.rows)||body.rows.length!==batch.row_count) return reply({error:"Row count mismatch"},400);
      await tx`insert into saomd.master_records(source_name,collection,ordinal,record_key,payload)
        select source_name,collection,ordinal,record_key,payload from jsonb_to_recordset(${tx.json(body.rows)}::jsonb)
          as x(source_name text,collection text,ordinal integer,record_key text,payload jsonb)
        on conflict(source_name,collection,ordinal) do update set record_key=excluded.record_key,payload=excluded.payload`;
      await tx`update saomd.import_batches set completed_at=now() where job_id=${job}::uuid and batch_index=${batch.batch_index}`;
      return reply({batch:batch.batch_index,status:"imported",rows:batch.row_count});
    });
  } catch (e) { console.error("Import failed",e instanceof Error ? e.name : "error"); return reply({error:"Import failed",code:e instanceof postgres.PostgresError?e.code:"transport",message:e instanceof Error?e.message.slice(0,180):"unknown"},500); }
});
