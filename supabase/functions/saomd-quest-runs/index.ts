// Read-only rollout. Mutating repository deliberately has NO HTTP route/import.
import postgres from 'postgres';
import {createPreflightHandler,readQuestRunSnapshot} from './preflight.mjs';
import {readDeliveryInventory} from './inventory_delivery_v89.mjs';
const sql=postgres(Deno.env.get('SUPABASE_DB_URL')!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10,max_lifetime:60,
 types:{bigint:{to:20,from:[20],serialize:String,parse:(s:string)=>{const n=Number(s);if(!Number.isSafeInteger(n))throw Error('Integer overflow');return n;}}}});
Deno.serve(createPreflightHandler({
 authenticate:async(token:string)=>{
  const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(token)))).map(b=>b.toString(16).padStart(2,'0')).join('');
  const r=await sql`select p.id from saomd.players p join saomd.multiplayer_identities m on m.player_id=p.id where p.token_sha256=${hash} and p.player_code is not null`;
  return r.length===1?r[0].id:null;
 },snapshot:(user:string,quest:number)=>readQuestRunSnapshot(sql,user,quest),
 inventory:(user:string)=>readDeliveryInventory(sql,user),
 health:async()=>{await sql`select 1 from saomd.quests limit 1`;}
}));
