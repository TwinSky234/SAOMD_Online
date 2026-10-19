import {test} from 'node:test';
import assert from 'node:assert/strict';
import {CATALOG,parseClaim,claimFreePack} from '../supabase/functions/saomd-shop/contract.mjs';
const player='11111111-1111-4111-8111-111111111111';
const request=(n=5,key='22222222-2222-4222-8222-222222222222')=>({protocol:1,client_build:555,product_id:`md-${n}`,request_key:key});
function database(balance=95){
 const state={balance,ledger:new Map(),failInsert:false};let tail=Promise.resolve();
 const sql={begin:async fn=>{const before=tail;let unlock;tail=new Promise(r=>unlock=r);await before;
  const next={balance:state.balance,ledger:new Map(state.ledger)};
  const tx=async(strings,...p)=>{const q=strings.join('?');
   if(q.startsWith('select diamonds')){assert.equal(p[0],player);assert.match(q,/for update/);return [{diamonds:next.balance}];}
   if(q.startsWith('select id,delta')){assert.equal(p[0],player);return next.ledger.has(p[1])?[next.ledger.get(p[1])]:[];}
   if(q.startsWith('update saomd.players')){assert.equal(p[1],player);next.balance=p[0];return [];}
   if(q.startsWith('insert into saomd.currency_ledger')){if(state.failInsert)throw Error('insert failed');assert.equal(p[1],player);next.ledger.set(p[5],{id:p[0],delta:p[2],balance_after:p[3],reason:p[4]});return [];}
   assert.fail('Unexpected database operation');
  };
  try{const result=await fn(tx);state.balance=next.balance;state.ledger=next.ledger;return result;}finally{unlock();}
 }};return {sql,state};
}
test('free catalog has bounded server-owned amounts; claim rejects price/account/amount injection',()=>{
 assert.deepEqual(CATALOG.map(p=>p.diamonds),[5,25,50,125,250,360,700]);assert.ok(CATALOG.every(p=>p.cost===0));
 for(const v of [null,{}, {...request(),diamonds:700},{...request(),player_id:player},{...request(),cost:0},{...request(),product_id:'md-999999'},{...request(),request_key:'bad'}])assert.throws(()=>parseClaim(v));
});
test('concurrent delivery of one key credits once; each new user action can claim again',async()=>{
 const d=database();const receipts=await Promise.all(Array.from({length:12},()=>claimFreePack(d.sql,player,request())));
 assert.equal(d.state.balance,100);assert.equal(d.state.ledger.size,1);assert.equal(receipts.filter(r=>!r.replayed).length,1);assert.equal(new Set(receipts.map(r=>r.receipt_id)).size,1);
 await claimFreePack(d.sql,player,request(5,'33333333-3333-4333-8333-333333333333'));assert.equal(d.state.balance,105);
});
test('key reuse for another pack fails without a credit; failed ledger insert rolls wallet back',async()=>{
 const d=database();await claimFreePack(d.sql,player,request());await assert.rejects(claimFreePack(d.sql,player,request(700)));assert.equal(d.state.balance,100);
 d.state.failInsert=true;await assert.rejects(claimFreePack(d.sql,player,request(25,'33333333-3333-4333-8333-333333333333')));assert.equal(d.state.balance,100);assert.equal(d.state.ledger.size,1);
});
test('native wallet overflow is rejected without ledger or wallet changes',async()=>{
 const d=database(2147483646);await assert.rejects(claimFreePack(d.sql,player,request()));assert.equal(d.state.balance,2147483646);assert.equal(d.state.ledger.size,0);
});
