// Run against an EMPTY disposable PostgreSQL database, never a user database.
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import postgres from '../supabase/functions/saomd-api/node_modules/postgres/src/index.js';
if(process.env.ALLOW_STEP_TEST_DB!=='1')throw Error('Explicit disposable database opt-in required');
const sql=postgres(process.env.SUPABASE_DB_URL,{max:4});
assert.equal((await sql`select 1 from information_schema.schemata where schema_name='saomd'`).length,0,'Database must be empty');
await sql.unsafe(await readFile(new URL('../backend/schema.sql',import.meta.url),'utf8'));
let handler;
globalThis.Deno={env:{get:n=>process.env[n]},serve:f=>{handler=f;}};
await import('../supabase/functions/saomd-api/index.ts');
const token='disposable-step-test-token-0000000000';
const digest=Buffer.from(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(token))).toString('hex');
const player=crypto.randomUUID();
await sql`insert into saomd.players(id,display_name,token_sha256,diamonds) values(${player},'Test',${digest},1000)`;
await sql`insert into saomd.asset_sources values('test','x','x','x','{}',now())`;
await sql`insert into saomd.characters(id,name,rarity,attribute,source_name)
 values(1,'Four',4,1,'test'),(2,'Six',6,3,'test')`;
const rules={revision:1,provenance:'personal',sources:['synthetic transaction test'],
 side_options:[{count:1,cost:25}],repeat_from:null,
 steps:[
  {cost:125,count:11,weights:{1:9,2:1},guarantee:null},
  {cost:200,count:11,weights:{1:9,2:1},guarantee:{count:1,ids:[2]}}
 ]};
const historicalRules={...rules,provenance:'historical_verified',sources:['synthetic historical step capability fixture']};
await sql`insert into saomd.banners(id,name,cost,rules_note,step_rules)
 values('test-step','Step',25,'synthetic',${sql.json(rules)}),('normal','Normal',25,'test',null)`;
await sql`insert into saomd.banners(id,name,cost,rules_note,step_rules,provenance,historical_source_id,historical_art_file)
 values('hist-step','Historical Step',25,'synthetic historical',${sql.json(historicalRules)},'historical_verified',21181,'21181_scout_top_s.png')`;
await sql`insert into saomd.banner_pool values
 ('test-step',1,9),('test-step',2,1),('normal',1,1),('hist-step',1,9),('hist-step',2,1)`;
await sql`insert into saomd.inventory(player_id,character_id,copies) values(${player},1,1),(${player},2,1)`;

async function req(path,body){
 const r=await handler(new Request('http://localhost/saomd-api'+path,{
  method:body?'POST':'GET',
  headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},
  ...(body?{body:JSON.stringify(body)}:{})
 }));
 return [r.status,await r.json()];
}

const initialQuote=(await req('/v1/banners/test-step/step-up'))[1];
assert.equal(initialQuote.cost,125);
assert.equal(initialQuote.sequence,1);
assert.deepEqual(initialQuote.side_options,[{count:1,cost:25}]);

const historicalCaps=(await req('/v1/historical-banners'))[1];
const histCap=historicalCaps.find(x=>x.id==='hist-step');
assert.equal(histCap.mode,'step_up');assert.equal(histCap.client_playable,true);
assert.equal(histCap.revision,1);assert.deepEqual(histCap.pool_character_ids,[1,2]);

// Normal single lives on the same Step-Up banner but does not advance sequence.
const side={banner_id:'test-step',count:1,request_key:'side-key-0001',rules_revision:1,expected_cost:25};
const sideResult=await req('/v1/gacha/draw',side);
assert.equal(sideResult[0],200);assert.equal(sideResult[1].cost,25);
assert.ok(sideResult[1].step_up_side);assert.equal(sideResult[1].step_up,undefined);
assert.equal((await req('/v1/banners/test-step/step-up'))[1].sequence,1);
assert.equal(sideResult[1].results[0].is_new,false);
assert.ok([2003,2503].includes(sideResult[1].results[0].replace_item_id));
assert.ok(sideResult[1].results[0].replace_item_amount>0);

const draw={banner_id:'test-step',count:11,request_key:'test-key-0001',rules_revision:1,expected_sequence:1,expected_cost:125};
const [a,b]=await Promise.all([req('/v1/gacha/draw',draw),req('/v1/gacha/draw',draw)]);
assert.equal(a[0],200);assert.deepEqual(a,b);assert.equal(a[1].balance,850);
assert.equal((await req('/v1/gacha/draw',{...draw,request_key:'test-key-stale'}))[0],409);
assert.equal((await req('/v1/gacha/draw',{...draw,expected_cost:99}))[0],409);
assert.equal((await req('/v1/banners/test-step/step-up'))[1].sequence,2);

const next={...draw,request_key:'test-key-0002',expected_sequence:2,expected_cost:200};
const success=await req('/v1/gacha/draw',next);
assert.equal(success[0],200);assert.equal(success[1].results.length,11);
assert.equal(success[1].results[10].character_id,2);
assert.equal(success[1].results[10].replace_item_id,2503);
assert.equal(success[1].results[10].replace_item_amount,100);
assert.equal(success[1].balance,650);

const completed=(await req('/v1/banners/test-step/step-up'))[1];
assert.equal(completed.available,false);
assert.deepEqual(completed.side_options,[{count:1,cost:25}]);
assert.deepEqual(await req('/v1/gacha/draw',draw),a); // replay even after completion
assert.equal((await req('/v1/gacha/draw',{...next,request_key:'test-key-0003',expected_sequence:3}))[0],409);

const normal=await req('/v1/gacha/draw',{banner_id:'normal',count:1,request_key:'normal-key-001'});
assert.equal(normal[1].cost,25);
assert.equal(normal[1].results[0].replace_item_id,2003);
assert.equal(normal[1].results[0].replace_item_amount,50);

const items=(await req('/v1/item-inventory'))[1];
assert.ok(items.some(x=>x.item_id===2003&&x.amount>=50));
assert.ok(items.some(x=>x.item_id===2503&&x.amount>=100));
assert.equal(Number((await sql`select count(*) as n from saomd.draws`)[0].n),4);
assert.equal(Number((await sql`select count(*) as n from saomd.currency_ledger`)[0].n),4);

// Inject a transaction failure after inventory/item/wallet updates: nothing survives.
await sql`update saomd.banners set step_rules=${sql.json({...rules,repeat_from:1})} where id='test-step'`;
await sql.unsafe("create function saomd.reject_test_draw() returns trigger language plpgsql as $$ begin raise exception 'injected'; end $$; create trigger reject_test_draw before insert on saomd.draws for each row execute function saomd.reject_test_draw();");
const before=await sql`select diamonds from saomd.players where id=${player}`;
const invBefore=await sql`select character_id,copies from saomd.inventory order by character_id`;
const itemsBefore=await sql`select item_id,amount from saomd.item_inventory order by item_id`;
assert.equal((await req('/v1/gacha/draw',{...draw,expected_sequence:3,request_key:'fail-test-0001'}))[0],500);
assert.deepEqual(await sql`select diamonds from saomd.players where id=${player}`,before);
assert.deepEqual(await sql`select character_id,copies from saomd.inventory order by character_id`,invBefore);
assert.deepEqual(await sql`select item_id,amount from saomd.item_inventory order by item_id`,itemsBefore);
assert.equal((await req('/v1/banners/test-step/step-up'))[1].sequence,3);
console.log('PASS: side draw, step progression, duplicate crystals, guarantee, retries, rollback');
await sql.end();process.exit(0);
