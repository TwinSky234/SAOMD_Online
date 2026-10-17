// Isolated additive endpoint. Does not replace saomd-api or bootstrap.
import postgres from 'postgres';
import {parseIdentityRequest,readIdentity} from './contract.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{
  prepare:false,max:1,idle_timeout:10,connect_timeout:10,max_lifetime:60,
  types:{bigint:{to:20,from:[20],serialize:String,parse:(v:string)=>{
    const n=Number(v);if(!Number.isSafeInteger(n))throw Error('Integer overflow');return n;
  }}}
});
const json=(value:unknown,status=200)=>new Response(JSON.stringify(value),{status,
  headers:{'Content-Type':'application/json','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'}});
async function smallObject(req:Request){
  const reader=req.body?.getReader();if(!reader)throw Error('Body required');
  const chunks:Uint8Array[]=[];let n=0;
  while(true){const x=await reader.read();if(x.done)break;n+=x.value.length;
    if(n>256){await reader.cancel();throw Error('Body too large');}chunks.push(x.value);}
  const data=new Uint8Array(n);let at=0;for(const c of chunks){data.set(c,at);at+=c.length;}
  return JSON.parse(new TextDecoder().decode(data));
}
Deno.serve(async(req:Request)=>{
  try{
    const url=new URL(req.url),path=url.pathname.split('/saomd-multiplayer').pop();
    if(path!=='/identity' || url.search)return json({error:'Not found'},404);
    if(req.method!=='GET' && req.method!=='POST')return json({error:'Method not allowed'},405);
    const auth=req.headers.get('Authorization')??'';
    if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(auth))return json({error:'Authentication required'},401);
    const digest=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',
      new TextEncoder().encode(auth.slice(7))))).map(n=>n.toString(16).padStart(2,'0')).join('');
    const accounts=await sql`select id from saomd.players
      where token_sha256=${digest} and player_code is not null`;
    if(accounts.length!==1)return json({error:'Registered account required'},401);
    if(req.method==='POST'){
      try{parseIdentityRequest(await smallObject(req));}
      catch{return json({error:'Invalid identity request'},422);}
    }
    try{return json(await readIdentity(sql,accounts[0].id,req.method==='POST'));}
    catch{return json({error:'Multiplayer identity unavailable'},409);}
  }catch{return json({error:'Service unavailable'},503);}
});
