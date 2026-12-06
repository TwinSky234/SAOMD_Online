// Isolated development directory. Does not replace saomd-api or saomd-multiplayer.
import postgres from 'postgres';
import {parseCoopRequest,nativePartyModel} from './contract.mjs';
import {directoryAction} from './repository.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10,max_lifetime:60,
 types:{bigint:{to:20,from:[20],serialize:String,parse:(value:string)=>{const n=Number(value);if(!Number.isSafeInteger(n))throw Error('Integer overflow');return n;}}}});
const json=(v:unknown,status=200)=>new Response(JSON.stringify(v),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'}});
async function body(req:Request){
 const reader=req.body?.getReader();if(!reader)throw Error('Body required');
 let n=0;const chunks:Uint8Array[]=[];
 while(true){const v=await reader.read();if(v.done)break;n+=v.value.length;if(n>1024){await reader.cancel();throw Error('Body too large');}chunks.push(v.value);}
 const data=new Uint8Array(n);let at=0;for(const c of chunks){data.set(c,at);at+=c.length;}
 return JSON.parse(new TextDecoder().decode(data));
}
Deno.serve(async(req:Request)=>{
 try{
  const url=new URL(req.url);
  if(url.pathname.split('/saomd-coop').pop()!=='/directory'||url.search)return json({error:'Not found'},404);
  if(req.method!=='POST')return json({error:'Method not allowed'},405);
  const auth=req.headers.get('Authorization')??'';
  if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(auth))return json({error:'Authentication required'},401);
  const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(auth.slice(7))))).map(b=>b.toString(16).padStart(2,'0')).join('');
  const accounts=await sql`select p.id from saomd.players p join saomd.multiplayer_identities i on i.player_id=p.id
   where p.token_sha256=${hash} and p.player_code is not null`;
  if(accounts.length!==1)return json({error:'Mapped registered account required'},401);
  let request;try{request=parseCoopRequest(await body(req));}catch{return json({error:'Invalid directory request'},422);}
  const clientBuild=req.headers.get('X-SAOMD-Client-Build')??'';
  const build=/^[1-9][0-9]{0,7}$/.test(clientBuild)?Number(clientBuild):0;
  try{const result=await directoryAction(sql,accounts[0].id,request,build);
   return json({version:1,build:555,scope:'development-quest-party-directory',
    battle_validated:false,rewards_enabled:false,...result,
    ...(result.parties?{native_parties:result.parties.map(nativePartyModel)}:{})});}
  catch{return json({error:'Party unavailable or entry not supported'},409);}
 }catch{return json({error:'Service unavailable'},503);}
});
