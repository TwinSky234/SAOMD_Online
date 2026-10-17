import {test} from 'node:test';
import assert from 'node:assert/strict';
import {parseIdentityRequest,multiplayerIdentity,readIdentity} from '../supabase/functions/saomd-multiplayer/contract.mjs';
const A='11111111-1111-4111-8111-111111111111',B='22222222-2222-4222-8222-222222222222';
const row={player_id:A,player_code:'SAO-'+'A'.repeat(20),native_user_id:100000000};
test('identity accepts server allocation, omits private account fields and uses decimal string',()=>{
  const x=multiplayerIdentity({...row,token_sha256:'secret',diamonds:99},A);
  assert.equal(x.native_user_id,'100000000');assert.equal(x.player_id,A);
  assert.equal('diamonds' in x,false);assert.equal('token_sha256' in x,false);
});
test('reject account mismatch, UUID truncation, offline ID and numeric overflow',()=>{
  assert.throws(()=>multiplayerIdentity(row,B));
  for(const n of [1,0,-1,2147483648,100000000.5,'100000000',NaN])
    assert.throws(()=>multiplayerIdentity({...row,native_user_id:n},A));
});
test('client cannot select another account or numeric identity',()=>{
  assert.deepEqual(parseIdentityRequest({protocol:1,client_build:555}),{protocol:1,client_build:555});
  for(const x of [{protocol:1,client_build:555,player_id:B},
    {protocol:1,client_build:555,native_user_id:123},null,[],{protocol:1},
    {protocol:1,client_build:554}])assert.throws(()=>parseIdentityRequest(x));
});
test('read-only path never allocates, parameterizes authenticated UUID',async()=>{
  const calls=[];const sql=async(strings,...args)=>{calls.push({text:strings.join('?'),args});return [row];};
  assert.equal((await readIdentity(sql,A)).native_user_id,'100000000');
  assert.equal(calls.length,1);assert.deepEqual(calls[0].args,[A]);
  assert.equal(/insert|update|delete/i.test(calls[0].text),false);
});
test('allocation only inserts mapping, reads back existing ID on retries',async()=>{
  const calls=[];const sql=async(strings,...args)=>{
    const text=strings.join('?');calls.push({text,args});return text.includes('insert into')?[]:[row];};
  for(let i=0;i<2;i++)assert.equal((await readIdentity(sql,A,true)).native_user_id,'100000000');
  assert.equal(calls.length,4);assert.match(calls[0].text,/on conflict\(player_id\) do nothing/);
  assert.equal(calls.every(c=>c.args.length===1 && c.args[0]===A),true);
});
