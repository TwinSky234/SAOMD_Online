import postgres from 'postgres';
import {IDS,REVISION,pick,validateClaim,banner} from './contract.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10,max_lifetime:60,
 types:{bigint:{to:20,from:[20],serialize:String,parse:(v:string)=>{const n=Number(v);if(!Number.isSafeInteger(n))throw Error('Integer overflow');return n;}}}});
const json=(v:unknown,status=200)=>new Response(JSON.stringify(v),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
Deno.serve(async(req:Request)=>{try{
 const u=new URL(req.url),path=u.pathname.split('/saomd-tutorial-scout').pop();
 if(u.search||!['/catalog','/claim'].includes(path!))return json({error:'Not found'},404);
 if((path==='/catalog'&&req.method!=='GET')||(path==='/claim'&&req.method!=='POST'))return json({error:'Method not allowed'},405);
 const auth=req.headers.get('Authorization')??'';
 if(!/^Bearer [A-Za-z0-9_-]{43}$/.test(auth))return json({error:'Authentication required'},401);
 const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(auth.slice(7))))).map(n=>n.toString(16).padStart(2,'0')).join('');
 const players=await sql`select id,player_code from saomd.players where token_sha256=${hash} and player_code is not null`;
 if(players.length!==1)return json({error:'Registered account required'},401);
 const user=players[0].id;
 if(path==='/catalog'){
  const owned=await sql`select character_id from saomd.inventory where player_id=${user}`;
  const claims=await sql`select response from saomd.tutorial_scout_claims where player_id=${user}`;
  const eligible=claims.length===1||(owned.length===1&&owned[0].character_id===11001);
  return json({version:1,build:555,scope:'reconstructed-free-tutorial-scout',player_id:user,revision:REVISION,cost:0,eligible,claimed:claims.length===1,banner:banner()});
 }
 const raw=await req.text();if(raw.length>512)return json({error:'Invalid claim'},422);
 try{validateClaim(JSON.parse(raw));}catch{return json({error:'Invalid claim'},422);}
 const receipt=await sql.begin(async tx=>{
  const wallet=(await tx`select id,diamonds from saomd.players where id=${user} for update`)[0];
  const prior=await tx`select response from saomd.tutorial_scout_claims where player_id=${user}`;
  if(prior.length)return {...prior[0].response,replayed:true};
  const owned=await tx`select character_id,native_id,level,copies from saomd.inventory where player_id=${user}`;
  if(owned.length!==1||owned[0].character_id!==11001)throw Error('Fresh starter ownership required');
  const available=await tx`select id,rarity from saomd.characters where id in ${tx(IDS)}`;
  if(available.length!==IDS.length||available.some(r=>r.rarity!==5))throw Error('Tutorial catalogue incomplete');
  const master=pick();
  const created=(await tx`insert into saomd.inventory(player_id,character_id,copies,level) values(${user},${master},1,1) returning native_id`)[0];
  const response={version:1,build:555,scope:'reconstructed-free-tutorial-scout',revision:REVISION,player_id:user,claim_id:crypto.randomUUID(),cost:0,diamonds:wallet.diamonds,master_id:master,backend_owned_id:created.native_id,starter_backend_id:owned[0].native_id,starter_level:owned[0].level,replayed:false};
  await tx`insert into saomd.tutorial_scout_claims(player_id,character_id,response) values(${user},${master},${tx.json(response)})`;
  return response;
 });return json(receipt);
}catch{return json({error:'Tutorial Scout unavailable; retry safely with the same account'},409);}});
