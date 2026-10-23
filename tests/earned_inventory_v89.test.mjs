import test from 'node:test';
import assert from 'node:assert/strict';
import {deliveryInventory,readDeliveryInventory} from '../supabase/functions/saomd-quest-runs/inventory_delivery_v89.mjs';
import {createPreflightHandler} from '../supabase/functions/saomd-quest-runs/preflight.mjs';
const fixture=()=>({player_id:'00000000-0000-4000-8000-000000000001',native_user_id:'100000000',item_source_sha256:'a'.repeat(64),items:[{item_id:2003,amount:50},{item_id:50001,amount:2}]});
test('earned-item snapshot preserves exact balances without reward or formation mutations',()=>{
 const s=fixture(),before=structuredClone(s),r=deliveryInventory(s);assert.deepEqual(s,before);
 assert.deepEqual(r.items,s.items);assert.equal(r.complete,true);assert.equal(r.formation_changes,false);assert.equal(r.rewards_granted,false);
 for(const items of [[{item_id:50001,amount:-1}],[{item_id:50001,amount:2147483648}],[{item_id:50001,amount:1},{item_id:50001,amount:2}],Array.from({length:4097},(_,i)=>({item_id:i+1,amount:1}))])assert.throws(()=>deliveryInventory({...s,items}));
 assert.throws(()=>deliveryInventory({...s,native_user_id:'1'}));
});
test('inventory route binds account to authentication, refuses partial pagination and foreign IDs',async()=>{
 let accounts=[];const f=createPreflightHandler({authenticate:async t=>t==='a'.repeat(43)?'owner':null,inventory:async u=>{accounts.push(u);return deliveryInventory(fixture());},health:async()=>{}});
 const headers={Authorization:'Bearer '+'a'.repeat(43)},url='https://example/saomd-quest-runs/inventory';
 assert.equal((await f(new Request(url))).status,401);assert.equal((await f(new Request(url,{headers}))).status,200);
 for(const query of ['?player_id=other','?limit=1','?offset=200'])assert.equal((await f(new Request(url+query,{headers}))).status,422);
 assert.equal((await f(new Request(url,{headers,method:'POST',body:'{}'}))).status,405);assert.deepEqual(accounts,['owner']);
});
test('inventory read uses one bound SQL snapshot and refuses truncation',async()=>{
 let query;const v=await readDeliveryInventory(async(parts,...values)=>{query={text:parts.join('?'),values};return [{snapshot:fixture()}];},'owner');
 assert.deepEqual(query.values,['owner','owner']);assert.match(query.text,/limit 4097/);assert.doesNotMatch(query.text,/\b(insert|update|delete)\b/i);assert.equal(v.items.length,2);
});
