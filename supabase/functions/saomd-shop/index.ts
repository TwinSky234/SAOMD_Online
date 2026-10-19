// Additive private-game free Shop. No Google Play purchases or receipt emulation.
import postgres from 'postgres';
import {CATALOG,parseClaim,claimFreePack} from './contract.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,
 idle_timeout:10,connect_timeout:10,max_lifetime:60,
 types:{bigint:{to:20,from:[20],serialize:String,parse:(v:string)=>{
  const n=Number(v);if(!Number.isSafeInteger(n))throw Error('Integer overflow');return n;}}}});
const json=(value:unknown,status=200)=>new Response(JSON.stringify(value),{status,
 headers:{'Content-Type':'application/json','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'}});
async function body(req:Request){
 const reader=req.body?.getReader();if(!reader)throw Error('Body required');
 const chunks:Uint8Array[]=[];let n=0;
 while(true){const next=await reader.read();if(next.done)break;n+=next.value.length;
  if(n>512){await reader.cancel();throw Error('Body too large');}chunks.push(next.value);}
 const all=new Uint8Array(n);let at=0;for(const c of chunks){all.set(c,at);at+=c.length;}
 return JSON.parse(new TextDecoder().decode(all));
}
Deno.serve(async(req:Request)=>{
 try{
  const url=new URL(req.url),path=url.pathname.split('/saomd-shop').pop();
  if(url.search||!['/catalog','/claim'].includes(path!))return json({error:'Not found'},404);
  if((path==='/catalog'&&req.method!=='GET')||(path==='/claim'&&req.method!=='POST'))return json({error:'Method not allowed'},405);
  const auth=req.headers.get('Authorization')??'';
  if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(auth))return json({error:'Authentication required'},401);
  const digest=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',
   new TextEncoder().encode(auth.slice(7))))).map(n=>n.toString(16).padStart(2,'0')).join('');
  const players=await sql`select id,player_code,diamonds from saomd.players where token_sha256=${digest} and player_code is not null`;
  if(players.length!==1)return json({error:'Registered account required'},401);
  const player=players[0];
  if(path==='/catalog')return json({version:1,build:555,scope:'registered-free-diamond-shop',
   player_id:player.id,player_code:player.player_code,diamonds:player.diamonds,
   catalog_revision:1,catalog_provenance:'historical-standard-amounts-not-exact-v240-skus',products:CATALOG});
  let value;try{value=await body(req);parseClaim(value);}catch{return json({error:'Invalid claim'},422);}
  try{return json({version:1,scope:'registered-free-diamond-claim',...await claimFreePack(sql,player.id,value)});}
  catch{return json({error:'Claim could not be completed; retain the same request key'},409);}
 }catch{return json({error:'Service unavailable'},503);}
});
