import test from 'node:test';
import assert from 'node:assert/strict';
import {IDS,REVISION,pick,validateClaim,banner} from '../supabase/functions/saomd-tutorial-scout/contract.mjs';
test('seven distinct five-star draft members are selectable with equal residue classes',()=>{
 assert.equal(new Set(IDS).size,7);assert.deepEqual(Array.from({length:7},(_,i)=>pick(()=>i)),[...IDS]);
});
test('rejection sampling does not bias leftover uint32 values',()=>{
 let calls=0;assert.equal(pick(()=>++calls===1?4294967295:0),IDS[0]);assert.equal(calls,2);
 assert.throws(()=>pick(()=>-1));assert.throws(()=>pick(()=>4294967295));
});
test('tutorial claim cannot carry prices, player IDs or paid counts',()=>{
 validateClaim({protocol:1,build:555,revision:REVISION});
 for(const extra of [{count:11},{cost:25},{player_id:'other'}])assert.throws(()=>validateClaim({protocol:1,build:555,revision:REVISION,...extra}));
 assert.throws(()=>validateClaim({protocol:1,build:555,revision:'old'}));
 const b=banner();assert.equal(b.info.type,4);assert.equal(b.info.id,4005);assert.equal(b.price_list.length,1);assert.equal(b.price_list[0].price,0);
});
