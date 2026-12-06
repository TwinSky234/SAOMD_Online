import postgres from 'postgres';
import catalog from './catalog.json' with {type:'json'};
import objectives from './objectives.json' with {type:'json'};
import {parseRequest} from './contract.mjs';
import {action} from './repository.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10,max_lifetime:60,
 types:{bigint:{to:20,from:[20],serialize:String,parse:(v:string)=>{const n=Number(v);if(!Number.isSafeInteger(n))throw Error('Integer overflow');return n;}}}});
const json=(v:unknown,status=200)=>new Response(JSON.stringify(v),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'}});
async function read(req:Request){
 const reader=req.body?.getReader();if(!reader)throw Error('Missing body');let n=0;const chunks:Uint8Array[]=[];
 while(true){const x=await reader.read();if(x.done)break;n+=x.value.length;if(n>4096){await reader.cancel();throw Error('Request too large');}chunks.push(x.value);}
 const data=new Uint8Array(n);let at=0;for(const c of chunks){data.set(c,at);at+=c.length;}
 return parseRequest(JSON.parse(new TextDecoder().decode(data)));
}
Deno.serve(async(req:Request)=>{
 try{
  const url=new URL(req.url);if(url.pathname.split('/saomd-missions').pop()!=='/action'||url.search)return json({error:'Not found'},404);
  if(req.method!=='POST')return json({error:'Method not allowed'},405);
  const auth=req.headers.get('Authorization')??'';if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(auth))return json({error:'Registered authentication required'},401);
  const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(auth.slice(7))))).map(n=>n.toString(16).padStart(2,'0')).join('');
  const users=await sql`select id from saomd.players where token_sha256=${hash} and player_code is not null`;
  if(users.length!==1)return json({error:'Registered account required'},401);
  let value;try{value=await read(req);}catch{return json({error:'Invalid request'},422);}
  const header=req.headers.get('X-SAOMD-Client-Build')??'';
  const clientBuild=/^[1-9][0-9]{0,7}$/.test(header)?Number(header):0;
  try{return json({version:1,build:555,scope:'registered-mission-gift-reply',player_id:users[0].id,
   request_key:value.request_key??null,...await action(sql,users[0].id,value,catalog,objectives,new Date(),req.headers.get("X-SAOMD-Gift-Col")==="1",clientBuild>=61067,clientBuild),formation_changes:false});}
  catch{return json({error:'Mission or gift request not accepted; retain any existing claim key'},409);}
 }catch{return json({error:'Service unavailable'},503);}
});
