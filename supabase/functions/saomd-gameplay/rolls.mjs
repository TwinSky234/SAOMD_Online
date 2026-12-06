import {createHmac} from 'node:crypto';
import {need,integer,uuid} from './contract.mjs';
// The DB-only per-run seed makes even a transaction rolled back for a full bag
// retry its same chest choices. No seed or unused roll is returned to a client.
export function questRandom(run,purpose='drops'){
 need(uuid(run.drop_seed)&&uuid(run.player_id)&&uuid(run.run_id),'Missing private run seed');let counter=0;
 const key=run.player_id+':'+run.run_id+(purpose==='drops'?'':':'+purpose);
 return bound=>{
  need(integer(bound,1,1000000000),'Invalid roll bound');const limit=Math.floor(0x100000000/bound)*bound;
  for(;;){need(counter<1000000,'Roll budget exhausted');const bytes=createHmac('sha256',run.drop_seed)
   .update(key+':'+counter++).digest();const n=bytes.readUInt32BE(0);if(n<limit)return n%bound;}
 };
}
